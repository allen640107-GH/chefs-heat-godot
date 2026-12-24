#!/usr/bin/env python3
"""底部動作鍵銘牌檢查：python3 tests/qa_buttons.py <URL/index.html> <輸出資料夾>
11 道料理 × 中英 × 3 尺寸：相鄰銘牌間距、文字不超出銘牌、不超出畫面、console 0 error，並截圖。"""
import asyncio, sys, os, time, json
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qa_tutorial import ORDER
URL, OUT = sys.argv[1], sys.argv[2]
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
            await pg.evaluate("o => __ch.qa(o)", {"best": {f"{d}_battle": "S" for d in ORDER[:10]}, "finale_seen": True})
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
                    caps = sorted(st.get("caps", []), key=lambda c: c["x"])
                    bad = []
                    if st["screen"] != "play" or st["lang"] != lang or not caps: bad.append("no play/caps")
                    gaps = [round(caps[k+1]["x"] - (caps[k]["x"] + caps[k]["w"]), 1) for k in range(len(caps)-1)]
                    css = w / st["vw"]
                    if gaps and min(gaps) * css < 5.9: bad.append(f"gap {min(gaps)*css:.1f}css")
                    for c in caps:
                        if c["tw"] > c["w"] - 4: bad.append(f"text overflow {c['lines']}")
                        if c["x"] < 4 or c["x"] + c["w"] > st["vw"] - 4: bad.append(f"edge {c['lines']}")
                        if "".join(c["lines"]) == "": bad.append("empty")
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
