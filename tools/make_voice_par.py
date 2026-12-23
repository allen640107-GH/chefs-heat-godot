#!/usr/bin/env python3
"""用 edge-tts（免費）zh-TW-YunJheNeural 預先生成大廚配音，轉 OGG Vorbis。
注意：edge-tts 7.x 對 zh-TW-YunJheNeural 帶 rate/pitch 參數會被服務端關閉連線，
故以原速生成，再用 ffmpeg 調語速與音調（毒舌：較快較高；溫柔：較慢較低）。
輸出：assets/voice/{persona}_{key}.ogg，替代台詞為 {persona}_{key}_2.ogg、_3.ogg"""
import json, os, subprocess, asyncio, sys
sys.path.insert(0, '/workspace/tools/edgevenv/lib/python3.13/site-packages')
import edge_tts
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'assets', 'voice')
os.makedirs(OUT, exist_ok=True)
lines = json.load(open(os.path.join(HERE, 'voice_lines.json'), encoding='utf-8'))
STYLE = {'toxic': 'asetrate=24000*1.06,aresample=24000,atempo=1.06',
         'gentle': 'asetrate=24000*0.97,aresample=24000,atempo=0.97'}
jobs = []
for k, v in lines.items():
    for w in ('toxic', 'gentle'):
        jobs.append((f'{w}_{k}', w, v[w]))
        for i, alt in enumerate(v.get(w + '_alts', [])):
            jobs.append((f'{w}_{k}_{i+2}', w, alt))
async def one(name, who, text):
    dst = os.path.join(OUT, name + '.ogg')
    if os.path.exists(dst) and os.path.getsize(dst) > 1000: return
    mp3 = dst + '.src.mp3'
    ok = False
    for attempt in range(12):
        try:
            await edge_tts.Communicate(text, 'zh-TW-YunJheNeural').save(mp3)
            if os.path.getsize(mp3) < 1000: raise RuntimeError('empty')
            ok = True
            break
        except Exception as e:
            print('retry', name, type(e).__name__, flush=True); await asyncio.sleep(2 + attempt)
    if not ok:
        print('FAILED', name, flush=True); return
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',mp3,'-ac','1','-ar','24000','-af',STYLE[who],'-c:a','libvorbis','-q:a','3',dst], check=True)
    os.remove(mp3)
SEM = asyncio.Semaphore(3)
async def guarded(*a):
    async with SEM:
        await one(*a)
async def main():
    await asyncio.gather(*[guarded(name, w, t) for name, w, t in jobs])
    for name, w, t in []:
        pass
asyncio.run(main())
print(len(jobs), 'jobs;', len([f for f in os.listdir(OUT) if f.endswith('.ogg')]), 'files')
