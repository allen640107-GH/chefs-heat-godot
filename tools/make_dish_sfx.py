#!/usr/bin/env python3
"""第 6、7 道菜音效（程式合成 numpy + ffmpeg → OGG）：鮭魚逼油脆裂、淋奶油、熱鍋下粉水、蓋鍋、開蓋、悶蒸迴圈。
只寫自己的 6 個檔案，不會動到既有音效。用法：python3 tools/make_dish_sfx.py"""
import os, subprocess
import numpy as np
SR = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio')
rng = np.random.default_rng(67)

def noise(n): return rng.standard_normal(n)
def bandpass(x, lo, hi):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 4) * 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g, len(x))
def T(n): return np.arange(n) / SR
def crackle(n, density, lo, hi, decay=0.004, envelope=None):
    out = np.zeros(n)
    k = max(1, int(density * n / SR))
    pos = rng.integers(0, n, k)
    L = int(decay * 8 * SR) + 8
    for p in pos:
        burst = noise(L) * np.exp(-T(L) / decay)
        e = min(n, p + L)
        out[p:e] += burst[:e - p] * rng.uniform(0.2, 1.0) ** 2 * 3
    out = bandpass(out, lo, hi)
    return out if envelope is None else out * envelope
def ring(n, at, partials, decay, amp):
    x = np.zeros(n); p = int(at * SR); t = T(n - p)
    for fr, a in partials:
        x[p:] += np.sin(2 * np.pi * fr * t + rng.uniform(0, 6)) * np.exp(-t / (decay * rng.uniform(0.6, 1.2))) * a
    x[p:p + 200] += noise(200) * np.exp(-np.arange(200) / 40) * 0.8
    return x * amp
def bubbles(n, rate, f0, f1, envelope=None):
    x = np.zeros(n)
    for _ in range(int(rate * n / SR)):
        L = int(rng.uniform(0.02, 0.06) * SR); p = rng.integers(0, max(1, n - L))
        fr = rng.uniform(f0, f1) * (1 + 1.2 * T(L) / (L / SR))
        x[p:p + L] += np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.sin(np.pi * np.arange(L) / L) ** 2 * rng.uniform(0.3, 1.0)
    return x if envelope is None else x * envelope
def save(name, x, peak):
    x = x - np.mean(x)
    x = np.tanh(x / (np.percentile(np.abs(x), 99.7) + 1e-9))
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = 160
    x[:n] *= np.linspace(0, 1, n); x[-n:] *= np.linspace(1, 0, n)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-c:a', 'libvorbis', '-q:a', '4',
                    os.path.join(OUT, name + '.ogg')], input=x.astype(np.float32).tobytes(), check=True)

# 鮭魚下鍋：魚皮貼鍋的爆裂＋逼油脆響
n = int(2.0 * SR); t = T(n); e = np.minimum(1, t / 0.02) * np.exp(-t / 0.9)
x = bandpass(noise(n), 2500, 9000) * e * 0.35 + crackle(n, 260, 1800, 9500, 0.0025, np.minimum(1, t / 0.05) * np.exp(-t / 1.3))
x[:int(0.12 * SR)] += bandpass(noise(int(0.12 * SR)), 90, 500) * np.exp(-T(int(0.12 * SR)) / 0.03) * 2.5
save('salmon_sear', x, 0.72)

# 淋奶油香草：奶油冒泡＋湯匙舀淋三下
n = int(2.2 * SR); t = T(n); e = np.minimum(1, t / 0.08) * np.clip((2.2 - t) / 0.5, 0, 1)
x = crackle(n, 420, 900, 6000, 0.0035, e) * 0.7 + bubbles(n, 45, 350, 900, e) * 0.5
for at in [0.15, 0.75, 1.35]:
    x += ring(n, at, [(2350, 0.5), (3720, 0.3)], 0.05, 0.6)
    p = int((at + 0.08) * SR); L = int(0.35 * SR)
    x[p:p + L] += bandpass(noise(L), 1500, 7000) * np.sin(np.pi * np.arange(L) / L) ** 2 * 0.9
save('baste', x, 0.66)

# 麵粉水倒進熱鍋：倒水聲 → 轟然滋啦大量蒸氣 → 滾沸冒泡
n = int(3.2 * SR); t = T(n)
burst = np.clip((t - 0.18) / 0.06, 0, 1) * (0.35 + 0.65 * np.exp(-np.maximum(t - 0.3, 0) / 0.8)) * np.clip((3.2 - t) / 0.7, 0, 1)
x = bandpass(noise(n), 1800, 11000) * burst * 1.25 + bandpass(noise(n), 500, 2500) * burst * 0.55
x += crackle(n, 900, 1500, 9000, 0.003, burst) * 0.7
pour = np.clip(t / 0.05, 0, 1) * np.clip((0.9 - t) / 0.3, 0, 1)
x += bubbles(n, 90, 280, 1100, pour) * 0.9 + bubbles(n, 60, 180, 520, burst) * 0.7
save('water_hiss', x, 0.80)

# 蓋鍋：玻璃蓋金屬圈「鏘」＋落定
n = int(0.9 * SR)
x = ring(n, 0.0, [(820, 0.8), (1390, 0.7), (2260, 0.55), (3480, 0.35), (5100, 0.2)], 0.16, 1.0)
x += ring(n, 0.11, [(900, 0.5), (1610, 0.4), (2900, 0.3)], 0.08, 0.7)
save('lid_close', x, 0.70)

# 開蓋：提起「叮」＋蒸氣「呼」湧出
n = int(1.8 * SR); t = T(n)
x = ring(n, 0.0, [(1650, 0.7), (2630, 0.5), (4100, 0.3)], 0.12, 1.0)
whoosh = np.clip((t - 0.05) / 0.18, 0, 1) * np.exp(-np.maximum(t - 0.25, 0) / 0.45)
x += bandpass(noise(n), 900, 7000) * whoosh * 0.8 + crackle(n, 500, 2000, 9000, 0.003, whoosh) * 0.5
save('lid_open', x, 0.70)

# 蓋鍋悶蒸迴圈：悶悶的滾沸＋鍋蓋輕顫
n = int(3.5 * SR)
x = bubbles(n, 55, 140, 420) * 0.9 + bandpass(noise(n), 250, 1600) * (0.55 + 0.2 * np.sin(2 * np.pi * 3.1 * T(n))) * 0.7
x += bandpass(noise(n), 3000, 7000) * 0.12
for at in [0.4, 1.27, 1.95, 2.71]:
    x += ring(n, at, [(1900, 0.18), (3100, 0.1)], 0.03, 1.0)
m = int(0.3 * SR); fade = np.linspace(0, 1, m)
y = x[:-m].copy(); y[:m] = x[:m] * fade + x[-m:] * (1 - fade)
save('steam', y, 0.55)
print('ok')
