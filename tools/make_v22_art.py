#!/usr/bin/env python3
"""v2.2 美術：豆腐、蔥油餅、糖醋排骨、烤布蕾。來源 tools/art_src/{tf,cb,rb,bl}_*.jpg、hero_*.jpg、plated_*.jpg"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter, ImageDraw
from scipy import ndimage
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_dish_art import key, stages, framed, src, OUT

def webp(im, n, size=None, q=86):
    if size: im = im.resize(size, Image.LANCZOS)
    im.convert('RGB').save(os.path.join(OUT, n + '.webp'), quality=q, method=6)

for n in ['tofu', 'scallion', 'ribs', 'brulee']:
    webp(src('hero_' + n), 'hero_' + n, (1152, 864))
st = {}
st.update(stages('tf_0', ['tf_0', 'tf_1', 'tf_2', 'tf_3']))
st.update(stages('cb_0', ['cb_0', 'cb_1', 'cb_2', 'cb_3']))
st.update(stages('rb_0', ['rb_0', 'rb_1', 'rb_2', 'rb_3']))
st.update(stages('bl_0', ['bl_0', 'bl_1', 'bl_2', 'bl_3']))

# 烤布蕾燒焦：由焦糖態把糖殼壓暗
a = np.asarray(st['bl_3']).astype(np.float32)
lum = a[..., :3].mean(axis=2, keepdims=True)
dark = np.clip(lum * 0.28 + 8, 0, 255) * np.array([1.05, 0.92, 0.85])
# 只壓暗烤盅內的糖面：以亮度較高且偏暖的區域
r, g, b = a[..., 0], a[..., 1], a[..., 2]
m = ((r - b) > 40) & (lum[..., 0] > 60)
m = ndimage.binary_opening(m, iterations=2)
m = ndimage.gaussian_filter(m.astype(np.float32), 2.0)[..., None]
a[..., :3] = a[..., :3] * (1 - m) + dark * m
Image.fromarray(np.dstack([a[..., :3], np.asarray(st['bl_3'])[..., 3]]).clip(0, 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'bl_4.png'), optimize=True)

# 擺盤
framed(src('hero_tofu'), 'plated_tofu')
framed(src('plated_tofu_burnt'), 'plated_tofu_burnt')
framed(src('plated_scallion'), 'plated_scallion')
framed(src('plated_scallion_burnt'), 'plated_scallion_burnt')
framed(src('hero_ribs'), 'plated_ribs')
framed(src('plated_brulee'), 'plated_brulee')

def tint(im, mul, add=0, desat=0.0):
    a = np.asarray(im.convert('RGB')).astype(np.float32)
    lum = a.mean(axis=2, keepdims=True)
    a = a * (1 - desat) + lum * desat
    return Image.fromarray((a * np.array(mul) + add).clip(0, 255).astype(np.uint8))

framed(tint(src('hero_ribs'), [0.42, 0.36, 0.32]), 'plated_ribs_burnt')
# 未熟：把成品顏色往生的方向調淡
framed(tint(src('hero_tofu'), [1.12, 1.12, 1.08], 30, 0.55), 'plated_tofu_raw')
framed(tint(src('plated_scallion'), [1.1, 1.08, 1.0], 35, 0.5), 'plated_scallion_raw')
framed(tint(src('hero_ribs'), [1.1, 1.0, 1.0], 30, 0.5), 'plated_ribs_raw')
framed(tint(src('plated_brulee'), [1.05, 1.05, 1.0], 25, 0.45), 'plated_brulee_raw')
framed(tint(src('plated_brulee'), [0.4, 0.34, 0.3]), 'plated_brulee_burnt')
print('ok')
