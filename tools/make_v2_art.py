#!/usr/bin/env python3
"""v2.0 美術加工：新 4 道菜、通關分鏡、鍋具外觀、食材單層（換鍋時用）。
用法：python3 tools/make_v2_art.py"""
import os, shutil
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_dish_art import key, bbox, stages, framed, src, PAN, PAN_BB, OUT, smooth
from make_arcade_assets import chroma

W, H = PAN.size

def webp(im, n, size=None, q=86):
    if size: im = im.resize(size, Image.LANCZOS)
    im.save(os.path.join(OUT, n + '.webp'), quality=q, method=6)

def heroes():
    for n in ['shrimp', 'teriyaki', 'sanbei', 'pork']:
        webp(src('hero_' + n), 'hero_' + n, (1152, 864))
    for n in ['finale_1a', 'finale_1b', 'finale_1c', 'finale_medal']:
        webp(src(n), n, (1280, 960), 84)

def dish_stages():
    st = {}
    st.update(stages('sh_0', ['sh_0', 'sh_1', 'sh_2', 'sh_over', 'sh_3']))
    st.update(stages('tk_0', ['tk_0', 'tk_meat', 'tk_2', 'tk_sauce', 'tk_3']))
    st.update(stages('sb_0', ['sb_ginger', 'sb_0', 'sb_1', 'sb_sauce', 'sb_basil', 'sb_3']))
    st.update(stages('pb_0', ['pb_0', 'pb_1', 'pb_2', 'pb_herb', 'pb_3']))
    # 收汁後的三杯醬：由沸騰醬汁加深濃稠色澤
    a = np.asarray(st['sb_sauce']).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    inner = np.exp(-(((xx - 345) / 260.0) ** 2 + ((yy - 440) / 215.0) ** 2) ** 3)
    g = a[..., :3] * np.array([0.93, 0.80, 0.70])
    g = (g - 80) * 1.14 + 80
    a[..., :3] = a[..., :3] * (1 - inner[..., None]) + g * inner[..., None]
    Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'sb_2.png'), optimize=True)

def plates():
    for n in ['shrimp', 'shrimp_over', 'shrimp_raw', 'teriyaki', 'teriyaki_burnt', 'teriyaki_raw', 'sanbei', 'sanbei_burnt', 'pork', 'pork_burnt']:
        framed(src('plated_' + n), 'plated_' + n)
    framed(src('plated_salmon'), 'plated_salmon')
    a = np.asarray(src('plated_shrimp_over')).astype(np.float32)
    # 過老蝦：偏橘黃乾縮
    f = a[80:-80, 120:-120]
    sat = (f.max(axis=2) - f.min(axis=2))
    def warm(x, m): return x * (1 - m) + x * np.array([1.16, 0.90, 0.68]) * m
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    m = np.exp(-(((xx - a.shape[1] * .5) / (a.shape[1] * .30)) ** 2 + ((yy - a.shape[0] * .5) / (a.shape[0] * .30)) ** 2) ** 3)[..., None]
    framed(Image.fromarray(warm(a, m * .9).clip(0, 255).astype(np.uint8)), 'plated_shrimp_over')
    # 焦蝦（大火燒焦）
    b = np.asarray(src('plated_shrimp')).astype(np.float32)
    lum = b.mean(axis=2, keepdims=True)
    mm = m * smooth((b.max(axis=2) - b.min(axis=2)), 40, 110)[..., None]
    burnt = np.clip((lum - 90) * 0.55 + 28, 0, 255) * np.array([1.12, 0.9, 0.75])
    framed(Image.fromarray((b * (1 - mm) + burnt * mm).clip(0, 255).astype(np.uint8)), 'plated_shrimp_burnt')
    # 脆皮五花未熟／皮軟
    c = np.asarray(src('plated_pork')).astype(np.float32)
    soft = c * (1 - m * .8) + ((c.mean(axis=2, keepdims=True) * .45 + c * .55) * np.array([1.06, 0.98, 0.95]) + 14) * m * .8
    framed(Image.fromarray(soft.clip(0, 255).astype(np.uint8)), 'plated_pork_soft')

def icons():
    for n in ['ic_shrimp_in', 'ic_garlic', 'ic_butter_toss', 'ic_thigh_in', 'ic_teriyaki', 'ic_ginger_sesame', 'ic_chicken_pieces', 'ic_three_cup', 'ic_basil', 'ic_pork_in', 'ic_herbs', 'ic_salmon_flip']:
        im = chroma(src(n))
        if isinstance(im, tuple): im = im[0]
        if not isinstance(im, Image.Image): im = Image.fromarray(im)
        im = im.crop(im.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox())
        s = max(im.size)
        c = Image.new('RGBA', (s, s), (0, 0, 0, 0))
        c.alpha_composite(im, ((s - im.width) // 2, (s - im.height) // 2))
        c.resize((384, 384), Image.LANCZOS).save(os.path.join(OUT, n + '.png'), optimize=True)

# ---------- 鍋具 ----------
def cut(n):
    a, al = key(src(n))
    return Image.fromarray(np.dstack([a, al * 255]).clip(0, 255).astype(np.uint8), 'RGBA')

def pans():
    # 平底鍋型：外框與鑄鐵鍋一致，直接用鑄鐵鍋座標
    for n in ['pan_stainless', 'pan_copper', 'pan_gold']:
        stages(n, [n])
    # 台式炒鍋：以鍋身（不含把手）對齊鑄鐵鍋鍋身
    for n, out in [('pan_iron1', 'pan_iron1'), ('pan_iron2', 'pan_iron2'), ('pan_iron3', 'pan_iron3')]:
        im = cut(n)
        x0, y0, x1, y1 = im.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox()
        im = im.crop((x0, y0, x1, y1))
        w, h = im.size
        sc = min(W / w, H / h)
        im = im.resize((int(w * sc), int(h * sc)), Image.LANCZOS)
        c = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        c.alpha_composite(im, ((W - im.width) // 2, H - im.height - 2))
        c.save(os.path.join(OUT, out + '.png'), optimize=True)
    for n in ['pan_stainless', 'pan_copper', 'pan_gold', 'pan_iron1', 'pan_iron2', 'pan_iron3']:
        im = Image.open(os.path.join(OUT, n + '.png'))
        im.resize((240, 245), Image.LANCZOS).save(os.path.join(OUT, 'th_' + n[4:] + '.png'), optimize=True)
    PAN.resize((240, 245), Image.LANCZOS).save(os.path.join(OUT, 'th_cast.png'), optimize=True)

# ---------- 食材單層（換鍋外觀時：先畫鍋具，再疊食材） ----------
FOOD_SETS = {
    'egg': ['egg_0', 'egg_1', 'egg_2', 'egg_light', 'egg_3'],
    'scramble': ['scramble_0', 'scramble_1', 'scramble_2', 'scramble_light', 'scramble_3'],
    'greens': ['greens_0', 'greens_1', 'greens_2', 'greens_light', 'greens_3'],
    'salmon': ['salmon_0', 'salmon_1', 'salmon_2', 'salmon_butter', 'salmon_soft', 'salmon_light', 'salmon_3'],
    'gyoza': ['gyoza_0', 'gyoza_1', 'gyoza_water', 'gyoza_2', 'gyoza_wet', 'gyoza_light', 'gyoza_3'],
    'shrimp': ['sh_0', 'sh_1', 'sh_2', 'sh_over', 'sh_3'],
    'teriyaki': ['tk_0', 'tk_meat', 'tk_2', 'tk_sauce', 'tk_3'],
    'sanbei': ['sb_ginger', 'sb_0', 'sb_1', 'sb_sauce', 'sb_2', 'sb_basil', 'sb_3'],
    'pork': ['pb_0', 'pb_1', 'pb_2', 'pb_herb', 'pb_3'],
}

def foodlayers():
    empty = np.asarray(PAN).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    inner = (((xx - 338) / 278.0) ** 2 + ((yy - 436) / 236.0) ** 2) < 1.0
    for dish, names in FOOD_SETS.items():
        ims, masks = {}, {}
        for n in names:
            p = os.path.join(OUT, n + '.png')
            if not os.path.exists(p): continue
            a = np.asarray(Image.open(p).convert('RGBA')).astype(np.float32)
            d = np.sqrt(((ndimage.gaussian_filter(a[..., :3], (2, 2, 0)) - ndimage.gaussian_filter(empty[..., :3], (2, 2, 0))) ** 2).sum(axis=2))
            sat = a[..., :3].max(axis=2) - a[..., :3].min(axis=2)
            lum = a[..., :3].mean(axis=2)
            m = ((d > 42) | ((sat > 55) & (lum > 45)) | (lum > 120)) & inner
            m = ndimage.binary_opening(m, iterations=3)
            lab, k = ndimage.label(m)
            if k:
                s = ndimage.sum(m, lab, range(1, k + 1))
                m = np.isin(lab, 1 + np.nonzero(s > 500)[0])
            m = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=6))
            ims[n], masks[n] = a, m
        if not masks: continue
        union = np.zeros((H, W), bool)
        for n, m in masks.items():
            if not n.endswith('_3') and n != 'sh_3': union |= m
        for n, a in ims.items():
            m = masks[n]
            if n.endswith('_3'): m = m | (union & inner)
            al = ndimage.gaussian_filter(ndimage.binary_dilation(m, iterations=5).astype(float), 3.0)
            out = a.copy()
            out[..., 3] = a[..., 3] * al
            Image.fromarray(out.clip(0, 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, n + '_f.png'), optimize=True)

def wok_despill():
    for n in ['pan_iron1', 'pan_iron2', 'pan_iron3']:
        p = os.path.join(OUT, n + '.png')
        a = np.asarray(Image.open(p).convert('RGBA')).astype(np.float32)
        r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
        yy = np.mgrid[0:H, 0:W][0]
        low = yy > H * 0.70
        edge = ndimage.binary_dilation(al < 250, iterations=14)
        mx = np.maximum(r, g)
        spill = (low | edge) & (b > mx * 1.35 + 14)
        pure = spill & (b > 110) & (mx < 60)
        a[..., 3] = np.where(pure, al * 0.0, al)
        a[..., 2] = np.where(spill, mx + 6, b)
        a[..., 3] = np.minimum(a[..., 3], ndimage.uniform_filter(a[..., 3], 3))
        im = Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')
        im.save(p, optimize=True)
        im.resize((240, 245), Image.LANCZOS).save(os.path.join(OUT, 'th_' + n[4:] + '.png'), optimize=True)

def preview():
    pan = Image.open(os.path.join(OUT, 'pan_copper.png'))
    wok = Image.open(os.path.join(OUT, 'pan_iron1.png'))
    picks = ['steak_2', 'steak_0', 'scramble_2', 'greens_1', 'salmon_2', 'gyoza_2', 'sh_2', 'tk_sauce', 'sb_basil', 'pb_herb', 'greens_3', 'sb_3']
    sheet = Image.new('RGB', (W * 6 // 2, H * 4 // 2), (60, 50, 40))
    for i, n in enumerate(picks):
        for row, base in enumerate([pan, wok]):
            c = base.copy()
            c.alpha_composite(Image.open(os.path.join(OUT, n + '_f.png')))
            c = c.resize((W // 2, H // 2))
            sheet.paste(c, ((i % 6) * W // 2, ((i // 6) * 2 + row) * H // 2), c)
    sheet.save('/tmp/food.jpg', quality=85)

# ---------- 牛排：舊圖是小鍋（邊緣粗糙），改成「食材＋同一把鑄鐵鍋」的正式構圖 ----------
STEAK = ['steak_0', 'steak_1', 'steak_2', 'steak_3', 'steak_butter', 'steak_light', 'steak_light_butter']
def steak_compose():
    keep = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_src')
    ref = None
    for n in STEAK:
        o = os.path.join(keep, 'orig_' + n + '.png')
        if not os.path.exists(o):
            shutil.copy(os.path.join(OUT, n + '.png'), o)
        a = np.asarray(Image.open(o).convert('RGBA')).astype(np.float32)
        h, w = a.shape[:2]
        yy, xx = np.mgrid[0:h, 0:w]
        inner = (((xx - w * 0.50) / (w * 0.405)) ** 2 + ((yy - h * 0.51) / (h * 0.40)) ** 2) < 1.0
        rgb = a[..., :3]
        sat = rgb.max(axis=2) - rgb.min(axis=2); lum = rgb.mean(axis=2)
        if ref is None:
            m = ((sat > 42) & (lum > 30) | (lum > 105)) & inner
            m = ndimage.binary_opening(m, iterations=3)
            lab, k = ndimage.label(m)
            s = ndimage.sum(m, lab, range(1, k + 1))
            m = lab == 1 + int(np.argmax(s))
            m = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=10))
            ref = (m, w, h)
        rm = np.asarray(Image.fromarray((ref[0] * 255).astype(np.uint8)).resize((w, h))) > 127
        al = ndimage.gaussian_filter(ndimage.binary_dilation(rm, iterations=3).astype(float), 1.6)
        food = a.copy(); food[..., 3] = 255 * al
        im = Image.fromarray(food.clip(0, 255).astype(np.uint8), 'RGBA')
        sc = 1.22 * 495.0 / w
        im = im.resize((int(w * sc), int(h * sc)), Image.LANCZOS)
        c = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        c.alpha_composite(im, (345 - im.width // 2, 430 - im.height // 2))
        c.save(os.path.join(OUT, n + '_f.png'), optimize=True)
        b = PAN.copy(); b.alpha_composite(c)
        b.save(os.path.join(OUT, n + '.png'), optimize=True)

if __name__ == '__main__':
    heroes(); dish_stages(); plates(); icons(); pans(); wok_despill(); foodlayers(); steak_compose(); preview()
    print('ok')
