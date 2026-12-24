#!/usr/bin/env python3
"""第 6、7 道菜（香煎脆皮鮭魚排、黃金冰花鍋貼）美術加工：tools/art_src/ → assets/img/。
用法：python3 tools/make_dish_art.py"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC = os.path.join(ROOT, 'tools', 'art_src')
OUT = os.path.join(ROOT, 'assets', 'img')
def src(n): return Image.open(os.path.join(SRC, n + '.jpg')).convert('RGB')
def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------- 藍幕去背（保留原畫面座標，讓各階段可精準對齊） ----------
def key(im, t0=60, t1=140):
    a = np.asarray(im).astype(np.float32)
    bg = np.median(np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]]), axis=0)
    d = np.sqrt(((a - bg) ** 2).sum(axis=2))
    lab, _ = ndimage.label(d < t1)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    keep = np.isin(lab, list(edge))
    tight = d < t0
    lab2, n2 = ndimage.label(tight)
    sizes = ndimage.sum(tight, lab2, range(n2 + 1))
    keep |= np.isin(lab2, np.nonzero(sizes > 150)[0]) & tight
    keep = ndimage.binary_dilation(keep, iterations=2)
    alpha = np.where(keep, smooth(d, t0, t1), 1.0)
    alpha = np.minimum(alpha, ndimage.uniform_filter(ndimage.grey_erosion(alpha, size=3), 2))
    lab3, n3 = ndimage.label(alpha > 0.5)
    if n3 > 1:
        s = ndimage.sum(np.ones_like(alpha), lab3, range(1, n3 + 1))
        alpha = alpha * ndimage.binary_dilation(lab3 == 1 + int(np.argmax(s)), iterations=3)
    soft = ndimage.binary_dilation(alpha < 0.98, iterations=4)
    mx = np.maximum(a[..., 0], a[..., 1])
    a[..., 2] = np.where(soft & (a[..., 2] > mx), mx, a[..., 2])
    return a, alpha

def bbox(alpha):
    ys, xs = np.nonzero(alpha > 0.1)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1

PAN = Image.open(os.path.join(OUT, 'pan_skillet.png')).convert('RGBA')
PAN_BB = PAN.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox()

def stages(base_name, names):
    _, base_a = key(src(base_name))
    sil = ndimage.gaussian_filter(ndimage.binary_dilation(base_a > 0.5, iterations=2).astype(float), 1.0)
    x0, y0, x1, y1 = bbox(base_a)
    res = {}
    for n in names:
        a, al = key(src(n))
        if n == 'gyoza_lid':
            # 玻璃鍋蓋：鍋外的手繪蒸氣一律去掉（蒸氣由遊戲粒子呈現），藍幕反光一併去色
            al = np.minimum(sil, 1.0)
            mx = np.maximum(a[..., 0], a[..., 1])
            a[..., 2] = np.minimum(a[..., 2], mx)
        else:
            al = np.minimum(al, sil)
        im = Image.fromarray(np.dstack([a, al * 255]).clip(0, 255).astype(np.uint8), 'RGBA').crop((x0, y0, x1, y1))
        c = Image.new('RGBA', PAN.size, (0, 0, 0, 0))
        c.alpha_composite(im.resize((PAN_BB[2] - PAN_BB[0], PAN_BB[3] - PAN_BB[1]), Image.LANCZOS), PAN_BB[:2])
        c.save(os.path.join(OUT, n + '.png'), optimize=True)
        res[n] = c
    return res

# ---------- 盤飾 ----------
FRAME = np.asarray(Image.open(os.path.join(OUT, 'plated_steak.webp')).convert('RGBA')).astype(np.float32)

def framed(im, name):
    """套用與既有 5 道菜相同的圓角金框。"""
    im = np.asarray(im.convert('RGB').resize((768, 576), Image.LANCZOS)).astype(np.float32)
    al = FRAME[..., 3] / 255.0
    dist = ndimage.distance_transform_edt(al > 0.5)
    ring = (1 - smooth(dist, 7.0, 9.0))[..., None]
    rgb = im * (1 - ring) + FRAME[..., :3] * ring
    Image.fromarray(np.dstack([rgb, al * 255]).clip(0, 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, name + '.webp'), quality=90, method=6)

def hsv(a):
    h = np.asarray(Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGB').convert('HSV')).astype(np.float32)
    return h[..., 0] * 360 / 255, h[..., 1] / 255, h[..., 2] / 255

def salmon_plates():
    raw = np.asarray(src('plated_salmon_raw')).astype(np.float32)
    h, s, v = hsv(raw)
    cut = (((h < 17) | (h > 345)) & (s > 0.55) & (v > 0.45)).astype(float)
    cut = ndimage.binary_opening(cut > 0.5, iterations=3)
    lab, n = ndimage.label(cut)
    sz = ndimage.sum(cut, lab, range(1, n + 1))
    cut = np.isin(lab, 1 + np.nonzero(sz > 2500)[0])
    m = ndimage.gaussian_filter(ndimage.binary_dilation(cut, iterations=3).astype(float), 5)[..., None]
    yy, xx = np.nonzero(cut)
    d = ndimage.distance_transform_edt(cut)
    dn = smooth(d, 0, d.max() * 0.85)[..., None]
    lum = raw.mean(axis=2, keepdims=True)
    detail = lum - ndimage.gaussian_filter(lum, (6, 6, 0))
    # 完美熟度：中心嫩珊瑚粉、外圈淺杏粉，保留魚肉紋理
    edge_c = np.array([246, 190, 158], np.float32); core_c = np.array([240, 128, 104], np.float32)
    perfect = edge_c * (1 - dn) + core_c * dn + detail * 1.9
    crust = ((h > 17) & (h < 48) & (s > 0.3) & (v > 0.35) & ~cut)
    crust[:40] = False
    cm = ndimage.gaussian_filter(crust.astype(float), 3)
    cm[:, :] *= (ndimage.binary_dilation(cut, iterations=90)).astype(float)
    cm = cm[..., None]
    out = raw * (1 - m) + perfect * m
    out = out * (1 - cm) + (out * np.array([0.99, 0.86, 0.66]) + detail * 0.7) * cm
    framed(Image.fromarray(out.clip(0, 255).astype(np.uint8)), 'plated_salmon')
    # 過熟乾柴：切面發白粉屑、外皮偏深
    rng = np.random.default_rng(5)
    speck = ndimage.gaussian_filter(rng.normal(0, 1, lum.shape[:2]), 1.6)[..., None] * 34
    dry = np.array([226, 196, 170], np.float32) + detail * 2.2 + speck
    out = raw * (1 - m) + dry * m
    out = out * (1 - cm) + (out * np.array([0.78, 0.66, 0.56]) + detail * 0.8) * cm
    framed(Image.fromarray(out.clip(0, 255).astype(np.uint8)), 'plated_salmon_dry')
    for n in ['soggy', 'raw', 'burnt', 'outraw']:
        framed(src('plated_salmon_' + n), 'plated_salmon_' + n)

def clean_plate():
    """從成品照抹掉食物：以白瓷像素擬合盤面明暗，重建乾淨空盤。"""
    a = np.asarray(src('plated_salmon_burnt').resize((768, 576), Image.LANCZOS)).astype(np.float32)
    h, s, v = hsv(a)
    yy, xx = np.mgrid[0:576, 0:768].astype(np.float32)
    X = (xx - 384) / 384; Y = (yy - 278) / 288
    e = np.sqrt((X / 0.95) ** 2 + (Y / 0.90) ** 2)
    white = (s < 0.22) & (v > 0.66) & (e < 1.0)
    B = np.stack([np.ones_like(X), X, Y, X * X, Y * Y, X * Y], axis=-1)
    fit = np.zeros_like(a)
    for c in range(3):
        co = np.linalg.lstsq(B[white], a[..., c][white], rcond=None)[0]
        fit[..., c] = B @ co
    rng = np.random.default_rng(11)
    grain = ndimage.gaussian_filter(rng.normal(0, 1, (576, 768)), 0.8)[..., None] * 3.0
    dots = ndimage.gaussian_filter((rng.random((576, 768)) > 0.9985).astype(float), 0.8)[..., None]
    fit = fit + grain - dots * 120
    m = (1 - smooth(e, 0.95, 1.0))[..., None]
    return Image.fromarray((a * (1 - m) + fit * m).clip(0, 255).astype(np.uint8), 'RGB').convert('RGBA')

def inner(shape_size=PAN.size, cx=0.405, cy=0.595, rx=0.335, ry=0.29):
    w, h = shape_size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    return (((xx / w - cx) / rx) ** 2 + ((yy / h - cy) / ry) ** 2) < 1.0

def cut(im, mask, feather=1.2):
    a = np.asarray(im).copy()
    al = ndimage.gaussian_filter(mask.astype(float), feather) * (a[..., 3] / 255.0)
    a[..., 3] = (al * 255).astype(np.uint8)
    r = Image.fromarray(a, 'RGBA')
    return r.crop(r.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox())

def food_mask(im, kind):
    a = np.asarray(im.convert('RGB')).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    v = a.max(axis=2)
    if kind == 'gold':
        m = (v > 105) & (r - b > 35)
    else:
        m = (v > 96)
    m &= inner()
    m = ndimage.binary_opening(m, iterations=1)
    lab, n = ndimage.label(m)
    sz = ndimage.sum(m, lab, range(1, n + 1))
    m = np.isin(lab, 1 + np.nonzero(sz > 900)[0])
    return ndimage.binary_closing(m, iterations=2)

def gyoza_plates(st):
    hero_plate = src('plated_gyoza')
    framed(hero_plate, 'plated_gyoza')
    plate = clean_plate()
    # 沾醬碟沿用成品照同一只
    hp = hero_plate.resize((768, 576), Image.LANCZOS).convert('RGBA')
    bowl_m = Image.new('L', hp.size, 0)
    ImageDraw.Draw(bowl_m).ellipse([516, 163, 739, 335], fill=255)
    bowl = hp.copy(); bowl.putalpha(bowl_m.filter(ImageFilter.GaussianBlur(1.5)))
    bowl = fit_w(bowl.crop((512, 160, 744, 340)), 176)
    silhouette = ndimage.binary_fill_holes(ndimage.binary_closing(food_mask(st['gyoza_2'], 'gold'), iterations=9))
    jobs = {
        'plated_gyoza_soft': ('gyoza_1', food_mask(st['gyoza_1'], 'gold')),
        'plated_gyoza_soggy': ('gyoza_wet', food_mask(st['gyoza_wet'], 'pale')),
        'plated_gyoza_raw': ('gyoza_0', food_mask(st['gyoza_0'], 'pale')),
        'plated_gyoza_burnt': ('gyoza_3', silhouette),
        'plated_gyoza_dark': ('gyoza_light', ndimage.binary_erosion(silhouette, iterations=2)),
    }
    for name, (s, m) in jobs.items():
        food = cut(st[s], m)
        k = 430 / food.width
        food = food.resize((430, int(food.height * k)), Image.LANCZOS)
        c = plate.copy()
        pos = (108, 290 - food.height // 2)
        sh = Image.new('RGBA', c.size, (0, 0, 0, 0))
        sh.paste((60, 40, 20, 120), (pos[0] + 6, pos[1] + 12), food.getchannel('A'))
        c.alpha_composite(sh.filter(ImageFilter.GaussianBlur(9)))
        c.alpha_composite(food, pos)
        bsh = Image.new('RGBA', c.size, (0, 0, 0, 0))
        bsh.paste((60, 40, 20, 100), (545, 84), bowl.getchannel('A'))
        c.alpha_composite(bsh.filter(ImageFilter.GaussianBlur(7)))
        c.alpha_composite(bowl, (540, 76))
        framed(c, name)

# ---------- 街機鍵圖示 ----------
def square(im, pad=18, size=384):
    s = max(im.size) + pad * 2
    c = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    c.alpha_composite(im, ((s - im.width) // 2, (s - im.height) // 2))
    return c.resize((size, size), Image.LANCZOS)

def fit_w(im, w): return im.resize((w, max(1, int(im.height * w / im.width))), Image.LANCZOS)

def outline(im, w=7, col=(40, 16, 6, 255)):
    pad = w + 3
    c = Image.new('RGBA', (im.width + pad * 2, im.height + pad * 2), (0, 0, 0, 0))
    c.alpha_composite(im, (pad, pad))
    al = np.asarray(c.getchannel('A')) > 60
    d = ndimage.distance_transform_edt(~al)
    o = Image.new('RGBA', c.size, col)
    o.putalpha(Image.fromarray((np.clip(w - d + 0.5, 0, 1) * 255).astype(np.uint8), 'L'))
    o.alpha_composite(c)
    return o

def salmon_cut(st, name):
    a = np.asarray(st[name].convert('RGB')).astype(np.float32)
    m = (a.max(axis=2) > 95) & (a[..., 0] - a[..., 2] > 30) & inner()
    lab, n = ndimage.label(ndimage.binary_opening(m, iterations=2))
    sz = ndimage.sum(m, lab, range(1, n + 1))
    m = lab == 1 + int(np.argmax(sz))
    return cut(st[name], ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=6)))

def arrow(d, pts, col, w):
    d.line(pts, fill=(40, 16, 6, 255), width=w + 12, joint='curve')
    d.line(pts, fill=col, width=w, joint='curve')
    (x0, y0), (x1, y1) = pts[-2], pts[-1]
    v = np.array([x1 - x0, y1 - y0], float); v /= np.linalg.norm(v); n = np.array([-v[1], v[0]])
    tip = np.array([x1, y1]) + v * w * 1.8
    tri = [tuple(tip), tuple(np.array([x1, y1]) + n * w * 1.35), tuple(np.array([x1, y1]) - n * w * 1.35)]
    d.polygon(tri, fill=col, outline=(40, 16, 6, 255), width=5)

def icons(st):
    def save(c, n): c.save(os.path.join(OUT, n + '.png'), optimize=True)
    # 下鮭魚
    f = outline(fit_w(salmon_cut(st, 'salmon_0'), 320))
    c = Image.new('RGBA', (384, 384), (0, 0, 0, 0))
    d = ImageDraw.Draw(c)
    c.alpha_composite(f, ((384 - f.width) // 2, 384 - f.height - 24))
    arrow(d, [(192, 14), (192, 66)], (255, 214, 40, 255), 30)
    save(c, 'ic_salmon_in')
    # 翻面
    f = outline(fit_w(salmon_cut(st, 'salmon_2'), 300))
    c = Image.new('RGBA', (384, 384), (0, 0, 0, 0))
    d = ImageDraw.Draw(c)
    c.alpha_composite(f, ((384 - f.width) // 2, 130))
    arrow(d, [(70, 150), (95, 80), (150, 45), (225, 45), (285, 80), (304, 118)], (255, 214, 40, 255), 26)
    save(c, 'ic_salmon_flip')
    # 淋奶油香草
    def pan_round(name, size=352):
        m = inner(rx=0.37, ry=0.325)
        r = cut(st[name], m, 1.0)
        return fit_w(r, size)
    save(square(outline(pan_round('salmon_butter'), 9, (255, 200, 40, 255)), 6), 'ic_baste')
    # 排鍋貼
    c = Image.new('RGBA', (384, 384), (0, 0, 0, 0))
    r = pan_round('gyoza_0', 350)
    c.alpha_composite(outline(cut(st['gyoza_0'], food_mask(st['gyoza_0'], 'pale')).resize((344, 290), Image.LANCZOS), 8), (10, 60))
    arrow(ImageDraw.Draw(c), [(192, 8), (192, 52)], (255, 214, 40, 255), 28)
    save(c, 'ic_gyoza_in')
    # 鍋蓋（從悶蒸圖切出玻璃蓋）
    lid = cut(st['gyoza_lid'], inner(rx=0.372, ry=0.33, cy=0.585), 1.0)
    # 倒粉水蓋鍋：滾沸的白色粉水，鍋蓋從上方蓋下
    c = Image.new('RGBA', (384, 384), (0, 0, 0, 0))
    w = outline(pan_round('gyoza_water', 330), 7)
    c.alpha_composite(w, ((384 - w.width) // 2, 384 - w.height - 2))
    l = outline(fit_w(lid, 214), 7).rotate(-20, expand=True, resample=Image.BICUBIC)
    c.alpha_composite(l, (384 - l.width, 0))
    d = ImageDraw.Draw(c)
    arrow(d, [(96, 26), (96, 92)], (80, 190, 255, 255), 30)
    save(c, 'ic_water_lid')
    # 開蓋收冰花：冰花鍋貼＋掀起的鍋蓋
    crust = cut(st['gyoza_2'], ndimage.binary_fill_holes(ndimage.binary_closing(food_mask(st['gyoza_2'], 'gold'), iterations=9)))
    c = Image.new('RGBA', (384, 384), (0, 0, 0, 0))
    l = outline(fit_w(lid, 236), 7).rotate(22, expand=True, resample=Image.BICUBIC)
    cr = outline(fit_w(crust, 320), 7)
    c.alpha_composite(cr, ((384 - cr.width) // 2, 384 - cr.height - 2))
    c.alpha_composite(l, (0, 0))
    arrow(ImageDraw.Draw(c), [(262, 134), (308, 96), (320, 62)], (255, 214, 40, 255), 24)
    save(c, 'ic_uncover')

def main():
    for n in ['salmon', 'gyoza']:
        src('hero_' + n).save(os.path.join(OUT, 'hero_%s.webp' % n), quality=86, method=6)
    st = stages('salmon_0', ['salmon_0', 'salmon_1', 'salmon_2', 'salmon_butter', 'salmon_soft', 'salmon_light', 'salmon_3'])
    st.update(stages('gyoza_0', ['gyoza_0', 'gyoza_1', 'gyoza_water', 'gyoza_lid', 'gyoza_2', 'gyoza_wet', 'gyoza_light', 'gyoza_3']))
    salmon_plates()
    gyoza_plates(st)
    # 鍋蓋單層（蓋上／掀開動畫用），與鍋子同畫布座標
    a = np.asarray(st['gyoza_lid']).copy()
    a[..., 3] = (a[..., 3] / 255.0 * ndimage.gaussian_filter(inner(rx=0.372, ry=0.33, cy=0.585).astype(float), 1.0) * 255).astype(np.uint8)
    Image.fromarray(a, 'RGBA').save(os.path.join(OUT, 'gyoza_lid_top.png'), optimize=True)
    icons(st)

if __name__ == '__main__':
    main()
