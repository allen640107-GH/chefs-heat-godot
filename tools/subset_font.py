#!/usr/bin/env python3
"""從系統 Noto Sans CJK TC Bold 重新子集化字型（收錄程式與台詞用到的所有字）。"""
import glob, os, string
from fontTools.ttLib import TTCollection, TTFont
from fontTools import subset
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
DST = os.path.join(ROOT, 'assets', 'fonts', 'NotoSansTC-Bold.otf')
SRC = '/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'
text = set(string.printable)
for f in glob.glob(os.path.join(ROOT, 'scripts', '*.gd')) + [os.path.join(ROOT, 'tools', 'voice_lines.json'), os.path.join(ROOT, 'assets', 'notices.json')] + glob.glob(os.path.join(ROOT, 'web', '*.html')):
    text |= set(open(f, encoding='utf-8').read())
text |= set(map(chr, TTFont(DST).getBestCmap().keys()))
font = next(f for f in TTCollection(SRC).fonts if f['name'].getDebugName(4) == 'Noto Sans CJK TC Bold')
opt = subset.Options(); opt.layout_features = ['*']; opt.name_IDs = ['*']
s = subset.Subsetter(opt); s.populate(unicodes=[ord(c) for c in text if ord(c) >= 32]); s.subset(font); font.save(DST)
cmap = TTFont(DST).getBestCmap()
print('glyph chars', len(cmap), 'missing', [c for c in text if ord(c) >= 32 and ord(c) not in cmap])
