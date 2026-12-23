#!/usr/bin/env python3
"""程式生成爐火、光暈、柔霧煙霧貼圖（透明 PNG）。"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'img')

def save(name, rgb, a):
    Image.fromarray(np.dstack([rgb, a * 255]).clip(0, 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, name + '.png'))

def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

def mix(c0, c1, t):
    return c0 * (1 - t[..., None]) + np.array(c1, float) * t[..., None]

# 火舌：v=0 底部、1 頂端
W, H = 128, 256
yy, xx = np.mgrid[0:H, 0:W]
u = (xx - (W - 1) / 2) / (W / 2)
v = 1 - yy / (H * 0.88)
vc = np.clip(v, 0, 1)
width = 0.86 * np.sin(np.pi * np.clip(0.30 + vc * 0.70, 0, 1)) ** 0.9 + 0.02
d = np.abs(u) / width
body = np.exp(-d ** 4 * 2.2) * ss(-0.13, 0.06, v) * (1 - ss(0.66, 1.0, v))
base = np.zeros((H, W, 3)) + np.array([22, 70, 235], float)
base = mix(base, (45, 150, 255), 1 - ss(0.15, 0.95, d))
base = mix(base, (190, 238, 255), (1 - ss(0.05, 0.55, d)) * (1 - ss(0.12, 0.5, v)))
base = mix(base, (255, 150, 50), ss(0.58, 0.9, v) * 0.85)
save('fx_flame', base, body * 0.96)
core = np.exp(-(np.abs(u) / (width * 0.45)) ** 2 * 1.6) * ss(-0.08, 0.1, v) * (1 - ss(0.22, 0.62, v))
col = mix(np.zeros((H, W, 3)) + np.array([60, 140, 255], float), (200, 240, 255), 1 - ss(0.0, 0.4, v))
save('fx_flame_core', col, core * 0.9)

# 光暈
N = 128
yy, xx = np.mgrid[0:N, 0:N]
r = np.hypot(xx - (N - 1) / 2, yy - (N - 1) / 2) / (N / 2)
save('fx_glow', np.zeros((N, N, 3)) + 255, np.exp(-r ** 2 * 3.2) * (1 - ss(0.8, 1.0, r)))

# 柔霧煙團：fbm 雜訊 × 羽化圓形
N = 256
rng = np.random.default_rng(7)
noise = np.zeros((N, N))
for octave, amp in ((8, 1.0), (16, 0.55), (32, 0.28), (64, 0.12)):
    g = rng.random((octave + 1, octave + 1))
    noise += amp * ndimage.zoom(g, N / (octave + 1), order=3)[:N, :N]
noise = (noise - noise.min()) / (noise.max() - noise.min())
yy, xx = np.mgrid[0:N, 0:N]
wx = (noise - 0.5) * 0.35
r = np.hypot((xx - (N - 1) / 2) / (N / 2) + wx, (yy - (N - 1) / 2) / (N / 2) - wx)
a = (1 - ss(0.15, 0.92, r)) * (0.25 + 0.95 * ss(0.2, 0.85, noise))
a *= 1 - ss(0.82, 0.98, np.hypot((xx - (N - 1) / 2), (yy - (N - 1) / 2)) / (N / 2))
a = ndimage.gaussian_filter(np.clip(a, 0, 1), 3)
save('fx_smoke', np.zeros((N, N, 3)) + 255, a)
