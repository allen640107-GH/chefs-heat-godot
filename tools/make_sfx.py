#!/usr/bin/env python3
"""程式合成《火候大師》料理音效（numpy + ffmpeg → OGG Vorbis）。"""
import numpy as np, wave, subprocess, os, sys
SR = 32000
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio')
rng = np.random.default_rng(7)

def noise(n): return rng.standard_normal(n)

def bandpass(x, lo, hi):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1/SR)
    g = 1/(1+(lo/np.maximum(f,1e-3))**4) * 1/(1+(f/hi)**4)
    return np.fft.irfft(X*g, len(x))

def lowpass(x, hi):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1/SR)
    return np.fft.irfft(X/(1+(f/hi)**4), len(x))

def env(n, a, d):
    t = np.arange(n)/SR
    return np.minimum(1, t/max(a,1e-4)) * np.exp(-t/d)

def crackle(n, density, lo, hi, decay=0.004, amp=1.0):
    """隨機瞬態爆裂（油泡破裂）"""
    out = np.zeros(n)
    k = max(1, int(density*n/SR))
    pos = rng.integers(0, n, k)
    L = int(decay*8*SR)+8
    tt = np.arange(L)/SR
    for p in pos:
        burst = noise(L) * np.exp(-tt/decay)
        e = min(n, p+L)
        out[p:e] += burst[:e-p] * rng.uniform(0.3, 1.0)
    return bandpass(out, lo, hi) * amp

def loopify(x, xf=0.25):
    """交叉淡化首尾，做成無縫 loop"""
    m = int(xf*SR)
    fade = np.linspace(0, 1, m)
    head = x[:m]*fade + x[-m:]*(1-fade)
    y = x[:-m].copy(); y[:m] = head
    return y

def norm(x, peak=0.89):
    x = x - np.mean(x)
    return x / (np.max(np.abs(x))+1e-9) * peak

def save(name, x, q=4):
    x = norm(x)
    p = os.path.join(OUT, name + '.wav')
    with wave.open(p, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x*32767).astype(np.int16).tobytes())
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i',p,'-c:a','libvorbis','-q:a',str(q), os.path.join(OUT, name+'.ogg')], check=True)
    os.remove(p)
    print(name, round(os.path.getsize(os.path.join(OUT, name+'.ogg'))/1024), 'KB')

os.makedirs(OUT, exist_ok=True)

# 1) 滋滋煎烤 loop：細碎高頻爆裂 + 中頻油泡 + 底層嘶聲
n = int(4.0*SR)
s = crackle(n, 900, 1800, 9000, 0.003, 1.0) + crackle(n, 120, 500, 2500, 0.012, 1.4) + bandpass(noise(n), 2500, 11000)*0.25
save('sizzle', loopify(s), 3)

# 2) 油炸細密氣泡 loop（炸雞）：更密集、更細的氣泡 + 低頻滾油
n = int(4.0*SR)
f = crackle(n, 2600, 2500, 12000, 0.0018, 1.0) + crackle(n, 300, 700, 3000, 0.008, 0.9) + bandpass(noise(n), 3000, 13000)*0.35
t = np.arange(n)/SR
f += lowpass(noise(n), 300)*0.6*(0.7+0.3*np.sin(2*np.pi*1.3*t))
save('fry', loopify(f), 3)

# 3) 點火：瓦斯旋鈕喀噠 x3 + 呼一聲點燃
n = int(1.6*SR); x = np.zeros(n)
for i, at in enumerate([0.02, 0.13, 0.24]):
    L = int(0.05*SR); p = int(at*SR)
    c = bandpass(noise(L), 1500, 7000)*env(L, 0.0005, 0.006) + np.sin(2*np.pi*320*np.arange(L)/SR)*env(L,0.0005,0.01)*0.6
    x[p:p+L] += c*(1.0 if i<2 else 1.4)
p = int(0.27*SR); L = n-p
whoosh = bandpass(noise(L), 150, 2200) * (np.minimum(1, np.arange(L)/SR/0.05) * np.exp(-np.arange(L)/SR/0.35))
x[p:] += whoosh*2.2
save('ignite', x)

# 4) 火力旋鈕喀噠
n = int(0.25*SR)
x = bandpass(noise(n), 1200, 6500)*env(n,0.0005,0.008) + np.sin(2*np.pi*380*np.arange(n)/SR)*env(n,0.0005,0.012)*0.5
save('click', x)

# 5) 倒油：黏稠流動汩汩聲（濾波噪聲 + 緩慢調變）
n = int(1.3*SR); t = np.arange(n)/SR
g = bandpass(noise(n), 300, 1800)
g *= 0.6+0.4*np.sin(2*np.pi*7*t + 2*np.sin(2*np.pi*2.3*t))
g *= np.minimum(1, t/0.15) * np.clip((1.3-t)/0.3, 0, 1)
glug = np.zeros(n)
for at in [0.3, 0.55, 0.8, 1.0]:
    L = int(0.12*SR); p = int(at*SR); tt = np.arange(L)/SR
    fr = 180 + 260*tt/0.12
    glug[p:p+L] += np.sin(2*np.pi*np.cumsum(fr)/SR)*np.exp(-tt/0.04)*0.8
save('oil', g + glug)

# 6) 打蛋：蛋殼脆裂「喀」+ 蛋液落入鍋中「啪滋」
n = int(0.9*SR); x = np.zeros(n)
for at, a in [(0.0, 1.0), (0.06, 0.7)]:
    L = int(0.08*SR); p = int(at*SR)
    x[p:p+L] += bandpass(noise(L), 2000, 9000)*env(L, 0.0004, 0.008)*a
    x[p:p+L] += np.sin(2*np.pi*1400*np.arange(L)/SR)*env(L,0.0004,0.006)*0.4*a
p = int(0.22*SR); L = n-p; tt = np.arange(L)/SR
splat = lowpass(noise(L), 900)*np.exp(-tt/0.09)*2.0 + bandpass(noise(L), 1500, 6000)*np.exp(-tt/0.25)*0.5
x[p:] += splat
save('crack', x)

# 7) 翻面：鍋鏟金屬刮擦 + 食材落回鍋面「啪」+ 滋聲加劇
n = int(1.0*SR); x = np.zeros(n); t = np.arange(n)/SR
L = int(0.35*SR)
scr = bandpass(noise(L), 1800, 7000)*np.sin(np.pi*np.arange(L)/L)**1.5
x[:L] += scr*0.8
p = int(0.42*SR); L2 = n-p; tt = np.arange(L2)/SR
x[p:] += lowpass(noise(L2), 700)*np.exp(-tt/0.05)*2.5
x[p:] += crackle(L2, 1500, 1500, 9000, 0.003)*np.exp(-tt/0.3)*0.8
save('flip', x)

# 8) 下奶油：奶油落鍋融化的柔和滋滋（較低頻、圓潤）
n = int(1.6*SR); t = np.arange(n)/SR
b = crackle(n, 700, 900, 6000, 0.004) + bandpass(noise(n), 1200, 7000)*0.3
b *= np.minimum(1, t/0.1) * np.clip((1.6-t)/0.5, 0, 1)
p = int(0.0*SR); L = int(0.15*SR)
b[:L] += lowpass(noise(L), 600)*env(L,0.002,0.05)*1.5
save('butter', b)

# 9) 翻炒／翻動：鍋鏟連續翻動刮鍋 + 食材翻滾
n = int(1.1*SR); x = np.zeros(n)
for at in [0.0, 0.32, 0.64]:
    p = int(at*SR); L = int(0.28*SR)
    x[p:p+L] += bandpass(noise(L), 1200, 6500)*np.sin(np.pi*np.arange(L)/L)**1.2*0.9
    q = p + int(0.18*SR); L2 = int(0.12*SR)
    if q+L2 <= n: x[q:q+L2] += lowpass(noise(L2), 800)*env(L2,0.002,0.03)*1.2
x += crackle(n, 600, 1500, 8000, 0.003)*0.35
save('stir', x)

# 10) 起鍋／撈起瀝油：鏟起 + 鍋具輕碰 + 油滴落
n = int(1.0*SR); x = np.zeros(n)
L = int(0.3*SR)
x[:L] += bandpass(noise(L), 1500, 6000)*np.sin(np.pi*np.arange(L)/L)*0.7
for at, fr in [(0.35, 2100), (0.42, 3100)]:
    p = int(at*SR); L2 = n-p; tt = np.arange(L2)/SR
    x[p:] += np.sin(2*np.pi*fr*tt)*np.exp(-tt/0.12)*0.5 + bandpass(noise(L2), 1000, 5000)*np.exp(-tt/0.01)*0.6
for at in [0.55, 0.66, 0.78, 0.9]:
    p = int(at*SR); L2 = n-p; tt = np.arange(L2)/SR
    fr = 900 + 1500*tt/0.05
    x[p:] += np.sin(2*np.pi*np.cumsum(fr)/SR)*np.exp(-tt/0.02)*0.35
save('plate', x)

# 11) 下鍋：食材入鍋「滋——」爆起
n = int(1.4*SR); t = np.arange(n)/SR
x = crackle(n, 1800, 1400, 10000, 0.003) * np.minimum(1, t/0.04) * np.exp(-t/0.7)
x += lowpass(noise(n), 800)*np.exp(-t/0.04)*1.5
save('drop', x)

def tone(freq, dur, vol=1.0, harm=(1, 0.4, 0.15)):
    n = int(dur*SR); t = np.arange(n)/SR
    y = sum(h*np.sin(2*np.pi*freq*(k+1)*t) for k, h in enumerate(harm))
    return y*env(n, 0.01, dur*0.45)*vol

def seq(notes, total):
    x = np.zeros(int(total*SR))
    for at, fr, du, v in notes:
        y = tone(fr, du, v); p = int(at*SR); e = min(len(x), p+len(y))
        x[p:e] += y[:e-p]
    return x

# 12) 評分音效
save('grade_s', seq([(0,523,0.25,1),(0.12,659,0.25,1),(0.24,784,0.25,1),(0.36,1047,0.9,1.1),(0.36,1319,0.9,0.5),(0.6,1568,0.7,0.4)], 1.6))
save('grade_a', seq([(0,587,0.25,1),(0.14,740,0.25,1),(0.28,880,0.8,1)], 1.3))
save('grade_b', seq([(0,523,0.3,1),(0.18,659,0.6,0.9)], 1.0))
n = int(1.2*SR); t = np.arange(n)/SR
fail = np.sin(2*np.pi*np.cumsum(220*np.exp(-t*0.5))/SR)*env(n,0.01,0.5) + 0.5*np.sin(2*np.pi*np.cumsum(160*np.exp(-t*0.5))/SR)*env(n,0.01,0.6)
save('grade_fail', fail)

# 13) 廚房環境底噪 loop：抽油煙機低頻嗡鳴 + 柔和氣流
n = int(8.0*SR); t = np.arange(n)/SR
hum = 0.5*np.sin(2*np.pi*100*t) + 0.25*np.sin(2*np.pi*200*t) + 0.1*np.sin(2*np.pi*300*t)
hum *= 0.85 + 0.15*np.sin(2*np.pi*0.25*t)
air = lowpass(noise(n), 500)*0.9 + bandpass(noise(n), 500, 1800)*0.12
amb = hum*0.35 + air
save('ambient', loopify(amb, 0.5), 2)

# 14) 按鈕
n = int(0.12*SR)
save('tap', np.sin(2*np.pi*660*np.arange(n)/SR)*env(n,0.002,0.03) + bandpass(noise(n),2000,6000)*env(n,0.001,0.006)*0.3)
