#!/usr/bin/env python3
"""v2.4 素材：由 Grok Imagine 生成的原稿（tools/art_src/v24/*_src.jpg）去背、裁切後輸出到 assets/img/。
- chef24_frown / chef24_shake / chef24_clap：大廚皺眉、搖頭、鼓掌
- customer24_a / b / c：客人頭像
- lid24：鍋蓋；flare24：起火；splatter24：油爆；plate24：空盤（擺盤動畫）
- sharecard24.webp：分享結果圖底圖
用法：python3 tools/make_v24_art.py
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC = os.path.join(ROOT, 'tools', 'art_src', 'v24')
IMG = os.path.join(ROOT, 'assets', 'img')

def cut_black(name, out, size, thr=28.0, soft=22.0):
    rgb = np.array(Image.open(os.path.join(SRC, name + '_src.jpg')).convert('RGB')).astype(float)
    lum = rgb.max(2)
    dark = lum < thr + soft
    lab, _ = ndimage.label(dark)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    bg = np.isin(lab, list(border))
    a = np.ones(lum.shape)
    a[bg] = np.clip((lum[bg] - thr) / soft, 0, 1)
    a = ndimage.gaussian_filter(a, 0.6)
    # 去除黑邊：半透明邊緣還原前景色
    aa = np.maximum(a, 1e-3)[..., None]
    fg = np.clip(rgb / aa, 0, 255)
    fg = np.where(a[..., None] < 0.98, fg, rgb)
    im = Image.fromarray(np.dstack([fg, a * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
    im = im.crop(im.getbbox())
    im.thumbnail((size, size), Image.LANCZOS)
    im.save(os.path.join(IMG, out + '.png'), optimize=True)
    print(out, im.size)

for n, o, s in [('chef_frown', 'chef24_frown', 640), ('chef_shake', 'chef24_shake', 640), ('chef_clap', 'chef24_clap', 640),
                ('customer_a', 'customer24_a', 420), ('customer_b', 'customer24_b', 420), ('customer_c', 'customer24_c', 420),
                ('lid', 'lid24', 420), ('plate', 'plate24', 520)]:
    cut_black(n, o, s)
# 火焰與油爆：黑底發光，用亮度當透明度
for n, o in [('flare', 'flare24'), ('splatter', 'splatter24')]:
    rgb = np.array(Image.open(os.path.join(SRC, n + '_src.jpg')).convert('RGB')).astype(float)
    lum = rgb.max(2) / 255
    a = np.clip((lum - 0.05) / 0.45, 0, 1)
    im = Image.fromarray(np.dstack([rgb, a * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
    im = im.crop(im.getbbox())
    im.thumbnail((420, 420), Image.LANCZOS)
    im.save(os.path.join(IMG, o + '.png'), optimize=True)
    print(o, im.size)
card = Image.open(os.path.join(SRC, 'sharecard_src.jpg')).convert('RGB')
card.thumbnail((720, 960), Image.LANCZOS)
card.save(os.path.join(IMG, 'sharecard24.webp'), quality=86)
print('sharecard24', card.size)
