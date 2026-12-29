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
_UNUSED_AGE = {'toxic': 0.95, 'gentle': 0.97}   # <1：共鳴（formant）下移，聲音較厚、較有年紀

# ---------- 情緒組：名稱 -> 哪些檔案 ----------
GROUPS = {
  'toxic': {
    'praise': 'finale_2 thigh_ok sauce_ok herbs_ok basil_ok shrimp_flip_ok pork_flip_ok finale_3 skin_ok crust_ok good good_2 reduce_ok crisp_ok result_s result_s_2',
    'rage': 'cold_pan no_oil_new sauce_burn step_late time_up fail_shrimp fail_teriyaki fail_sanbei fail_pork_belly no_oil_fish baste_early water_early no_oil_gyoza uncover_early fail_stick_fish fail_soft_skin fail_no_flip_fish fail_dry_fish fail_no_food_fish fail_stick_gyoza fail_filling_raw fail_lid_on fail_no_crust fail_no_food_gyoza salmon_hot salmon_hot_2 no_oil oil_cold oil_hot heat_high heat_high_2 heat_high_3 butter_early forgot_butter garlic_burn watery oil_too_hot oil_too_hot_2 oil_too_hot_3 overstir raw_warn result_fail result_fail_2 result_fail_3 fail_burnt fail_raw fail_no_oil fail_high fail_broken fail_dry fail_watery fail_crisp_out_raw fail_soggy fail_bloody fail_no_food no_oil_greens fail_no_flip',
    'urge': 'golden_now step_burn step_early gyoza_in skin_burn skin_burn_2 fish_flip fish_flip_2 no_water no_water_2 uncover_now uncover_now_2 crust_burn crust_burn_2 burn_warn burn_warn_2 burn_warn_3 waiting waiting_2 waiting_3 need_flip need_flip_2 need_flip_3 stir_need stir_need_2 stir_need_3 greens_in chicken_in chicken_turn chicken_turn_2 chicken_turn_3 crisp_time',
    'mock': 'start_tofu start_scallion start_ribs start_brulee tofu_pat tofu_in tofu_wet no_oil_tofu tofu_flip_now tofu_flip_ok tofu_break tofu_serve_now no_oil_scallion scallion_in press_early press_ok press_torn scallion_flip_ok scallion_reflipped ribs_in ribs_turn ribs_sauce_early ribs_sauce_ok ribs_serve_now coat_ok custard_in bake_start bake_hot bake_done chill_early chill_hot chill_start chill_done sugar_on torch_ok torch_burn start_shrimp start_teriyaki start_sanbei start_pork_belly garlic_go thigh_in_go ginger_go pork_in_go finale_4 start_salmon start_gyoza salmon_in fish_oil_cold salmon_low salmon_low_2 lid_wait lid_wait_2 start_egg start_steak start_scramble start_greens start_chicken heat_low heat_low_2 heat_low_3 oil_too_low oil_too_low_2 oil_too_low_3 garlic_in',
    'sneer': 'garlic_ok butter_toss_ok meat_ok ginger_ok pieces_ok reduce3_ok pork_in_ok finale_1 baste_ok water_in uncover_ok good_3 flipped flipped_2 butter_ok stir_good result_a result_a_2 result_a_3 result_b result_b_2 result_b_3',
  },
  'gentle': {
    'praise': 'garlic_ok butter_toss_ok meat_ok ginger_ok pieces_ok reduce3_ok pork_in_ok thigh_ok sauce_ok herbs_ok basil_ok shrimp_flip_ok pork_flip_ok finale_2 finale_3 skin_ok crust_ok baste_ok uncover_ok good good_2 good_3 flipped flipped_2 reduce_ok crisp_ok result_s result_s_2 result_s_3 result_a result_a_2 result_a_3 stir_good butter_ok',
    'comfort': 'time_up fail_shrimp fail_teriyaki fail_sanbei fail_pork_belly fail_stick_fish fail_soft_skin fail_no_flip_fish fail_dry_fish fail_no_food_fish fail_stick_gyoza fail_filling_raw fail_lid_on fail_no_crust fail_no_food_gyoza result_b result_b_2 result_b_3 result_fail result_fail_2 result_fail_3 fail_burnt fail_raw fail_no_oil fail_high fail_broken fail_dry fail_watery fail_crisp_out_raw fail_soggy fail_bloody fail_no_food fail_no_flip',
    'urge': 'sauce_burn golden_now step_burn skin_burn skin_burn_2 fish_flip fish_flip_2 no_water no_water_2 uncover_now uncover_now_2 crust_burn crust_burn_2 salmon_hot salmon_hot_2 burn_warn burn_warn_2 burn_warn_3 need_flip need_flip_2 need_flip_3 oil_too_hot oil_too_hot_2 oil_too_hot_3 chicken_turn chicken_turn_2 crisp_time raw_warn',
    'soothe': 'salmon_low salmon_low_2 lid_wait lid_wait_2 waiting waiting_2 waiting_3 heat_low heat_low_2 heat_low_3 heat_high heat_high_2 heat_high_3 overstir',
    'guide': '',   # 其餘：開場教學與提醒
  },
}
# 同一把聲線（Allen 回饋：聽起來像不同人）：只用 edge-tts 原生語速／音高做小幅情緒變化（約 -4%~+6%，±1.5 半音內），
# 不做任何 PSOLA 移調；所有台詞套完全相同的 EQ／壓縮／質感鏈，僅情緒力度（dB）與停頓不同。
def P(pct, spd, gain=0.0, pause=0.16): return dict(pct=pct, spd=spd, gain=gain, pause=pause)
STYLE = {
  'toxic': {
    'praise': P(5.5, 10, 1.5, 0.14), 'rage': P(4.0, 12, 2.0, 0.22), 'urge': P(1.5, 25, 1.0, 0.05),
    'mock': P(-2.0, -6, 0.0, 0.34), 'sneer': P(-3.5, -14, -1.0, 0.55),
  },
  'gentle': {
    'praise': P(3.0, 4, 0.5, 0.18), 'comfort': P(-2.5, -10, -1.0, 0.40), 'urge': P(1.5, 12, 0.5, 0.12),
    'soothe': P(-1.5, -6, -0.5, 0.30), 'guide': P(0.0, -3, 0.0, 0.24),
  },
}
BASE_LUFS = -15.0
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
    parts = [p for p in re.findall(r'.+?(?:[？！。…]+|$)', text) if re.search(r'\w', p)]
    # 單句時，長句在第一個逗號切開，做出前後反差
    if len(parts) == 1 and '，' in parts[0]:
        a, b = parts[0].split('，', 1)
        if len(a) >= 3: parts = [a + '，', b]
    return parts

T2S = opencc.OpenCC('t2s')

JITTER = [(0, 0), (1, 0), (0, 1), (-1, 0), (0, -1), (1, 1), (-1, -1), (2, 0), (0, 2), (-2, 0)]

async def tts(text, voice, rate, pitch, sem):
    if voice.startswith('zh-CN'):
        # 大陸聲線讀繁體字會唸錯（麼→mó、沒→mò、著→zhù），送出前轉簡體；字幕仍是繁體
        text = T2S.convert(text)
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, hashlib.sha1(f'{voice}|{text}|{rate}|{pitch}'.encode()).hexdigest() + '.mp3')
    if not (os.path.exists(path) and os.path.getsize(path) > 1000):
        async with sem:
            for attempt in range(40):  # zh-TW-YunJhe 服務端常隨機斷線（1006），多試幾次即可
                try:
                    # 同一組「文字＋參數」有時會被服務端固定回空（1006）；重試時做耳朵聽不出的 ±1～2 微調
                    dr, dp = JITTER[attempt % len(JITTER)]
                    # zh-TW-YunJhe 對句尾「。」常固定回空，偶數次嘗試先去掉句號（語調不受影響）
                    t2 = (text.rstrip('。') or text) if attempt % 2 == 0 else text
                    await asyncio.wait_for(edge_tts.Communicate(t2, voice, rate=f'{rate + dr:+d}%', pitch=f'{pitch + dp:+d}Hz').save(path + '.part'), 20)
                    if os.path.getsize(path + '.part') < 1000: raise RuntimeError('empty')
                    os.replace(path + '.part', path); break
                except Exception as e:
                    if attempt == 39: raise
                    await asyncio.sleep(min(2.0, 0.5 + attempt * 0.2))
            await asyncio.sleep(0.3)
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

# 全部台詞同一條處理鏈（不分情緒、不分分段）
EQ = 'highpass=f=80,equalizer=f=190:t=q:w=1.0:g=2,equalizer=f=3200:t=q:w=1.2:g=1.5,lowpass=f=11000,acompressor=threshold=-20dB:ratio=2.5:attack=8:release=120:makeup=2'

def ff(y, args):
    raw = subprocess.run(['ffmpeg','-v','error','-f','f32le','-ar',str(SR),'-ac','1','-i','-'] + args, input=y.astype(np.float32).tobytes(), capture_output=True, check=True).stdout
    return raw

def decode(path):
    raw = subprocess.run(['ffmpeg','-v','error','-i',path,'-ac','1','-ar',str(SR),'-f','f32le','-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32)

def master(y, persona, lufs, dst):
    y = np.frombuffer(ff(y, ['-af', EQ, '-f', 'f32le', '-']), np.float32).astype(np.float64)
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
    st = STYLE[persona][g]
    hz = int(round(BASE_HZ[persona] * st['pct'] / 100.0))
    rate = int(st['spd'])
    segs = segments(name, text)
    chunks = []
    for i, seg in enumerate(segs):
        y = await tts(seg, VOICE[persona], rate, hz, sem)
        if i: chunks.append(np.zeros(int(st['pause'] * SR)))
        chunks.append(trim(y))
    y = np.concatenate(chunks + [np.zeros(int(0.03 * SR))])
    lufs = BASE_LUFS + st['gain']
    master(y, persona, lufs, os.path.join(OUT, name + '.ogg'))
    return name, dict(persona=persona, group=g, text=text, voice=VOICE[persona], pitch_pct=st['pct'], pitch_hz=hz, rate=rate, pause=st['pause'], lufs_target=lufs)

async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--only', default='')
    ap.add_argument('--force', action='store_true')
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    todo = [j for j in jobs() if a.only in j[0] and (a.force or not os.path.exists(os.path.join(OUT, j[0] + '.ogg')))]
    sem = asyncio.Semaphore(3)
    res = []
    for rnd in range(6):
        out = await asyncio.gather(*[make(*j, sem) for j in todo], return_exceptions=True)
        res += [o for o in out if not isinstance(o, Exception)]
        todo = [j for j, o in zip(todo, out) if isinstance(o, Exception)]
        print('round', rnd, 'ok', len(res), 'failed', len(todo), flush=True)
        if not todo: break
        await asyncio.sleep(20)
    rp = os.path.join(HERE, 'voice_report.json')
    rep = json.load(open(rp, encoding='utf-8')) if os.path.exists(rp) else {}
    rep.update(dict(res))
    json.dump(rep, open(rp, 'w'), ensure_ascii=False, indent=1)
    print(len(res), 'voice files written')

if __name__ == '__main__':
    asyncio.run(main())
