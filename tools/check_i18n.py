#!/usr/bin/env python3
"""檢查英文模式不會顯示未翻譯的中文：
掃描 scripts/*.gd（i18n.gd 除外）的字串常數，凡含中文、且不在翻譯表 EN、也不符合 EN_PATTERNS 的，列為缺少英文翻譯。
不顯示給玩家的字串（註解已略過；只拿來比對結果文字的關鍵字、斷詞詞庫、未使用的常數）列在 IGNORE。
用法：python3 tools/check_i18n.py
"""
import glob, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
IGNORE = {
    # 只用於判斷結果原因文字，本身不顯示
    "空空", "黏在鍋底", "黏鍋撕", "外焦內生", "焦黑", "生", "軟爛", "沒翻面", "乾柴", "內餡", "蓋子沒開", "冰花",
    "吸油", "血水", "黏", "蛋黃", "破", "乾老", "出水", "焦", "奶油蒜頭都沒下", "再按", "每隔",
    # 只在非網頁版（桌面）匯出存檔時使用
    "已匯出到：",
    # 定義後未使用，不會顯示
    "往上滑：翻面", "畫圈：翻炒", "左右傾斜：淋油", "按住：壓煎",
}
IGNORE_LINES = {"KEEP_WORDS", "NOTICE_WORDS"}

def gd_strings(text):
    out = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "#":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if c == '"':
            j = i + 1
            buf = []
            while j < n and text[j] != '"':
                if text[j] == "\\":
                    buf.append(text[j:j + 2])
                    j += 2
                    continue
                buf.append(text[j])
                j += 1
            out.append((i, "".join(buf)))
            i = j + 1
            continue
        i += 1
    return out

def unesc(s):
    return s.replace("\\n", "\n").replace('\\"', '"').replace("\\\\", "\\")

def main():
    src = open(os.path.join(ROOT, "scripts/i18n.gd"), encoding="utf-8").read()
    keys = set(unesc(s) for _, s in gd_strings(src[src.index("const EN"):src.index("const EN_PATTERNS")]))
    ps = [unesc(s) for _, s in gd_strings(src[src.index("const EN_PATTERNS"):src.index("static func t(")])]
    pats = []
    for p in ps[0::2]:
        try:
            pats.append(re.compile(p))
        except re.error:
            pass
    cjk = re.compile(r"[\u3400-\u9fff]")

    def covered(s):
        if s in keys or not cjk.search(s):
            return True
        cands = [s]
        if "%" in s:
            cands.append(s.replace("%%", "%").replace("%d", "1").replace("%s", "x").replace("%.1f", "1.0"))
        return any(r.search(c) for r in pats for c in cands)

    spans = {}
    for f in glob.glob(os.path.join(ROOT, "scripts", "*.gd")):
        text = open(f, encoding="utf-8").read()
        for k in IGNORE_LINES:
            a = text.find("const " + k)
            if a >= 0:
                b = text.find("]", a)
                spans.setdefault(f, []).append((a, b))
    missing = {}
    for f in sorted(glob.glob(os.path.join(ROOT, "scripts", "*.gd"))):
        if f.endswith("i18n.gd"):
            continue
        text = open(f, encoding="utf-8").read()
        for pos, raw in gd_strings(text):
            s = unesc(raw)
            if not cjk.search(s) or covered(s) or s in IGNORE:
                continue
            if any(a <= pos <= b for a, b in spans.get(f, [])):
                continue
            missing.setdefault(s, []).append("%s:%d" % (os.path.relpath(f, ROOT), text.count("\n", 0, pos) + 1))
    translations = [unesc(x) for _, x in gd_strings(src[src.index("const EN"):src.index("const EN_PATTERNS")])]
    for i in range(0, len(translations) - 1, 2):
        k, v = translations[i], translations[i + 1]
        if cjk.search(k) and k not in ("繁中", "繁體中文") and (not v.strip() or cjk.search(v)):
            missing.setdefault(k, []).append("scripts/i18n.gd:EN")
    for i in range(0, len(ps) - 1, 2):
        if not ps[i + 1].strip() or cjk.search(ps[i + 1]):
            missing.setdefault(ps[i], []).append("scripts/i18n.gd:EN_PATTERNS")
    if missing:
        print("I18N CHECK FAILED: %d 個中文字串沒有英文翻譯" % len(missing))
        for k, v in missing.items():
            print(" -", k, ", ".join(v))
        return 1
    print("I18N CHECK OK: 程式中的中文字串都有英文翻譯（%d 條翻譯）" % len(keys))
    return 0

if __name__ == "__main__":
    sys.exit(main())
