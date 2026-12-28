from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

TITAN = "/usr/share/fonts/truetype/sand-box/google/Titan One/TitanOne-Regular.ttf"
S = 3  # 超取樣

def vgrad(size, stops):
    W, H = size
    g = np.zeros((H, W, 4), np.uint8)
    for y in range(H):
        t = y / max(1, H - 1)
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]; t1, c1 = stops[i + 1]
            if t0 <= t <= t1:
                k = (t - t0) / max(1e-6, t1 - t0)
                g[y, :, :3] = [c0[j] + (c1[j] - c0[j]) * k for j in range(3)]
                break
    g[..., 3] = 255
    return Image.fromarray(g)

def fit_font(text, maxw, start):
    s = start
    while s > 10:
        f = ImageFont.truetype(TITAN, s)
        bb = f.getbbox(text)
        if bb[2] - bb[0] <= maxw:
            return f
        s -= 2
    return f

def text_layer(size, text, font, box, stops):
    W, H = size
    d0 = ImageDraw.Draw(Image.new('L', size))
    bb = d0.textbbox((0, 0), text, font=font)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    x0, y0, x1, y1 = box
    x = (x0 + x1) / 2 - tw / 2 - bb[0]
    y = (y0 + y1) / 2 - th / 2 - bb[1]
    sw_cream = max(4, font.size // 10)
    sw_dark = sw_cream + max(5, font.size // 12)
    def mask(sw):
        m = Image.new('L', size, 0)
        ImageDraw.Draw(m).text((x, y), text, font=font, fill=255, stroke_width=sw, stroke_fill=255)
        return m
    m, mc, md = mask(0), mask(sw_cream), mask(sw_dark)
    layer = Image.new('RGBA', size, (0, 0, 0, 0))
    sh = Image.new('RGBA', size, (50, 10, 0, 255))
    sh.putalpha(md.filter(ImageFilter.GaussianBlur(font.size // 14)).point(lambda v: int(v * 0.8)))
    layer.alpha_composite(sh, (0, max(4, font.size // 12)))
    dark = Image.new('RGBA', size, (88, 24, 6, 255)); dark.putalpha(md); layer.alpha_composite(dark)
    cream = Image.new('RGBA', size, (255, 246, 220, 255)); cream.putalpha(mc); layer.alpha_composite(cream)
    fill = vgrad(size, stops); fill.putalpha(m); layer.alpha_composite(fill)
    # 上緣高光
    hi = Image.new('L', size, 0)
    return layer

GOLD = [(0, (255, 248, 200)), (0.45, (255, 196, 50)), (1, (236, 84, 8))]
WHITE = [(0, (255, 255, 255)), (0.55, (255, 238, 205)), (1, (236, 196, 140))]

def orange_plate(size, poly_fn):
    W, H = size
    m = Image.new('L', size, 0)
    poly_fn(ImageDraw.Draw(m), m)
    plate = Image.new('RGBA', size, (0, 0, 0, 0))
    # 外光
    glow = Image.new('RGBA', size, (255, 110, 20, 255))
    glow.putalpha(m.filter(ImageFilter.GaussianBlur(10 * S)).point(lambda v: int(v * 0.55)))
    plate.alpha_composite(glow)
    # 深棕外框
    k = 9 * S
    md = m.filter(ImageFilter.MaxFilter(k * 2 + 1))
    dark = Image.new('RGBA', size, (96, 26, 6, 255)); dark.putalpha(md); plate.alpha_composite(dark)
    # 奶油細框
    k2 = 5 * S
    mc = m.filter(ImageFilter.MaxFilter(k2 * 2 + 1))
    cream = Image.new('RGBA', size, (255, 214, 150, 255)); cream.putalpha(mc); plate.alpha_composite(cream)
    fill = vgrad(size, [(0, (255, 140, 20)), (0.5, (255, 96, 8)), (1, (236, 52, 4))]); fill.putalpha(m)
    plate.alpha_composite(fill)
    return plate

def rounded(draw, m):
    pass

# ---------- 直式 ----------
W, H = 900 * S, 473 * S
def port_top(d, m):
    d.rounded_rectangle([30 * S, 22 * S, 870 * S, 262 * S], radius=70 * S, fill=255)
def port_sub(d, m):
    d.polygon([(345 * S, 292 * S), (890 * S, 292 * S), (862 * S, 458 * S), (318 * S, 458 * S)], fill=255)
p = orange_plate((W, H), port_top)
p.alpha_composite(orange_plate((W, H), port_sub))
# 副標改紅色：重畫紅色斜牌
def red_sub(size):
    m = Image.new('L', size, 0); port_sub(ImageDraw.Draw(m), m)
    plate = Image.new('RGBA', size, (0, 0, 0, 0))
    md = m.filter(ImageFilter.MaxFilter(9 * S * 2 + 1))
    gold = Image.new('RGBA', size, (255, 206, 110, 255)); gold.putalpha(md); plate.alpha_composite(gold)
    fill = vgrad(size, [(0, (226, 48, 30)), (1, (150, 16, 10))]); fill.putalpha(m); plate.alpha_composite(fill)
    return plate
p.alpha_composite(red_sub((W, H)))
f = fit_font("MASTER OF HEAT", 720 * S, 170 * S)
p.alpha_composite(text_layer((W, H), "MASTER OF HEAT", f, (70 * S, 40 * S, 830 * S, 245 * S), GOLD))
f2 = fit_font("KITCHEN BATTLE", 420 * S, 100 * S)
p.alpha_composite(text_layer((W, H), "KITCHEN BATTLE", f2, (380 * S, 305 * S, 840 * S, 445 * S), WHITE))
p = p.resize((900, 473), Image.LANCZOS)
p.save('web/loading/logo_en_port.png')

# ---------- 橫式 ----------
W, H = 900 * S, 191 * S
def land_top(d, m):
    d.rounded_rectangle([14 * S, 14 * S, 520 * S, 176 * S], radius=50 * S, fill=255)
def land_sub(d, m):
    d.polygon([(548 * S, 22 * S), (894 * S, 22 * S), (876 * S, 170 * S), (530 * S, 170 * S)], fill=255)
h = orange_plate((W, H), land_top)
def red_sub2(size):
    m = Image.new('L', size, 0); land_sub(ImageDraw.Draw(m), m)
    plate = Image.new('RGBA', size, (0, 0, 0, 0))
    md = m.filter(ImageFilter.MaxFilter(7 * S * 2 + 1))
    gold = Image.new('RGBA', size, (255, 206, 110, 255)); gold.putalpha(md); plate.alpha_composite(gold)
    fill = vgrad(size, [(0, (226, 48, 30)), (1, (150, 16, 10))]); fill.putalpha(m); plate.alpha_composite(fill)
    return plate
h.alpha_composite(red_sub2((W, H)))
f = fit_font("MASTER OF HEAT", 440 * S, 110 * S)
h.alpha_composite(text_layer((W, H), "MASTER OF HEAT", f, (30 * S, 24 * S, 505 * S, 166 * S), GOLD))
f2 = fit_font("KITCHEN BATTLE", 290 * S, 70 * S)
h.alpha_composite(text_layer((W, H), "KITCHEN BATTLE", f2, (560 * S, 34 * S, 866 * S, 158 * S), WHITE))
h = h.resize((900, 191), Image.LANCZOS)
h.save('web/loading/logo_en_land.png')

for s in ['port', 'land']:
    im = Image.open(f'web/loading/logo_en_{s}.png').convert('RGBA')
    bg = Image.new('RGBA', im.size, (10, 5, 3, 255)); bg.alpha_composite(im); bg.convert('RGB').save(f'/tmp/en_{s}.png')
