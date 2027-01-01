#!/usr/bin/env python3
"""發佈前檢查：
1. assets/notices.json 的 version 必須和 tools/released_notice.json 記錄的上次發佈版本不同（每次更新都要有新公告版本）。
2. 每則公告都要有 id、date、category（update / notice），且中英文標題與內容完整。
3. 公告 id 不可重複；最新 version 必須對應一則 update 公告。
4. 拆分載入檔 docs/extra.pck 必須存在（若已匯出）。
通過才可以匯出／推送。發佈完成後更新 tools/released_notice.json。
"""
import json, os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
errs = []
def load(p):
    with open(os.path.join(ROOT, p), encoding="utf-8") as f:
        return json.load(f)
try:
    n = load("assets/notices.json")
except Exception as e:
    print("FAIL notices.json:", e); sys.exit(1)
prev = load("tools/released_notice.json").get("released_version", "")
ver = str(n.get("version", "")).strip()
if not ver:
    errs.append("notices.json 缺少 version")
elif ver == prev:
    errs.append("公告版本 %s 與上次發佈相同：每次更新（含只修 bug）都要新增公告版本" % ver)
ids = set()
has_ver_update = False
for i, it in enumerate(n.get("notices", [])):
    nid = str(it.get("id", "")).strip()
    if not nid:
        errs.append("第 %d 則公告缺少 id" % (i + 1))
    if nid in ids:
        errs.append("公告 id 重複：" + nid)
    ids.add(nid)
    if not str(it.get("date", "")).strip():
        errs.append("%s 缺少 date" % nid)
    if it.get("category") not in ("update", "notice"):
        errs.append("%s 的 category 必須是 update 或 notice" % nid)
    if nid == ver and it.get("category") == "update":
        has_ver_update = True
    for lg in ("zh", "en"):
        c = it.get(lg)
        if not isinstance(c, dict) or not str(c.get("title", "")).strip():
            errs.append("%s 缺少 %s 標題" % (nid, lg)); continue
        lines = c.get("lines")
        if not isinstance(lines, list) or not lines or any(not str(x).strip() for x in lines):
            errs.append("%s 的 %s 內容不完整" % (nid, lg))
if not has_ver_update:
    errs.append("version %s 沒有對應的 update 公告（id 應等於 version）" % ver)
if os.path.exists(os.path.join(ROOT, "docs/index.pck")) and not os.path.exists(os.path.join(ROOT, "docs/extra.pck")):
    errs.append("docs/extra.pck 不存在：請在匯出後執行 tools/split_pack.py")
# 5. 缺字檢查：遊戲字型必須包含程式、公告、台詞與網頁讀取畫面用到的所有字
try:
    import glob
    from fontTools.ttLib import TTFont
    cmap = TTFont(os.path.join(ROOT, "assets/fonts/NotoSansTC-Bold.otf")).getBestCmap()
    srcs = glob.glob(os.path.join(ROOT, "scripts", "*.gd")) + [os.path.join(ROOT, x) for x in ("tools/voice_lines.json", "assets/notices.json", "docs/index.html")] + glob.glob(os.path.join(ROOT, "web", "*.html"))
    miss = {}
    for f in srcs:
        if not os.path.exists(f):
            continue
        for c in open(f, encoding="utf-8").read():
            if ord(c) > 0x2E80 and ord(c) not in cmap:
                miss.setdefault(c, set()).add(os.path.relpath(f, ROOT))
    if miss:
        errs.append("字型缺少 %d 個字：%s（%s）" % (len(miss), "".join(sorted(miss)), "; ".join(sorted({x for v in miss.values() for x in v}))))
except ImportError:
    errs.append("缺字檢查需要 fontTools")
# 6. English translation check: Chinese strings shown by the game must have an English translation
import subprocess
r = subprocess.run([sys.executable, os.path.join(ROOT, "tools/check_i18n.py")], capture_output=True, text=True)
if r.returncode != 0:
    errs.append("英文翻譯檢查失敗：" + (r.stdout + r.stderr).strip().replace(chr(10), "；"))
if errs:
    print("RELEASE CHECK FAILED")
    for e in errs:
        print(" -", e)
    sys.exit(1)
print("RELEASE CHECK OK: notice version %s (previous release: %s), %d notices" % (ver, prev or "none", len(ids)))
