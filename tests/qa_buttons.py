#!/usr/bin/env python3
"""底部動作鍵銘牌檢查：python3 tests/qa_buttons.py <URL/index.html> <輸出資料夾>
15 道料理 × 中英 × 3 尺寸：相鄰銘牌間距、文字不超出銘牌、不超出畫面、console 0 error，並截圖。"""
import asyncio, sys, os, time, json
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qa_tutorial import ORDER
URL, OUT = sys.argv[1], sys.argv[2]
# 最小字級門檻（CSS px）：手機至少 16
MIN_CSS = {"cover": 16.0, "se": 16.0, "desk": 0.0}
SIZES = [("desk", 1280, 800, 1, False), ("cover", 344, 882, 2, True), ("se", 375, 667, 2, True)]
async def main():
    os.makedirs(OUT, exist_ok=True)
    fails, rows, errs = [], [], []
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        for name, w, h, dsf, touch in SIZES:
            cx = await b.new_context(viewport={"width": w, "height": h}, device_scale_factor=dsf, has_touch=touch, is_mobile=touch)
            pg = await cx.new_page()
            pg.on("console", lambda m: errs.append(m.text) if m.type == "error" else None)
            pg.on("pageerror", lambda e: errs.append(str(e)))
            await pg.goto(URL + "?nc=%d" % time.time(), timeout=180000)
            await pg.wait_for_function("window.__ch !== undefined", timeout=180000)
            await pg.wait_for_timeout(1500)
            # 先解鎖隱藏菜：主線 10 道都給 S
            await pg.evaluate("o => __ch.qa(o)", {"best": {f"{d}_battle": "S" for d in [d for d in ORDER if d != 'pork_belly']}, "finale_seen": True})
            for lang in ("en", "zh"):
                if (await pg.evaluate("__ch.state()"))["screen"] != "title": await pg.evaluate("__ch.press('back')")
                if (await pg.evaluate("__ch.state()"))["lang"] != lang: await pg.evaluate("__ch.press('lang')")
                await pg.wait_for_timeout(300)
                for i, d in enumerate(ORDER):
                    if (await pg.evaluate("__ch.state()"))["screen"] != "title": await pg.evaluate("__ch.press('back')")
                    await pg.evaluate("__ch.press('mode_tutorial')"); await pg.evaluate(f"__ch.press('dish{i}')")
                    await pg.wait_for_timeout(1100)
                    st = await pg.evaluate("__ch.state()")
                    tag = f"{name}_{lang}_{i:02d}_{d}"
                    await pg.screenshot(path=f"{OUT}/{tag}.png")
                    caps = sorted(st.get("caps", []), key=lambda c: (round(c.get("by", c["y"]) / 40.0), c["x"]))
                    bad = []
                    bad_v = []
                    if st["screen"] != "play" or st["lang"] != lang or not caps: bad.append("no play/caps")
                    # 只比較同一列相鄰銘牌（以圓鍵頂端 by 分列，避免同列單行與雙行銘牌排序錯位）
                    gaps = [round(caps[k+1]["x"] - (caps[k]["x"] + caps[k]["w"]), 1) for k in range(len(caps)-1) if abs(caps[k+1].get("by", caps[k+1]["y"]) - caps[k].get("by", caps[k]["y"])) < 30.0]
                    # 上下兩列：上一列銘牌底部不可壓到下一列
                    for a in caps:
                        for b2 in caps:
                            if b2["y"] > a["y"] + 20.0 and a["x"] < b2["x"] + b2["w"] and b2["x"] < a["x"] + a["w"]:
                                # 以圓鍵位置判斷：下一列的圓鍵頂端
                                if "by" in b2 and a["y"] + a["h"] > b2["by"] + 1: bad_v.append(a["lines"])
                    css = w / st["vw"]
                    if gaps and min(gaps) * css < 5.9: bad.append(f"gap {min(gaps)*css:.1f}css")
                    for c in caps:
                        if c["tw"] > c["w"] - 4: bad.append(f"text overflow {c['lines']}")
                        if c["fs"] * css < MIN_CSS.get(name, 0): bad.append(f"font {c['fs']*css:.1f}css < {MIN_CSS[name]}")
                        if c["x"] < 4 or c["x"] + c["w"] > st["vw"] - 4: bad.append(f"edge {c['lines']}")
                        if "".join(c["lines"]) == "": bad.append("empty")
                    tq = st.get("title_qa", {})
                    if name in ("cover", "se"):
                        ui = st.get("ui", {})
                        tc = ui.get("title_cap")
                        if not tq or not tc:
                            bad.append("missing title bounds")
                        else:
                            tx, ty, tw_, th = tc
                            if tq["width"] > tw_ - 14 or tq["height"] > th + 0.5:
                                bad.append(f"title overflow {tq} {tc}")
                            if tx < 4 or ty < 0 or tx + tw_ > st["vw"] - 4 or ty + th > st["vh"]:
                                bad.append(f"title edge {tc}")
                            for key in ("btn_back", "btn_pause", "hint"):
                                other = ui.get(key)
                                if other and min(tx + tw_, other[0] + other[2]) - max(tx, other[0]) > 0.5 and min(ty + th, other[1] + other[3]) - max(ty, other[1]) > 0.5:
                                    bad.append(f"title overlaps {key}")
                            if tq["fs"] * css < MIN_CSS.get(name, 0):
                                bad.append(f"title font {tq['fs'] * css:.1f}css")
                    if name in ("cover", "se"):
                        bq = st.get("bubble_qa") or {}
                        bu = st.get("ui", {}).get("bubble")
                        if bq and bu:
                            if not bq.get("fits") or len(bq["lines"]) * bq["fs"] * 1.22 > bu[3] - 10:
                                bad.append(f"speech bubble overflow {bq}")
                            for key in ("gauge", "hint", "chef"):
                                other = st["ui"].get(key)
                                if other and min(bu[0] + bu[2], other[0] + other[2]) - max(bu[0], other[0]) > 0.5 and min(bu[1] + bu[3], other[1] + other[3]) - max(bu[1], other[1]) > 0.5:
                                    bad.append(f"speech bubble overlaps {key}")
                    if bad_v: bad.append(f"row overlap {bad_v}")
                    rows.append(dict(tag=tag, min_gap_css=round(min(gaps) * css, 1) if gaps else None, min_font_css=round(min(c["fs"] for c in caps) * css, 1) if caps else None, labels=[" / ".join(c["lines"]) for c in caps], bad=bad))
                    if bad: fails.append((tag, bad))
            await cx.close()
        await b.close()
    json.dump(rows, open(f"{OUT}/buttons.json", "w"), ensure_ascii=False, indent=1)
    for r in rows:
        if r["tag"].startswith("cover_en") or r["bad"]: print(r["tag"], r["min_gap_css"], r["min_font_css"], r["labels"], r["bad"])
    for name, *_ in SIZES:
        rs = [r for r in rows if r["tag"].startswith(name)]
        print(name, len(rs), "screens, min gap", min(r["min_gap_css"] for r in rs), "css px, min font", min(r["min_font_css"] for r in rs))
    print("console errors", len(errs), errs[:5]); print("BUTTON QA", "PASS" if not fails and not errs else f"FAIL {len(fails)}")
    sys.exit(1 if fails or errs else 0)
asyncio.run(main())
