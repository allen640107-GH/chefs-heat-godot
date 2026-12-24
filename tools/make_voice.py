#!/usr/bin/env python3
"""主廚配音生成（全部免費：edge-tts + Praat/PSOLA + ffmpeg）。

毒舌大廚＝zh-CN-YunjianNeural（表現力最強、基頻起伏最大）；溫柔師父＝zh-TW-YunJheNeural（台灣腔、溫暖）。
每句依「情緒組」分段表演：逐句段調整音高、語速、音調起伏幅度、句尾上揚/下墜、停頓與音量，
再做年長聲線（共鳴下移）、EQ、壓縮、響度與限幅。遊戲字幕不變，只有給 TTS 的斷句不同。

用法： pip install -r tools/requirements-voice.txt && python3 tools/make_voice.py [--only 名稱片段] [--force]
輸出： assets/voice/{persona}_{key}[_2|_3].ogg；分類與實測參數寫到 tools/voice_report.json
"""
import argparse, asyncio, hashlib, io, json, os, re, subprocess
import numpy as np, soundfile as sf, pyloudnorm, parselmouth
from parselmouth.praat import call
import edge_tts
import opencc

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..')
OUT = os.path.join(ROOT, 'assets', 'voice')
CACHE = os.environ.get('VOICE_CACHE', os.path.join(os.path.expanduser('~'), '.cache', 'chefs-voice'))
SR = 24000
VOICE = {'toxic': 'zh-CN-YunjianNeural', 'gentle': 'zh-TW-YunJheNeural'}
BASE_HZ = {'toxic': 120.0, 'gentle': 110.0}
AGE = {'toxic': 0.95, 'gentle': 0.97}   # <1：共鳴（formant）下移，聲音較厚、較有年紀

# ---------- 情緒組：名稱 -> 哪些檔案 ----------
GROUPS = {
  'toxic': {
    'praise': 'good good_2 reduce_ok crisp_ok result_s result_s_2',
    'rage': 'no_oil oil_cold oil_hot heat_high heat_high_2 heat_high_3 butter_early forgot_butter garlic_burn watery oil_too_hot oil_too_hot_2 oil_too_hot_3 overstir raw_warn result_fail result_fail_2 result_fail_3 fail_burnt fail_raw fail_no_oil fail_high fail_broken fail_dry fail_watery fail_crisp_out_raw fail_soggy fail_bloody fail_no_food no_oil_greens fail_no_flip',
    'urge': 'burn_warn burn_warn_2 burn_warn_3 waiting waiting_2 waiting_3 need_flip need_flip_2 need_flip_3 stir_need stir_need_2 stir_need_3 greens_in chicken_in chicken_turn chicken_turn_2 chicken_turn_3 crisp_time',
    'mock': 'start_egg start_steak start_scramble start_greens start_chicken heat_low heat_low_2 heat_low_3 oil_too_low oil_too_low_2 oil_too_low_3 garlic_in',
    'sneer': 'good_3 flipped flipped_2 butter_ok stir_good result_a result_a_2 result_a_3 result_b result_b_2 result_b_3',
  },
  'gentle': {
    'praise': 'good good_2 good_3 flipped flipped_2 reduce_ok crisp_ok result_s result_s_2 result_s_3 result_a result_a_2 result_a_3 stir_good butter_ok',
    'comfort': 'result_b result_b_2 result_b_3 result_fail result_fail_2 result_fail_3 fail_burnt fail_raw fail_no_oil fail_high fail_broken fail_dry fail_watery fail_crisp_out_raw fail_soggy fail_bloody fail_no_food fail_no_flip',
    'urge': 'burn_warn burn_warn_2 burn_warn_3 need_flip need_flip_2 need_flip_3 oil_too_hot oil_too_hot_2 oil_too_hot_3 chicken_turn chicken_turn_2 crisp_time raw_warn',
    'soothe': 'waiting waiting_2 waiting_3 heat_low heat_low_2 heat_low_3 heat_high heat_high_2 heat_high_3 overstir',
    'guide': '',   # 其餘：開場教學與提醒
  },
}
# 參數：st=音高(半音) rng=起伏幅度倍率 spd=語速倍率 tail=句尾滑音(半音；q=問句時) gain=分段音量dB
def P(st, rng, spd, tail, q=None, gain=0.0): return dict(st=st, rng=rng, spd=spd, tail=tail, q=tail if q is None else q, gain=gain)
STYLE = {   # 起伏倍率控制在 1.3 以內、句尾滑音 ±3.5 半音以內：再大會扭曲國語聲調、聽不清楚
  'toxic': {   # first=前段, last=最後一段
    'praise': dict(first=P(5.0,1.22,1.08,1.5,3.0,0.5), last=P(4.0,1.28,1.02,0.5,2.5,1.0), pause=0.14, lufs=-13.0),
    'rage':   dict(first=P(3.0,1.18,1.04,1.0,3.5,0.0), last=P(2.0,1.25,0.96,-1.0,3.5,1.5), pause=0.30, lufs=-13.0),
    'urge':   dict(first=P(2.0,1.10,1.30,0.0,2.5,0.0), last=P(2.5,1.12,1.24,-0.5,2.0,1.0), pause=0.06, lufs=-13.8),
    'mock':   dict(first=P(0.5,1.20,0.92,-0.5,3.5,-0.5), last=P(-0.5,1.25,0.96,-2.0,3.0,0.5), pause=0.40, lufs=-14.8),
    'sneer':  dict(first=P(-3.5,0.95,0.82,-2.0,1.0,-1.0), last=P(-4.0,1.00,0.80,-2.5,1.0,0.0), pause=0.55, lufs=-17.0),
  },
  'gentle': {
    'praise':  dict(first=P(2.5,1.15,1.02,0.5,1.0), last=P(2.0,1.15,0.98,0.5,1.0), pause=0.20, lufs=-14.5),
    'comfort': dict(first=P(-1.5,1.00,0.89,-0.5,0.5), last=P(-2.0,1.02,0.89,-1.0,0.5), pause=0.42, lufs=-16.5),
    'urge':    dict(first=P(1.0,1.06,1.08,0.0,1.0), last=P(1.0,1.06,1.05,0.0,1.0), pause=0.14, lufs=-14.5),
    'soothe':  dict(first=P(-0.5,1.02,0.93,0.0,0.5), last=P(-1.0,1.02,0.92,-0.5,0.5), pause=0.30, lufs=-16.0),
    'guide':   dict(first=P(0.0,1.05,0.96,0.0,1.0), last=P(-0.5,1.05,0.95,-0.5,1.0), pause=0.24, lufs=-15.0),
  },
}
# 只改「給 TTS 念的斷句」（| 代表分段），字幕文字不變
TTS_TEXT = {
  'toxic_no_oil': '沒倒油就打蛋？|你這樣，不行！|等著黏鍋底吧！',
  'toxic_oil_hot': '油都冒煙了還下鍋？|你這樣，不行！',
  'toxic_heat_high': '火開這麼大！|你這樣，不行！',
  'toxic_garlic_burn': '蒜頭焦了啦！|你這樣，不行！',
  'toxic_result_b': '這盤……|只能說，|勉強能吃。',
  'toxic_result_b_2': '這盤……|勉強，算是食物吧。',
  'toxic_result_b_3': '吃是能吃，|但別說，是我教的。',
  'toxic_good_3': '嗯……|勉強承認，你有天分啦！',
  'toxic_flipped': '哼，|翻得，還算俐落。',
  'toxic_butter_ok': '奶油蒜頭下去了，|這香味，算你過關。',
  'toxic_result_a': '還不錯嘛，|勉強，讓你過關。',
  'toxic_crisp_ok': '搶酥成功？|哼，算你有兩下子。',
  'toxic_result_s': '可以出師了！|這盤，我收走了！',
  'toxic_result_s_2': '不得了！|連我都想拜你為師了！',
}

def group_of(persona, key):
    for g, names in GROUPS[persona].items():
        if key in names.split():
            return g
    assert persona == 'gentle', f'毒舌台詞未分類: {key}'
    return 'guide'

def jobs():
    lines = json.load(open(os.path.join(HERE, 'voice_lines.json'), encoding='utf-8'))
    for k, v in lines.items():
        for w in ('toxic', 'gentle'):
            for i, t in enumerate([v[w]] + v.get(w + '_alts', [])):
                key = k + (f'_{i+1}' if i else '')
                yield f'{w}_{key}', w, key, t

def segments(name, text):
    if name in TTS_TEXT:
        return TTS_TEXT[name].split('|')
    parts = [p for p in re.findall(r'.+?(?:[？！。…]+|$)', text) if p.strip()]
    # 單句時，長句在第一個逗號切開，做出前後反差
    if len(parts) == 1 and '，' in parts[0]:
        a, b = parts[0].split('，', 1)
        if len(a) >= 3: parts = [a + '，', b]
    return parts

T2S = opencc.OpenCC('t2s')

async def tts(text, voice, rate, pitch, sem):
    if voice.startswith('zh-CN'):
        # 大陸聲線讀繁體字會唸錯（麼→mó、沒→mò、著→zhù），送出前轉簡體；字幕仍是繁體
        text = T2S.convert(text)
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, hashlib.sha1(f'{voice}|{text}|{rate}|{pitch}'.encode()).hexdigest() + '.mp3')
    if not (os.path.exists(path) and os.path.getsize(path) > 1000):
        async with sem:
            for attempt in range(10):
                try:
                    await edge_tts.Communicate(text, voice, rate=f'{rate:+d}%', pitch=f'{pitch:+d}Hz').save(path + '.part')
                    if os.path.getsize(path + '.part') < 1000: raise RuntimeError('empty')
                    os.replace(path + '.part', path); break
                except Exception as e:
                    if attempt == 9: raise
                    await asyncio.sleep(1.5 + attempt)
    raw = subprocess.run(['ffmpeg','-v','error','-i',path,'-ac','1','-ar',str(SR),'-f','f32le','-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)

def trim(y, db=-42):
    hop = 240
    e = np.array([np.sqrt(np.mean(y[i:i+480]**2)) for i in range(0, len(y), hop)])
    on = np.where(e > 10**(db/20))[0]
    if not len(on): return y
    y = y[max(0, on[0]*hop - 360): min(len(y), on[-1]*hop + 1200)].copy()
    n = 240
    y[:n] *= np.linspace(0, 1, n); y[-n:] *= np.linspace(1, 0, n)
    return y

def perform(y, age, shift_st, rng, spd, tail_st):
    """PSOLA：起伏幅度、句尾滑音、音高/語速，並把共鳴下移成年長聲線（降取樣率後用 PSOLA 補回音高與速度）。"""
    snd = parselmouth.Sound(y, sampling_frequency=SR * age)
    dur = snd.duration
    man = call(snd, 'To Manipulation', 0.01, 60 * age, 500)
    pt = call(man, 'Extract pitch tier')
    n = int(call(pt, 'Get number of points'))
    if n > 3:
        t = [call(pt, 'Get time from index', i) for i in range(1, n+1)]
        f = np.array([call(pt, 'Get value at index', i) for i in range(1, n+1)])
        med = np.median(f)
        new = med * (f / med) ** rng * 2 ** (shift_st / 12) / age
        end, T = t[-1], min(0.32, dur * 0.45)
        for i, ti in enumerate(t):
            x = (ti - (end - T)) / T
            if x > 0: new[i] *= 2 ** (tail_st * x**1.3 / 12)
        new = np.clip(new, 62, 430)
        npt = call('Create PitchTier', 'p', 0, dur)
        for ti, v in zip(t, new): call(npt, 'Add point', ti, float(v))
        call([man, npt], 'Replace pitch tier')
    dt = call('Create DurationTier', 'd', 0, dur)
    call(dt, 'Add point', dur / 2, float(age / spd))
    call([man, dt], 'Replace duration tier')
    out = call(man, 'Get resynthesis (overlap-add)')
    out = parselmouth.praat.call(out, 'Resample', SR, 50)
    return out.values[0].copy()

EQ = {
  'toxic': 'highpass=f=80,equalizer=f=180:t=q:w=1.0:g=2,equalizer=f=3200:t=q:w=1.2:g=2.5,acompressor=threshold=-20dB:ratio=2.5:attack=8:release=120:makeup=2',
  'gentle': 'highpass=f=80,equalizer=f=200:t=q:w=1.0:g=2.5,equalizer=f=3500:t=q:w=1.2:g=-1.5,lowpass=f=10000,acompressor=threshold=-20dB:ratio=2:attack=10:release=150:makeup=2',
}

def ff(y, args):
    raw = subprocess.run(['ffmpeg','-v','error','-f','f32le','-ar',str(SR),'-ac','1','-i','-'] + args, input=y.astype(np.float32).tobytes(), capture_output=True, check=True).stdout
    return raw

def decode(path):
    raw = subprocess.run(['ffmpeg','-v','error','-i',path,'-ac','1','-ar',str(SR),'-f','f32le','-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32)

def master(y, persona, lufs, dst):
    y = np.frombuffer(ff(y, ['-af', EQ[persona], '-f', 'f32le', '-']), np.float32).astype(np.float64)
    meter = pyloudnorm.Meter(SR, block_size=0.2)
    ceil = 0.84
    for _ in range(8):
        g = 10 ** ((lufs - meter.integrated_loudness(y)) / 20)
        out = np.frombuffer(ff(y * g, ['-af', f'alimiter=limit={ceil}:attack=3:release=60:level=disabled', '-f', 'f32le', '-']), np.float32)
        ff(out, ['-y', '-ar', str(SR), '-c:a', 'libvorbis', '-q:a', '4', dst])
        if np.abs(decode(dst)).max() <= 0.94: return
        ceil -= 0.04
    raise RuntimeError('peak ' + dst)

async def make(name, persona, key, text, sem):
    g = group_of(persona, key)
    sty = STYLE[persona][g]
    segs = segments(name, text)
    chunks, used = [], []
    for i, seg in enumerate(segs):
        p = sty['last'] if i == len(segs) - 1 else sty['first']
        is_q = seg.rstrip().endswith('？')
        tail = p['q'] if is_q else p['tail']
        if persona == 'toxic':   # Yunjian 原生支援語速/音高，品質最好；起伏與句尾用 PSOLA 加強
            rate = int(round((p['spd'] - 1) * 100))
            hz = int(round(BASE_HZ[persona] * (2 ** (p['st'] / 12) - 1)))
            y = await tts(seg, VOICE[persona], rate, hz, sem)
            y = perform(trim(y), AGE[persona], 0.0, p['rng'], 1.0, tail)
        else:                    # YunJhe 的原生語速參數常被服務端拒絕，全部用 PSOLA
            y = await tts(seg, VOICE[persona], 0, 0, sem)
            y = perform(trim(y), AGE[persona], p['st'], p['rng'], p['spd'], tail)
        y = trim(y) * 10 ** (p['gain'] / 20)
        if i: chunks.append(np.zeros(int(sty['pause'] * SR)))
        chunks.append(y)
        used.append(dict(text=seg, pitch_st=p['st'], range=p['rng'], speed=p['spd'], tail_st=tail, gain_db=p['gain']))
    y = np.concatenate(chunks + [np.zeros(int(0.03 * SR))])
    master(y, persona, sty['lufs'], os.path.join(OUT, name + '.ogg'))
    return name, dict(persona=persona, group=g, text=text, voice=VOICE[persona], pause=sty['pause'], lufs_target=sty['lufs'], segments=used)

async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--only', default='')
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    todo = [j for j in jobs() if a.only in j[0]]
    sem = asyncio.Semaphore(6)
    res = await asyncio.gather(*[make(*j, sem) for j in todo])
    if not a.only:
        json.dump(dict(res), open(os.path.join(HERE, 'voice_report.json'), 'w'), ensure_ascii=False, indent=1)
    print(len(res), 'voice files written')

if __name__ == '__main__':
    asyncio.run(main())
