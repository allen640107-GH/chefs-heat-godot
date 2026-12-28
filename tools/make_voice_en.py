#!/usr/bin/env python3
"""英文主廚配音（免費 edge-tts）。輸出 assets/voice/en_{persona}_{key}[_n].ogg
英文毒舌大廚＝en-US-ChristopherNeural（低沉、年長）；英文溫柔師父＝en-GB-RyanNeural（溫暖）。
與中文版相同：只用原生語速／音高做小幅情緒變化，不做移調；同一條 EQ／壓縮鏈。
用法：python3 tools/make_voice_en.py [--only 片段] [--force]
"""
import argparse, asyncio, json, os, re, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_voice as mv

VOICE_EN = {'toxic': 'en-US-ChristopherNeural', 'gentle': 'en-GB-RyanNeural'}
LINES_EN = json.load(open(os.path.join(mv.HERE, 'i18n', 'en_lines.json'), encoding='utf-8'))

def jobs_en():
    for name, persona, key, _t in mv.jobs():
        if name in LINES_EN:
            yield 'en_' + name, persona, key, LINES_EN[name]

def segments_en(text):
    parts = [p for p in re.findall(r'.+?(?:[.!?…]+["”]?|$)', text) if re.search(r'\w', p)]
    if len(parts) == 1 and ',' in parts[0]:
        a, b = parts[0].split(',', 1)
        if len(a.strip()) >= 6 and len(b.strip()) >= 6:
            parts = [a + ',', b]
    return [p.strip() for p in parts] or [text]

async def make_en(name, persona, key, text, sem):
    g = mv.group_of(persona, key)
    st = mv.STYLE[persona][g]
    hz = int(round(mv.BASE_HZ[persona] * st['pct'] / 100.0))
    rate = int(st['spd'])
    chunks = []
    for i, seg in enumerate(segments_en(text)):
        y = await mv.tts(seg, VOICE_EN[persona], rate, hz, sem)
        if i: chunks.append(np.zeros(int(st['pause'] * mv.SR)))
        chunks.append(mv.trim(y))
    y = np.concatenate(chunks + [np.zeros(int(0.03 * mv.SR))])
    lufs = mv.BASE_LUFS + st['gain']
    mv.master(y, persona, lufs, os.path.join(mv.OUT, name + '.ogg'))
    return name, dict(persona=persona, group=g, text=text, voice=VOICE_EN[persona], pitch_pct=st['pct'], pitch_hz=hz, rate=rate, lang='en')

async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--only', default='')
    ap.add_argument('--force', action='store_true')
    a = ap.parse_args()
    todo = [j for j in jobs_en() if a.only in j[0] and (a.force or not os.path.exists(os.path.join(mv.OUT, j[0] + '.ogg')))]
    sem = asyncio.Semaphore(3)
    res = []
    for rnd in range(6):
        out = await asyncio.gather(*[make_en(*j, sem) for j in todo], return_exceptions=True)
        res += [o for o in out if not isinstance(o, Exception)]
        todo = [j for j, o in zip(todo, out) if isinstance(o, Exception)]
        print('round', rnd, 'ok', len(res), 'failed', len(todo), flush=True)
        if not todo: break
        await asyncio.sleep(10)
    print(len(res), 'english voice files written')

if __name__ == '__main__':
    asyncio.run(main())
