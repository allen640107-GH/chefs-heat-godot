#!/usr/bin/env python3
"""逐檔檢查主廚語音：數量與台詞清單一致、>2KB、可解碼、時長、RMS>0.03、峰值<=0.95；
加 --acting 另外量 F0/語速/能量（Praat）。"""
import json, os, sys, collections
import numpy as np
from make_voice import jobs, decode, group_of, OUT, SR
want = {n: (w, k, t) for n, w, k, t in jobs()}
have = {f[:-4] for f in os.listdir(OUT) if f.endswith('.ogg')}
fails = [f'缺檔 {n}' for n in sorted(set(want) - have)] + [f'多餘 {n}' for n in sorted(have - set(want))]
rows = []
for n in sorted(set(want) & have):
    p = os.path.join(OUT, n + '.ogg')
    y = decode(p).astype(np.float64)
    r = dict(name=n, persona=want[n][0], group=group_of(*want[n][:2]), bytes=os.path.getsize(p), dur=len(y)/SR,
             rms=float(np.sqrt(np.mean(y**2))), peak=float(np.abs(y).max()))
    r['cps'] = len([c for c in want[n][2] if '\u4e00' <= c <= '\u9fff']) / r['dur']
    if r['bytes'] <= 2048 or r['dur'] < 0.6 or r['rms'] <= 0.03 or r['peak'] > 0.95: fails.append(f'品質 {n} {r}')
    if '--acting' in sys.argv:
        import parselmouth
        f = parselmouth.Sound(y, sampling_frequency=SR).to_pitch_ac(0.01, 60, pitch_ceiling=450).selected_array['frequency']
        f = f[f > 0]
        r.update(f0=float(np.median(f)), p10=float(np.percentile(f, 10)), p90=float(np.percentile(f, 90)))
    rows.append(r)
print('files', len(rows), 'bytes_min', min(r['bytes'] for r in rows), 'dur %.2f-%.2f' % (min(r['dur'] for r in rows), max(r['dur'] for r in rows)),
      'rms_min %.3f' % min(r['rms'] for r in rows), 'peak_max %.3f' % max(r['peak'] for r in rows))
if '--acting' in sys.argv:
    g = collections.defaultdict(list)
    for r in rows: g[(r['persona'], r['group'])].append(r)
    for k, v in sorted(g.items()):
        print(k, len(v), ' '.join('%s=%.3f' % (m, np.median([x[m] for x in v])) if m == 'rms' else '%s=%.1f' % (m, np.median([x[m] for x in v])) for m in ('f0','p10','p90','cps','rms')))
    json.dump(rows, open(os.environ.get('VOICE_METRICS', '/tmp/voice_metrics.json'), 'w'), ensure_ascii=False)
print('FAIL' if fails else 'PASS', fails[:10])
sys.exit(1 if fails else 0)
