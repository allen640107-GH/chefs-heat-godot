#!/usr/bin/env python3
"""街機版美術：把 tools/art_src/ 的原圖加工成遊戲素材，並以程式繪製實體街機按鈕、面板、招牌與開機畫面。
用法：python3 tools/make_arcade_assets.py"""
import os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance, ImageChops
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC = os.path.join(ROOT, 'tools', 'art_src')
OUT = os.path.join(ROOT, 'assets', 'img')
FONT = '/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'
TC = 3  # ttc 索引：Noto Sans CJK TC

def src(n): return Image.open(os.path.join(SRC, n))
def out(n): return os.path.join(OUT, n)

def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

# ---------- 去背（藍幕） ----------
def chroma(im, t0=42, t1=115):
    a = np.asarray(im.convert('RGB')).astype(np.float32)
    h, w, _ = a.shape
    border = np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]])
    bg = np.median(border, axis=0)
    d = np.sqrt(((a - bg) ** 2).sum(axis=2))
    cand = d < t1
    lab, n = ndimage.label(cand)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    keep = np.isin(lab, list(edge))
    # 被主體包住的背景洞（手臂與身體之間等）：顏色非常接近背景才算
    tight = d < t0
    lab2, n2 = ndimage.label(tight)
    sizes = ndimage.sum(tight, lab2, range(n2 + 1))
    keep |= np.isin(lab2, np.nonzero(sizes > 150)[0]) & tight
    keep = ndimage.binary_dilation(keep, iterations=2)
    alpha = np.where(keep, smooth(d, t0, t1), 1.0)
    # 邊緣一律收 1px 並去藍色溢色
    soft = ndimage.binary_dilation(alpha < 0.98, iterations=3)
    rgb = a.copy()
    mx = np.maximum(rgb[..., 0], rgb[..., 1])
    spill = soft & (rgb[..., 2] > mx)
    rgb[..., 2] = np.where(spill, mx, rgb[..., 2])
    alpha = np.minimum(alpha, ndimage.uniform_filter(ndimage.grey_erosion(alpha, size=3), 2))
    res = np.dstack([rgb, alpha * 255]).clip(0, 255).astype(np.uint8)
    r = Image.fromarray(res, 'RGBA')
    bb = r.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox()
    return r.crop(bb)

def make_art():
    for d in ['egg', 'steak', 'scramble', 'greens', 'chicken']:
        src('hero_%s.jpg' % d).convert('RGB').save(out('hero_%s.webp' % d), quality=86, method=6)
    c = chroma(src('hero_chef_raw.jpg'))
    c.save(out('chef_hero.png'), optimize=True)
    for n in ['ic_flip', 'ic_stir', 'ic_serve', 'ic_fryer']:
        ic = chroma(src(n + '.jpg'), 30, 90)
        side = max(ic.size) + 24
        sq = Image.new('RGBA', (side, side), (0, 0, 0, 0))
        sq.alpha_composite(ic, ((side - ic.width) // 2, (side - ic.height) // 2))
        sq.resize((384, 384), Image.LANCZOS).save(out(n + '.png'), optimize=True)
    bg = src('key_art_wide.jpg').convert('RGB').resize((960, 540), Image.LANCZOS)
    bg = bg.filter(ImageFilter.GaussianBlur(7))
    ImageEnhance.Brightness(bg).enhance(0.42).save(out('menu_bg.webp'), quality=80)

# ---------- 實體按鈕（高度場打光） ----------
LIGHT = np.array([-0.35, -0.75, 0.56]); LIGHT /= np.linalg.norm(LIGHT)

def sdf_rrect(W, H, half_w, half_h, r):
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    x = x + 0.5 - W / 2; y = y + 0.5 - H / 2
    qx = np.abs(x) - (half_w - r); qy = np.abs(y) - (half_h - r)
    d = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2) + np.minimum(np.maximum(qx, qy), 0) - r
    return d, x, y

def shade(height, mask):
    gy, gx = np.gradient(height)
    n = np.dstack([-gx, -gy, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    lam = np.clip(n @ LIGHT, 0, 1)
    half = LIGHT + np.array([0, 0, 1.0]); half /= np.linalg.norm(half)
    spec = np.clip(n @ half, 0, 1) ** 38
    return lam, spec

def rgba(rgb, alpha):
    return Image.fromarray(np.dstack([rgb, alpha * 255]).clip(0, 255).astype(np.uint8), 'RGBA')

def button_set(name, W, H, r, bezel_w):
    S = 3  # 超取樣
    ww, hh = W * S, H * S
    hw, hh2 = ww / 2 - 2 * S, hh / 2 - 2 * S
    rr_ = min(r * S, hw, hh2)
    bw = bezel_w * S
    # 外框：拉絲金屬圓弧斷面
    d, x, y = sdf_rrect(ww, hh, hw, hh2, rr_)
    mask = np.clip(0.5 - d, 0, 1)
    t = np.clip(-d / bw, 0, 1)
    height = np.sin(t * math.pi) * bw * 0.55
    height = np.where(-d > bw, -bw * 0.5 * smooth(-d, bw, bw * 1.25), height)
    lam, spec = shade(height, mask)
    base = 52 + 120 * lam + 210 * spec
    rng = np.random.default_rng(3)
    brush = ndimage.uniform_filter1d(rng.normal(0, 1, base.shape), 25 * S, axis=1) * 30
    base = base + brush
    well = smooth(-d, bw * 1.0, bw * 1.15)  # 中間凹槽（深色）
    col = np.dstack([base, base * 0.98, base * 0.95])
    col = col * (1 - well[..., None]) + np.array([16, 10, 8]) * well[..., None]
    rim = np.clip(1 - np.abs(d + 1.5 * S) / (1.5 * S), 0, 1)
    col = col * (1 - rim[..., None] * 0.6)
    rgba(col, mask).resize((W, H), Image.LANCZOS).save(out('btn_%s_bezel.png' % name), optimize=True)
    # 按鈕帽（灰階，遊戲中乘上顏色）
    inset = bw * 1.12
    d2, x, y = sdf_rrect(ww, hh, hw - inset, hh2 - inset, max(rr_ - inset, 4 * S))
    m2 = np.clip(0.5 - d2, 0, 1)
    bev = min(16 * S, (hh2 - inset) * 0.45)
    t = np.clip(-d2 / bev, 0, 1)
    dome = bev * 0.75 * np.sqrt(np.clip(1 - (1 - t) ** 2, 0, 1))
    lam, spec = shade(dome, m2)
    grad = np.clip((y + (hh2 - inset)) / (2 * (hh2 - inset)), 0, 1)
    v = 150 + 105 * lam + 22 * (1 - grad) - 34 * grad
    v = np.where(t < 0.12, v * 0.72, v)
    rgba(np.dstack([v, v, v]), m2).resize((W, H), Image.LANCZOS).save(out('btn_%s_cap.png' % name), optimize=True)
    # 高光（不染色）：頂部弧形反射＋邊緣亮點＋底部反光
    d3, _, _ = sdf_rrect(ww, hh, hw - inset - bev * 0.45, hh2 - inset - bev * 0.45, max(rr_ - inset - bev * 0.45, 3 * S))
    top = np.clip(0.5 - d3 / 2, 0, 1) * np.clip(1 - (y + (hh2 - inset)) / ((hh2 - inset) * 0.82), 0, 1)
    under = np.clip(1 - np.abs(d2 + bev * 0.35) / (3 * S), 0, 1) * smooth(y, (hh2 - inset) * 0.35, hh2 - inset) * 0.45
    a = np.clip(top * 0.55 + spec * m2 * 0.9 * (y < 0) + under, 0, 1)
    a = ndimage.gaussian_filter(a, 1.2 * S)
    rgba(np.full((hh, ww, 3), 255.0), a * m2).resize((W, H), Image.LANCZOS).save(out('btn_%s_gloss.png' % name), optimize=True)

def make_panel():
    W, H = 384, 192
    steel = src('panel_steel.jpg').convert('L').resize((768, 432), Image.LANCZOS).crop((100, 100, 100 + W, 100 + H))
    st = np.asarray(steel).astype(np.float32)
    st = (st - st.mean()) * 1.3 + 62
    d, x, y = sdf_rrect(W, H, W / 2 - 1, H / 2 - 1, 34)
    mask = np.clip(0.5 - d, 0, 1)
    t = np.clip(-d / 12, 0, 1)
    lam, spec = shade(np.sin(t * math.pi / 2) * 9, mask)
    v = st * (0.55 + 0.75 * lam) + 150 * spec * (t < 1)
    v += 26 * (1 - (y + H / 2) / H)
    col = np.dstack([v * 1.03, v, v * 0.98])
    im = rgba(col, mask)
    dr = ImageDraw.Draw(im)
    for cx, cy in [(26, 26), (W - 26, 26), (26, H - 26), (W - 26, H - 26)]:
        dr.ellipse([cx - 10, cy - 9, cx + 10, cy + 11], fill=(10, 8, 8, 255))
        for k in range(9, 0, -1):
            g = 90 + (9 - k) * 16
            dr.ellipse([cx - k, cy - k - (9 - k) * 0.3, cx + k, cy + k - (9 - k) * 0.3], fill=(g, g, g - 8, 255))
        dr.line([cx - 5, cy - 5, cx + 4, cy + 3], fill=(40, 36, 34, 255), width=3)
    im.save(out('panel_steel9.png'), optimize=True)

def make_flame_icon():
    S = 4; W = 96
    im = Image.new('RGBA', (W * S, W * S), (0, 0, 0, 0))
    def drop(cx, top, bot, half, color):
        pts = []
        for i in range(61):
            a = i / 60.0
            yy = top + (bot - top) * a
            wdt = half * math.sin(math.pi * a ** 1.55) if a < 1 else 0
            pts.append(((cx + wdt) * S, yy * S))
        for i in range(60, -1, -1):
            a = i / 60.0
            yy = top + (bot - top) * a
            wdt = half * math.sin(math.pi * a ** 1.55) if a < 1 else 0
            pts.append(((cx - wdt) * S, yy * S))
        ImageDraw.Draw(im).polygon(pts, fill=color)
    drop(48, 2, 94, 36, (30, 110, 255, 255))
    drop(48, 22, 92, 24, (70, 190, 255, 255))
    drop(48, 44, 90, 14, (215, 250, 255, 255))
    im.resize((W, W), Image.LANCZOS).save(out('flame_ico.png'), optimize=True)

# ---------- 招牌字 ----------
def font(sz): return ImageFont.truetype(FONT, sz, index=TC)

def word(text, size, colors, shear=0.16, pad=60):
    """熱血招牌字：漸層填色＋深色厚邊＋亮色外框＋立體擠出＋外光。"""
    f = font(size)
    bb = f.getbbox(text)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    W, H = tw + pad * 2 + int(th * shear) + 20, th + pad * 2 + 20
    base = Image.new('L', (W, H), 0)
    ImageDraw.Draw(base).text((pad - bb[0], pad - bb[1]), text, font=f, fill=255)
    g0 = np.asarray(base).astype(np.float32) / 255.0
    dist = ndimage.distance_transform_edt(g0 < 0.5)
    def mask(stroke):
        # 以距離場加粗（FreeType 描邊在筆畫交疊處會留針孔）
        a = np.maximum(g0, np.clip(stroke - dist + 0.5, 0, 1))
        m = Image.fromarray((a * 255).astype(np.uint8), 'L')
        if shear:
            m = m.transform((W, H), Image.AFFINE, (1, shear, -shear * H * 0.6, 0, 1, 0), resample=Image.BICUBIC)
        return m
    k = size / 150.0
    inner = mask(max(1, int(3 * k)))
    dark = mask(int(13 * k))
    rim = mask(int(19 * k))
    canvas = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    def paste(col, m, off=(0, 0)):
        layer = Image.new('RGBA', (W, H), col + (0,))
        a = Image.new('L', (W, H), 0); a.paste(m, off)
        layer.putalpha(a)
        canvas.alpha_composite(layer)
    glow = rim.filter(ImageFilter.GaussianBlur(18 * k))
    paste((255, 90, 0), glow.point(lambda v: min(255, int(v * 1.25))))
    depth = int(14 * k)
    for i in range(depth, 0, -1):
        paste((92, 16, 6), rim, (int(i * 0.45), i))
    paste((255, 238, 190), rim)
    paste((66, 10, 4), dark)
    grad = np.zeros((H, W, 3), np.float32)
    ys = np.clip((np.arange(H) - pad) / max(th, 1), 0, 1)
    stops = [0.0, 0.46, 0.52, 1.0]
    for ch in range(3):
        grad[..., ch] = np.interp(ys, stops, [c[ch] for c in colors])[:, None]
    g = Image.fromarray(grad.astype(np.uint8), 'RGB').convert('RGBA')
    g.putalpha(inner)
    canvas.alpha_composite(g)
    edge = ImageChops.subtract(inner, ImageChops.offset(inner, 0, int(4 * k)))
    paste((255, 255, 235), edge.point(lambda v: int(v * 0.85)))
    return canvas.crop(canvas.getbbox())

def plate(w, h, skew):
    im = Image.new('RGBA', (w + skew + 20, h + 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    def para(off, col, grow=0):
        d.polygon([(skew + off[0] - grow, off[1] - grow), (w + skew + off[0] + grow, off[1] - grow), (w + off[0] + grow, h + off[1] + grow), (off[0] - grow, h + off[1] + grow)], fill=col)
    para((10, 14), (0, 0, 0, 150))
    para((8, 8), (255, 214, 110, 255), 0)
    para((8, 8), (190, 24, 18, 255), -7)
    d.polygon([(skew + 8, 16), (w + skew - 2, 16), (w + skew - 16, 16 + h * 0.36), (skew - 8, 16 + h * 0.36)], fill=(226, 52, 30, 255))
    return im

GOLD = [(255, 253, 214), (255, 214, 52), (255, 158, 20), (232, 70, 8)]
WHITE = [(255, 255, 255), (255, 252, 240), (255, 232, 196), (255, 206, 150)]

def make_logo():
    a = word('火候大師', 210, GOLD)
    b = word('廚房實戰', 110, WHITE)
    # 兩行版
    pw, ph = b.width + 60, b.height + 6
    p = plate(pw, ph, 40)
    W = max(a.width, p.width + 80); H = a.height + p.height - 26
    v = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    v.alpha_composite(p, (W - p.width - 6, a.height - 30))
    v.alpha_composite(b, (W - p.width - 6 + (p.width - b.width) // 2, a.height - 30 + (p.height - b.height) // 2 - 2))
    v.alpha_composite(a, (0, 0))
    v.crop(v.getbbox()).save(out('logo_v.png'), optimize=True)
    # 一行版
    c = word('火候大師', 150, GOLD); e = word('廚房實戰', 92, WHITE)
    p = plate(e.width + 46, max(e.height - 8, 112), 30)
    W = c.width + p.width - 6; H = max(c.height, p.height)
    hh = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    py = (H - p.height) // 2 + 6
    hh.alpha_composite(p, (c.width - 14, py))
    hh.alpha_composite(e, (c.width - 14 + (p.width - e.width) // 2, py + (p.height - e.height) // 2 - 2))
    hh.alpha_composite(c, (0, (H - c.height) // 2))
    hh.crop(hh.getbbox()).save(out('logo_h.png'), optimize=True)

def make_splash():
    bg = src('key_art_wide.jpg').convert('RGB').resize((1280, 720), Image.LANCZOS)
    sh = np.zeros((720, 1280), np.float32)
    y = np.arange(720)[:, None]
    sh = smooth(y.astype(np.float32), 430, 720) * 0.82 * np.ones((720, 1280))
    a = np.asarray(bg).astype(np.float32) * (1 - sh[..., None])
    im = Image.fromarray(a.astype(np.uint8)).convert('RGBA')
    logo = Image.open(out('logo_h.png'))
    lw = 880; lg = logo.resize((lw, int(logo.height * lw / logo.width)), Image.LANCZOS)
    im.alpha_composite(lg, ((1280 - lw) // 2, 720 - lg.height - 34))
    im.convert('RGB').save(out('boot_splash.png'), optimize=True)

def make_sfx():
    import subprocess, tempfile, wave
    R = 44100
    def save(name, x):
        x = np.clip(x / max(1e-6, np.abs(x).max()) * 0.8, -1, 1)
        wav = os.path.join(tempfile.gettempdir(), name + '.wav')
        with wave.open(wav, 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
            w.writeframes((x * 32767).astype(np.int16).tobytes())
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-c:a', 'libvorbis', '-q:a', '5', os.path.join(ROOT, 'assets', 'audio', name + '.ogg')], check=True)
    rng = np.random.default_rng(7)
    def t(d): return np.arange(int(R * d)) / R
    # 街機鍵：微動開關喀噠＋短促電子音
    a = t(0.16)
    click = rng.normal(0, 1, a.size) * np.exp(-a * 420) * 0.9
    body = np.sin(2 * np.pi * 180 * a) * np.exp(-a * 60)
    blip = np.sign(np.sin(2 * np.pi * np.where(a < 0.035, 660, 990) * a)) * np.exp(-a * 32) * 0.28
    save('arcade', click + body + blip)
    # 開火：上行琶音＋火焰呼嘯
    a = t(0.62)
    x = np.zeros_like(a)
    for i, f in enumerate([523, 659, 784, 1047]):
        s = a - i * 0.055; on = s >= 0
        x += np.where(on, (np.sign(np.sin(2 * np.pi * f * s)) * 0.25 + np.sin(2 * np.pi * f * s)) * np.exp(-np.maximum(s, 0) * (14 if i < 3 else 6)), 0) * 0.5
    noise = ndimage.uniform_filter1d(rng.normal(0, 1, a.size), 14)
    x += noise * np.sin(np.pi * np.clip(a / 0.62, 0, 1)) ** 2 * 1.3
    save('coin_start', x)

if __name__ == '__main__':
    make_art()
    button_set('round', 256, 256, 128, 20)
    button_set('rect', 240, 160, 46, 13)
    make_panel()
    make_flame_icon()
    make_logo()
    make_splash()
    make_sfx()
    print('ok')


def make_plates():
    """完美熟度擺盤：與其他結算圖同款圓角金框（整個盤子完整入鏡）。"""
    for k in ['egg', 'steak', 'scramble', 'greens', 'chicken']:
        im = Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_src', 'plate_%s.jpg' % k)).convert('RGB')
        W, H, S = 768, 576, 3
        sc = max(W / im.width, H / im.height)
        im = im.resize((round(im.width * sc), round(im.height * sc)), Image.LANCZOS)
        im = im.crop(((im.width - W) // 2, (im.height - H) // 2, (im.width - W) // 2 + W, (im.height - H) // 2 + H))
        big = im.resize((W * S, H * S), Image.LANCZOS).convert('RGBA')
        d = ImageDraw.Draw(big)
        d.rounded_rectangle((3 * S, 3 * S, (W - 3) * S, (H - 3) * S), radius=28 * S, outline=(245, 205, 108, 255), width=6 * S)
        m = Image.new('L', big.size, 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, W * S - 1, H * S - 1), radius=32 * S, fill=255)
        big.putalpha(m)
        big.resize((W, H), Image.LANCZOS).save(os.path.join('assets', 'img', 'plated_%s.webp' % k), quality=88)


def fade_chefs():
    """主廚立繪下緣羽化，避免平切邊（已處理過的不重做）。"""
    import glob
    for f in glob.glob(os.path.join('assets', 'img', 'chef_*.png')):
        a = np.asarray(Image.open(f).convert('RGBA')).astype(np.float32).copy()
        if a[-1, :, 3].max() < 8:
            continue
        n = int(a.shape[0] * 0.07)
        ramp = np.linspace(1.0, 0.0, n)
        a[-n:, :, 3] *= (ramp * ramp * (3 - 2 * ramp))[:, None]
        Image.fromarray(a.astype(np.uint8), 'RGBA').save(f)


make_plates()
fade_chefs()
