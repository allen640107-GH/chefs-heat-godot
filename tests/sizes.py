#!/usr/bin/env python3
"""六種尺寸截圖＋版面檢查＋觸控點擊：python3 tests/sizes.py <URL> <輸出資料夾> [尺寸,...]"""
import asyncio, sys, json, os, time
from playwright.async_api import async_playwright
URL = sys.argv[1]; OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
SIZES = {"pc": (1280, 800), "foldopen": (884, 717), "foldcover": (344, 882), "iphone": (390, 844), "iphone_land": (844, 390), "se": (375, 667)}
ONLY = sys.argv[3].split(",") if len(sys.argv) > 3 else list(SIZES)
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--autoplay-policy=no-user-gesture-required"])
        allerr = {}
        for name in ONLY:
            w, h = SIZES[name]; touch = name not in ("pc",)
            ctx = await b.new_context(viewport={"width": w, "height": h}, device_scale_factor=2, has_touch=touch, is_mobile=touch)
            pg = await ctx.new_page(); errs = []
            pg.on("console", lambda m: errs.append(m.text) if m.type == "error" else None)
            pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
            await pg.goto(URL + "?nc=%d" % time.time())
            await pg.wait_for_function("window.__ch !== undefined", timeout=120000)
            await pg.wait_for_timeout(2500)
            ev = pg.evaluate
            async def tap(bid):
                st = await ev("__ch.state()"); bl = await ev("__ch.buttons()")
                r = next(x for x in bl if x["id"] == bid)
                k = w / st["vw"]; x = (r["x"] + r["w"] / 2) * k; y = (r["y"] + r["h"] / 2) * k
                if touch: await pg.touchscreen.tap(x, y)
                else: await pg.mouse.click(x, y)
                await pg.wait_for_timeout(350)
            async def dish(bid):
                # 橫向版：第一下選取（左側主視覺換圖），第二下開火
                await tap(bid)
                if (await ev("__ch.state()"))["screen"] == "title": await tap(bid)
            async def shot(n, wait=900):
                await pg.wait_for_timeout(wait); await pg.screenshot(path=f"{OUT}/{name}_{n}.png")
            async def chk(n):
                st = await ev("__ch.state()"); bl = await ev("__ch.buttons()")
                out = [x["id"] for x in bl if x["x"] < -1 or x["y"] < -1 or x["x"] + x["w"] > st["vw"] + 1 or x["y"] + x["h"] > st["vh"] + 1]
                ov = []
                for i, a in enumerate(bl):
                    for c in bl[i+1:]:
                        if a["x"] < c["x"]+c["w"]-1 and c["x"] < a["x"]+a["w"]-1 and a["y"] < c["y"]+c["h"]-1 and c["y"] < a["y"]+a["h"]-1: ov.append((a["id"], c["id"]))
                if out or ov: print("LAYOUT", name, n, "out", out, "overlap", ov)
                return st
            st = await chk("title"); print(name, "vw", st["vw"], "vh", round(st["vh"]), st["layout"], "scale", round(w / st["vw"], 2))
            await shot("title", 300)
            # 單次點擊只能切換一次（觸控不可重複觸發）
            for bid, key in (("persona", "persona"), ("music", "music_off"), ("mute", "muted"), ("vol", "volume")):
                v0 = (await ev("__ch.state()"))[key]; await tap(bid); v1 = (await ev("__ch.state()"))[key]
                seq = {"persona": ["toxic","gentle","mute"], "volume": [0.8, 0.45, 0]}.get(key)
                exp = seq[(seq.index(v0)+1) % 3] if seq else (not v0)
                assert v1 == exp, (name, bid, v0, v1)
                await tap(bid)
                if seq: await tap(bid)
                assert (await ev("__ch.state()"))[key] == v0, (name, bid, "restore")
            print(name, "single-tap toggles OK")
            await tap("mode_battle"); await dish("dish1")
            assert (await ev("__ch.state()"))["screen"] == "play", "tap failed"
            await tap("heat4"); await ev("__ch.step(11)"); await tap("flip"); assert (await ev("__ch.state()"))["s_flips"] == 1, "double flip"
            await chk("steak"); await shot("steak_before_butter")
            await tap("heat2"); await tap("butter"); await ev("__ch.step(1.5)"); await shot("steak_after_butter", 300)
            await tap("serve"); await chk("res"); await shot("steak_result", 1600)
            await tap("back"); await tap("mode_tutorial"); await dish("dish0")
            await tap("heat2"); await ev("__ch.step(8)"); await tap("oil"); await ev("__ch.step(4)"); await tap("egg_in"); await ev("__ch.step(9)")
            await chk("egg"); await shot("egg_tutorial")
            await tap("serve"); await shot("egg_result", 1600)
            await tap("back"); await dish("dish3")
            await tap("heat4"); await ev("__ch.step(7)"); await chk("greens0"); await shot("greens_empty", 500)
            await tap("oil"); await tap("garlic"); await ev("__ch.step(3)"); await tap("greens_in"); await ev("__ch.step(3)"); await tap("stir"); await ev("__ch.step(16)")
            await chk("greens"); await shot("greens_smoke", 1800)
            await tap("back"); await dish("dish4")
            await tap("heat2"); await ev("__ch.step(18)"); await tap("chicken_in"); await ev("__ch.step(9)"); await tap("turn")
            await chk("chicken"); await shot("chicken_fry", 1500)
            await ev("__ch.step(30)"); await tap("serve"); await chk("res2"); await shot("chicken_overcooked_result", 1600)
            # 照教學節奏做一次牛排，拍 S 級結算
            await tap("back"); await ev("__ch.press('mode_tutorial')"); await ev("__ch.press('dish1')")
            await ev("__ch.press('heat4')"); await ev("__ch.step(12)"); await ev("__ch.press('flip')"); await ev("__ch.step(2.5)")
            await ev("__ch.press('heat2')"); await ev("__ch.press('butter')"); await ev("__ch.step(4.3)"); await ev("__ch.press('serve')")
            st = await chk("res3"); print(name, "steak success grade", st["result"]["grade"]); await shot("steak_s_result", 1600)
            allerr[name] = errs
            await ctx.close()
        print("ERRS", json.dumps(allerr, ensure_ascii=False))
        await b.close()
asyncio.run(main())
