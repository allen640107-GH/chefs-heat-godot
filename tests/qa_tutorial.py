#!/usr/bin/env python3
"""照著教學提示玩：每 0.5 秒讀提示、按提示叫你按的鍵，五道都必須拿 S。"""
import asyncio, sys, time
from playwright.async_api import async_playwright
URL = sys.argv[1]
def decide(d, st):
    h = st["hint"]; heat = st.get("s_heat", 0); since = st.get("s_since_stir", 0)
    def H(n): return None if heat == n else f"heat{n}"
    def has(*k): return any(x in h for x in k)
    if d == 0:
        if has("步驟 1"): return H(2)
        if has("倒油"): return "oil"
        if has("太高"): return H(1)
        if has("油溫剛好"): return "egg_in"
        if has("步驟 4"): return H(2)
        if has("起鍋"): return "serve"
    if d == 1:
        if has("步驟 1", "步驟 2"): return H(4)
        if has("步驟 3"): return "flip"
        if has("步驟 5"): return H(2) or "butter"
        if has("步驟 6"): return H(2)
        if has("起鍋"): return "serve"
    if d == 2:
        if has("步驟 1"): return H(2)
        if has("倒油"): return "oil"
        if has("步驟 3：按「下蛋液」"): return "scramble_in"
        if has("步驟 5"): return "serve"
        if has("步驟 4") and since > 2.8: return "stir"
    if d == 3:
        if has("步驟 1"): return H(4)
        if has("倒油"): return "oil" if st.get("s_pan", 0) > 120 else None
        if has("按「爆香蒜頭」"): return "garlic"
        if has("快按「下青菜」"): return "greens_in"
        if has("步驟 5") and since > 2.5: return "stir"
        if has("步驟 6"): return "serve"
    if d == 4:
        if has("步驟 1"): return H(2)
        if has("步驟 2") and has("剛好"): return "chicken_in"
        if has("步驟 3"): return H(2) or ("turn" if since_turn(st) > 8 else None)
        if has("步驟 4"): return H(4)
        if has("步驟 5"): return "serve"
    return None
def since_turn(st): return st.get("s_since_turn", 0)
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        pg = await b.new_page(viewport={"width": 1280, "height": 800}); errs = []
        pg.on("console", lambda m: errs.append(m.text) if m.type == "error" else None)
        await pg.goto(URL + "?nc=%d" % time.time()); await pg.wait_for_function("window.__ch !== undefined", timeout=120000)
        await pg.wait_for_timeout(1500)
        allS = True
        for d in range(5):
            await pg.evaluate("__ch.press('back')"); await pg.evaluate("__ch.press('mode_tutorial')"); await pg.evaluate(f"__ch.press('dish{d}')")
            await pg.wait_for_timeout(200)
            trace = []; st = {}
            for i in range(240):
                st = await pg.evaluate("__ch.state()")
                if st["screen"] != "play": break
                if not trace or trace[-1][0] != st["hint"]: trace.append((st["hint"], round(i * 0.5, 1)))
                a = decide(d, st)
                if a: await pg.evaluate(f"__ch.press('{a}')")
                await pg.evaluate("__ch.step(0.5)")
                await pg.wait_for_timeout(60)
            st = await pg.evaluate("__ch.state()"); r = st.get("result", {})
            print("tutorial", d, r.get("grade"), r.get("done_text"), r.get("look_text"), r.get("reasons"))
            if r.get("grade") != "S": allS = False; print(trace)
        print("ALL_S", allS, "ERRS", errs)
        await b.close()
asyncio.run(main())
