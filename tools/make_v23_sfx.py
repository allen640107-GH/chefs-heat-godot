#!/usr/bin/env python3
"""v2.3 音效：快燒焦時的警示聲 burn_warn（低沉嗡鳴＋尖銳劈啪＋焦油嘶聲），與一般滋滋聲明顯不同。
程式合成，不使用付費 API。用法：python3 tools/make_v23_sfx.py"""
import os, subprocess, tempfile, wave
import numpy as np
from scipy.signal import butter, sosfilt
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio')
rng = np.random.default_rng(23)
D = 2.4
n = int(SR * D)
tt = np.arange(n) / SR
def bp(x, lo, hi): return sosfilt(butter(3, [lo, hi], 'bandpass', fs=SR, output='sos'), x)
def lp(x, f): return sosfilt(butter(3, f, 'lowpass', fs=SR, output='sos'), x)
# 低沉嗡鳴（約 92 Hz，帶緩慢顫動）
hum = np.sin(2 * np.pi * 92 * tt + 0.6 * np.sin(2 * np.pi * 3.1 * tt)) * 0.55
hum += np.sin(2 * np.pi * 184 * tt) * 0.18
# 焦油嘶聲：高頻、斷續
hiss = bp(rng.uniform(-1, 1, n), 3500, 9000) * (0.35 + 0.25 * np.sin(2 * np.pi * 7.0 * tt))
# 尖銳劈啪
crack = np.zeros(n)
for _ in range(46):
    s = rng.integers(0, n - 900)
    L = rng.integers(120, 800)
    env = np.exp(-np.arange(L) / (L / 5))
    crack[s:s + L] += bp(rng.uniform(-1, 1, L), 1800, 7500) * env * rng.uniform(0.6, 1.4)
x = hum + hiss * 0.6 + crack * 0.9
# 循環接縫淡化
f = int(SR * 0.08)
x[:f] = x[:f] * np.linspace(0, 1, f) + x[-f:] * np.linspace(1, 0, f)
x = x[:-f]
x = x / (np.max(np.abs(x)) + 1e-9) * 0.85
with tempfile.TemporaryDirectory() as td:
    w = os.path.join(td, 'a.wav')
    with wave.open(w, 'wb') as fo:
        fo.setnchannels(1); fo.setsampwidth(2); fo.setframerate(SR)
        fo.writeframes((x * 32767).astype(np.int16).tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', w, '-c:a', 'libvorbis', '-q:a', '4', os.path.join(OUT, 'burn_warn.ogg')], check=True)
print('burn_warn.ogg', len(x) / SR)
