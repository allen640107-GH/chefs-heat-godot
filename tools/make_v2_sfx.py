#!/usr/bin/env python3
"""v2.0 音效：醬汁滾沸、九層塔嗆香、轉場咻聲、掌聲、號角、煙火、滾奏、解鎖。用法：python3 tools/make_v2_sfx.py"""
import os, subprocess, wave, tempfile
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio')
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def noise(n): return rng.uniform(-1, 1, n)
def bp(x, lo, hi): return sosfilt(butter(3, [lo, hi], 'bandpass', fs=SR, output='sos'), x)
def hp(x, f): return sosfilt(butter(3, f, 'highpass', fs=SR, output='sos'), x)
def lp(x, f): return sosfilt(butter(3, f, 'lowpass', fs=SR, output='sos'), x)

def add(buf, x, at):
    i = int(at * SR); n = min(len(x), len(buf) - i)
    if n > 0: buf[i:i + n] += x[:n]

def save(name, x, peak=0.85):
    x = x / (np.abs(x).max() + 1e-9) * peak
    f = int(SR * 0.012)
    x[:f] *= np.linspace(0, 1, f); x[-f:] *= np.linspace(1, 0, f)
    with tempfile.NamedTemporaryFile(suffix='.wav', delete=False) as tmp: path = tmp.name
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', path, '-c:a', 'libvorbis', '-q:a', '4', os.path.join(OUT, name + '.ogg')], check=True)
    os.remove(path)

def bubble(f, d):
    x = t(d); return np.sin(2 * np.pi * (f * x + f * 4 * x * x)) * np.exp(-x * 38)

def sauce_boil():
    b = bp(noise(int(SR * 2.2)), 1500, 7000) * 0.14 * np.linspace(1, 0.25, int(SR * 2.2))
    for _ in range(70): add(b, bubble(rng.uniform(180, 520), 0.09) * rng.uniform(0.2, 0.8), rng.uniform(0, 2.05))
    return b

def basil():
    n = int(SR * 1.6); x = t(1.6)
    b = hp(noise(n), 2500) * (np.exp(-x * 2.2) * 0.7 + 0.08)
    for _ in range(130):
        add(b, hp(noise(300), 3000) * rng.uniform(0.3, 1.0) * np.exp(-np.arange(300) / 60), rng.exponential(0.4) % 1.5)
    return b

def whoosh():
    n = int(SR * 0.5); x = t(0.5)
    out = np.zeros(n)
    for k, (lo, hi) in enumerate([(200, 800), (700, 2200), (1800, 6000)]):
        out += bp(noise(n), lo, hi) * np.exp(-((x - 0.12 - 0.09 * k) / 0.08) ** 2)
    return out

def clap():
    d = rng.integers(500, 900)
    return bp(noise(d), rng.uniform(700, 1100), rng.uniform(2200, 3600)) * np.exp(-np.arange(d) / (d / 6))

def applause():
    b = np.zeros(int(SR * 3.5))
    env = lambda at: min(at / 0.4, 1.0) * min((3.45 - at) / 1.2, 1.0)
    for _ in range(620):
        at = rng.uniform(0, 3.4); add(b, clap() * env(at) * rng.uniform(0.3, 1.0), at)
    for _ in range(14):
        at = rng.uniform(0.2, 2.4); f = rng.uniform(500, 900); x = t(0.45)
        add(b, lp(np.sign(np.sin(2 * np.pi * (f * x + 180 * x * x))), 2200) * np.sin(np.pi * x / 0.45) * 0.05, at)
    return b

def brass(f, d):
    x = t(d); v = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * x)
    s = sum(np.sin(2 * np.pi * f * k * np.cumsum(v) / SR) / k ** 1.1 for k in range(1, 9))
    env = np.minimum(x / 0.02, 1) * np.minimum((d - x) / 0.12, 1)
    return lp(s, 3600) * env

def fanfare():
    b = np.zeros(int(SR * 2.3))
    for at, f, d in [(0, 523.25, .16), (.17, 523.25, .14), (.32, 523.25, .14), (.47, 659.25, .34), (.82, 587.33, .2), (1.03, 659.25, .2)]:
        add(b, brass(f, d), at)
    for f in [523.25, 659.25, 783.99, 1046.5]:
        add(b, brass(f, 1.0) * 0.6, 1.25)
    add(b, hp(noise(int(SR * 1.0)), 5000) * np.exp(-t(1.0) * 4) * 1.2, 1.25)
    return b

def firework():
    b = np.zeros(int(SR * 1.5)); x = t(0.45)
    add(b, np.sin(2 * np.pi * (600 * x + 1500 * x * x)) * 0.12 * x / 0.45, 0)
    y = t(0.9)
    add(b, lp(noise(len(y)), 900) * np.exp(-y * 5) * 1.6 + np.sin(2 * np.pi * 70 * y) * np.exp(-y * 9), 0.45)
    for _ in range(160):
        add(b, hp(noise(200), 4000) * rng.uniform(0.1, 0.6) * np.exp(-np.arange(200) / 40), 0.55 + rng.exponential(0.22) % 0.9)
    return b

def drumroll():
    b = np.zeros(int(SR * 3.0))
    at = 0.0
    while at < 2.75:
        d = 1800
        hit = (bp(noise(d), 180, 4000) + np.sin(2 * np.pi * 185 * np.arange(d) / SR)) * np.exp(-np.arange(d) / 420)
        add(b, hit * (0.25 + 0.75 * at / 2.75), at); at += 0.046
    y = t(0.3); add(b, hp(noise(len(y)), 3000) * np.exp(-y * 12) * 1.8, 2.72)
    return b

def unlock():
    b = np.zeros(int(SR * 0.8))
    for i, f in enumerate([880, 1108.7, 1318.5, 1760]):
        x = t(0.4); add(b, (np.sin(2 * np.pi * f * x) + 0.3 * np.sin(4 * np.pi * f * x)) * np.exp(-x * 9), i * 0.075)
    return b

if __name__ == '__main__':
    for n, fn, pk in [('sauce_boil', sauce_boil, .7), ('basil_sizzle', basil, .75), ('whoosh', whoosh, .7), ('applause', applause, .75),
                      ('fanfare', fanfare, .8), ('firework', firework, .85), ('drumroll', drumroll, .75), ('unlock', unlock, .7)]:
        save(n, fn(), pk)
        print(n)
