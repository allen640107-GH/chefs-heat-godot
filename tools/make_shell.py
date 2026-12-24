#!/usr/bin/env python3
"""把讀取畫面的插畫與招牌以 data URI 嵌進 web/custom_shell.html（Godot 匯出時自動套用）。
用法：python3 tools/make_shell.py"""
import base64, io, os
from PIL import Image
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
def uri(path, size, fmt, q):
    im = Image.open(os.path.join(ROOT, path))
    im = im.convert('RGBA' if fmt == 'WEBP' else 'RGB')
    im.thumbnail(size, Image.LANCZOS)
    b = io.BytesIO(); im.save(b, fmt, quality=q)
    return 'data:image/%s;base64,%s' % (fmt.lower(), base64.b64encode(b.getvalue()).decode())
s = open(os.path.join(ROOT, 'web', 'shell_template.html'), encoding='utf-8').read()
for k, v in {
    '@@ART_WIDE@@': uri('tools/art_src/key_art_wide.jpg', (1280, 720), 'JPEG', 82),
    '@@ART_TALL@@': uri('tools/art_src/key_art_tall.jpg', (720, 1280), 'JPEG', 80),
    '@@LOGO_H@@': uri('assets/img/logo_h.png', (900, 900), 'WEBP', 90),
    '@@LOGO_V@@': uri('assets/img/logo_v.png', (900, 900), 'WEBP', 90),
}.items():
    s = s.replace(k, v)
open(os.path.join(ROOT, 'web', 'custom_shell.html'), 'w', encoding='utf-8').write(s)
print('web/custom_shell.html', len(s) // 1024, 'KB')
