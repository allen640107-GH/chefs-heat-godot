#!/usr/bin/env python3
"""v2.2 音效：擦乾豆腐（紙巾摩擦）、壓平蔥油餅、倒蛋奶液、撒糖、噴槍炙燒。用法：python3 tools/make_v22_sfx.py"""
import os, subprocess, tempfile, wave
import numpy as np
from scipy.signal import butter, sosfilt
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio')
rng = np.random.default_rng(22)
def t(d): return np.arange(int(SR * d)) / SR
def noise(n): return rng.uniform(-1, 1, n)
def bp(x, lo, hi): return sosfilt(butter(3, [lo, hi], 'bandpass', fs=SR, output='sos'), x)
def lp(x, f): return sosfilt(butter(3, f, 'lowpass', fs=SR, output='sos'), x)
def hp(x, f): return sosfilt(butter(3, f, 'highpass', fs=SR, output='sos'), x)
def env(n, a, r):
    e = np.ones(n); ai = int(a * SR); ri = int(r * SR)
    if ai: e[:ai] = np.linspace(0, 1, ai)
    if ri: e[-ri:] *= np.linspace(1, 0, ri)
    return e
def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with tempfile.TemporaryDirectory() as td:
        w = os.path.join(td, 'a.wav')
        with wave.open(w, 'wb') as f:
            f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR)
            f.writeframes((x * 32767).astype(np.int16).tobytes())
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', w, '-c:a', 'libvorbis', '-q:a', '4', os.path.join(OUT, name + '.ogg')], check=True)
# 擦乾：三次紙巾摩擦
n = int(SR * 0.9); x = np.zeros(n)
for k, st in enumerate([0.02, 0.3, 0.58]):
    d = 0.24; m = int(d * SR); s = int(st * SR)
    seg = bp(noise(m), 1200, 6000) * np.hanning(m)
    x[s:s + m] += seg
save('pat_dry', x, 0.6)
# 壓平：低頻悶響 + 滋滋
d = 0.45; tt = t(d)
thud = np.sin(2 * np.pi * 90 * tt) * np.exp(-tt * 18)
sz = bp(noise(len(tt)), 2500, 8000) * np.exp(-tt * 7) * 0.5
save('press_dough', thud + sz, 0.75)
# 倒蛋奶液：柔和流動
d = 1.1; tt = t(d)
flow = lp(noise(len(tt)), 900) * env(len(tt), 0.15, 0.3)
bub = bp(noise(len(tt)), 400, 1400) * (rng.random(len(tt)) > 0.997)
save('custard_pour', flow + bub * 3, 0.6)
# 撒糖：細沙沙聲
d = 0.8; n = int(SR * d); x = hp(noise(n), 5000) * (rng.random(n) > 0.6) * env(n, 0.05, 0.25)
save('sugar_sprinkle', x, 0.5)
# 噴槍：點火 + 火焰呼呼
d = 1.0; tt = t(d); n = len(tt)
click = np.zeros(n); click[:200] = noise(200) * np.linspace(1, 0, 200)
flame = bp(noise(n), 300, 3500) * env(n, 0.04, 0.25) * (0.8 + 0.2 * np.sin(2 * np.pi * 9 * tt))
save('torch', click * 0.8 + flame, 0.75)
print('sfx ok')
