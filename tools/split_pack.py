#!/usr/bin/env python3
"""把完整匯出的 Web pck 拆成「主包」與 extra.pck。
主包：選單、第一道菜（完美荷包蛋）、共用介面、中文配音。
extra.pck：其他 9 道菜與隱藏菜的食材／擺盤圖、通關動畫圖、英文配音。
用法：python3 tools/split_pack.py <完整.pck> docs/index.pck docs/extra.pck
Godot 4.3 的 pck 格式版本 2（未加密）。"""
import struct, sys, re, os

DEFER_IMG = re.compile(r"^(scramble|greens|chicken|steak|salmon|gyoza|sh|tk|sb|pb|tf|cb|rb|bl)_|^plated_(?!egg)|^(scramble|greens|chicken|steak)_light|^steak_(butter|light_butter)|^finale_")

def read(fn):
    d = open(fn, "rb").read()
    assert d[:4] == b"GDPC", "not a pck"
    ver, maj, mi, pa = struct.unpack_from("<4I", d, 4)
    assert ver == 2, "unsupported pck version %d" % ver
    flags = struct.unpack_from("<I", d, 20)[0]
    assert flags == 0, "encrypted/relative packs not supported"
    base = struct.unpack_from("<Q", d, 24)[0]
    off = 96
    n = struct.unpack_from("<I", d, off)[0]; off += 4
    ents = []
    for _ in range(n):
        l = struct.unpack_from("<I", d, off)[0]; off += 4
        p = d[off:off + l]; off += l
        o, s = struct.unpack_from("<QQ", d, off)
        md = d[off + 16:off + 32]; fl = struct.unpack_from("<I", d, off + 32)[0]; off += 36
        ents.append((p, d[base + o: base + o + s], md, fl))
    return (maj, mi, pa), ents

def write(fn, ver, ents):
    hdr_dir = bytearray()
    hdr_dir += struct.pack("<I", len(ents))
    body = bytearray()
    table = []
    for p, data, md, fl in ents:
        pad = (-len(body)) % 4
        body += b"\0" * pad
        table.append((p, len(body), len(data), md, fl))
        body += data
    for p, o, s, md, fl in table:
        hdr_dir += struct.pack("<I", len(p)) + p + struct.pack("<QQ", o, s) + md + struct.pack("<I", fl)
    head = b"GDPC" + struct.pack("<4I", 2, *ver) + struct.pack("<I", 0) + struct.pack("<Q", 0)
    head += b"\0" * (96 - len(head))
    dir_off = len(head) + len(hdr_dir)
    # 檔案位移相對於 file base（0），資料緊接在目錄之後
    fixed = bytearray(hdr_dir)
    pos = 4
    for p, o, s, md, fl in table:
        pos += 4 + len(p)
        struct.pack_into("<Q", fixed, pos, o + dir_off)
        pos += 36
    open(fn, "wb").write(head + fixed + body)

def is_extra(path):
    p = path.rstrip("\0")
    name = p.split("/")[-1]
    if p.startswith("res://assets/voice/en_"):
        return True
    if p.startswith("res://.godot/imported/en_") and "/voice/" not in p:
        return name.startswith("en_")
    m = re.match(r"^(.*?)\.(png|webp)(\.import|-[0-9a-f]+\.ctex)?$", name)
    if m and (p.startswith("res://assets/img/") or p.startswith("res://.godot/imported/")):
        return bool(DEFER_IMG.match(m.group(1)))
    return False

def main():
    src, main_out, extra_out = sys.argv[1:4]
    ver, ents = read(src)
    extra = [e for e in ents if is_extra(e[0].decode())]
    main_ = [e for e in ents if not is_extra(e[0].decode())]
    write(main_out, ver, main_)
    write(extra_out, ver, extra)
    # 驗證：重新讀回，內容一致
    _, a = read(main_out); _, b = read(extra_out)
    assert len(a) + len(b) == len(ents)
    assert {(e[0], e[1]) for e in a} | {(e[0], e[1]) for e in b} == {(e[0], e[1]) for e in ents}
    print("full %d bytes / %d files" % (os.path.getsize(src), len(ents)))
    print("main %d bytes / %d files" % (os.path.getsize(main_out), len(main_)))
    print("extra %d bytes / %d files" % (os.path.getsize(extra_out), len(extra)))

if __name__ == "__main__":
    main()
