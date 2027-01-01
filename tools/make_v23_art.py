#!/usr/bin/env python3
"""v2.3 寫實火候素材：由 Grok Imagine 生成的原稿（tools/art_src/v23/*_src.jpg）製作
- fx23_steam.png       白色蒸氣（黑底去背）
- fx23_smoke_black.png 焦黑濃煙（白底去背）
- fx23_bubbles.png     熱油泡泡群（黑底去背）
- fx23_sear.png        金黃焦脆表皮紋理
- fx23_char.png        焦黑表皮紋理
- mask23_<鍋具群組>.png 各料理「食物範圍」遮罩（由各階段圖與鍋面亮度分割後聯集），
  讓上色／焦脆紋理只疊在食物上，不會蓋到鍋面。
用法：python3 tools/make_v23_art.py
"""
import os, glob
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC = os.path.join(ROOT, 'tools', 'art_src', 'v23')
IMG = os.path.join(ROOT, 'assets', 'img')

def st(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)

def save_rgba(name, rgb, a, size):
    im = Image.fromarray(np.dstack([rgb, a * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
    im = im.crop(im.getbbox())
    im.thumbnail((size, size), Image.LANCZOS)
    im.save(os.path.join(IMG, name))
    print(name, im.size)

s = np.array(Image.open(os.path.join(SRC, 'steam_src.jpg')).convert('RGB')).astype(float)
save_rgba('fx23_steam.png', np.clip(s * 1.15, 0, 255), st(0.04, 0.9, s.max(2) / 255), 256)

b = np.array(Image.open(os.path.join(SRC, 'blacksmoke_src.jpg')).convert('RGB')).astype(float) / 255
a = st(0.06, 0.75, 1 - b.min(2))
col = np.clip((b - (1 - a[..., None])) / np.maximum(a[..., None], 1e-3), 0, 1) * 255
save_rgba('fx23_smoke_black.png', col, a, 220)
# 原稿頂端被裁切，補透明邊並以橢圓衰減讓四周與頂端柔和收邊
_sm = Image.open(os.path.join(IMG, 'fx23_smoke_black.png')).convert('RGBA')
_pad = 48
_cv = Image.new('RGBA', (_sm.width + _pad * 2, _sm.height + _pad * 2), (0, 0, 0, 0))
_cv.paste(_sm, (_pad, _pad))
_arr = np.array(_cv).astype(float)
_h, _w = _arr.shape[:2]
_yy, _xx = np.mgrid[0:_h, 0:_w]
_nx = (_xx - (_w - 1) / 2) / (_w * 0.5)
_ny = (_yy - (_h - 1) / 2) / (_h * 0.5)
_r = np.sqrt(_nx * _nx + _ny * _ny)
_fall = np.clip((1.02 - _r) / 0.34, 0, 1)
_fall = _fall * _fall * (3 - 2 * _fall)
_arr[:, :, 3] *= _fall
Image.fromarray(_arr.clip(0, 255).astype(np.uint8), 'RGBA').save(os.path.join(IMG, 'fx23_smoke_black.png'))
print('fx23_smoke_black.png softened', (_w, _h))

o = np.array(Image.open(os.path.join(SRC, 'bubbles_src.jpg')).convert('RGB')).astype(float)
save_rgba('fx23_bubbles.png', o, st(0.05, 0.6, o.max(2) / 255), 256)

for n in ('sear', 'char'):
    im = Image.open(os.path.join(SRC, n + '_src.jpg')).convert('RGB').resize((256, 256), Image.LANCZOS)
    im.save(os.path.join(IMG, 'fx23_%s.png' % n))
    print('fx23_%s.png' % n, im.size)

# ---------------- 食物遮罩 ----------------
def food_mask(path):
    im = Image.open(path).convert('RGBA')
    arr = np.array(im).astype(int)
    lum = arr[:, :, :3].mean(2)
    op = arr[:, :, 3] > 100
    panzone = ndimage.binary_fill_holes(op)
    dark = (lum < 55) & panzone
    inner = ndimage.binary_erosion(panzone, iterations=max(6, int(14 * im.size[0] / 720)))
    rim = panzone & ~inner
    lab, _ = ndimage.label(dark)
    ids = set(np.unique(lab[rim & (lum < 70)])) - {0}
    pan = np.isin(lab, list(ids))
    food = panzone & ~pan
    food = ndimage.binary_opening(food, iterations=2)
    food = ndimage.binary_fill_holes(food)
    lab2, k2 = ndimage.label(food)
    if k2 > 0:
        sizes = ndimage.sum(food, lab2, range(1, k2 + 1))
        keep = [j + 1 for j, v in enumerate(sizes) if v > 0.003 * food.size]
        food = np.isin(lab2, keep)
    return food

names = sorted(os.path.basename(p)[:-4] for p in glob.glob(os.path.join(IMG, '*.png')))
skip = ('mask23', 'ov23', 'fx23', 'chef', 'btn', 'ic_', 'icon', 'fx_', 'logo', 'notice', 'pan_', 'th_', 'pot_', 'panel', 'boot', 'flame', 'menu', 'bg_', 'mask23')
names = [n for n in names if not n.startswith(skip) and not n.startswith('plated') and n not in ('gyoza_lid', 'gyoza_lid_top')]
groups = {}
for n in names:
    groups.setdefault(n.split('_')[0] + ('_f' if n.endswith('_f') else ''), []).append(n)
for g, ns in sorted(groups.items()):
    u = None
    for n in ns:
        f = food_mask(os.path.join(IMG, n + '.png'))
        if f.mean() > 0.5 or f.mean() < 0.06:   # 分割失敗（整鍋或幾乎全黑）的階段不列入
            continue
        if u is None:
            u = np.zeros_like(f)
        if f.shape != u.shape:
            f = np.array(Image.fromarray(f).resize((u.shape[1], u.shape[0])))
        u |= f
    if u is None:
        raise SystemExit('no mask for ' + g)
    u = ndimage.binary_closing(u, iterations=4)
    u = ndimage.binary_fill_holes(u)
    soft = ndimage.gaussian_filter(u.astype(float), 2.0)
    Image.fromarray((soft * 255).clip(0, 255).astype(np.uint8), 'L').save(os.path.join(IMG, 'mask23_%s.png' % g))
    print('mask23_%s.png' % g, round(float(u.mean()), 3), len(ns))

# 遮罩縮成 360 寬並以灰階 PNG 儲存（遊戲內線性放大即可）
for p in sorted(glob.glob(os.path.join(IMG, 'mask23_*.png'))):
    im = Image.open(p).convert('L')
    h = int(im.size[1] * 360 / im.size[0])
    im.resize((360, h), Image.LANCZOS).save(p, optimize=True)
