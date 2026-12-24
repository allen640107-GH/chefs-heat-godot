#!/usr/bin/env python3
"""iPhone SE (375x667) 結算卡截圖：python3 tests/qa_se_card.py <URL> <輸出資料夾>"""
import asyncio, sys, os, time
from playwright.async_api import async_playwright
URL, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
ST = ["", 3]
CASES = {
    "greens": (3, [["heat4",7],["oil",1],["garlic",0],["",3],["greens_in",0],ST,["stir",0],["",2],["stir",0],["",1.5],["serve",0]]),
    "egg": (0, [["heat2",8],["oil",4],["egg_in",0],["",12],["serve",0]]),
    "chicken": (4, [["heat1",20],["chicken_in",0],["",10],["turn",0],["",10],["serve",0]]),
}
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        pg = await b.new_page(viewport={"width":375,"height":667}, is_mobile=True, has_touch=True, device_scale_factor=2)
        await pg.goto(URL + "?nc=%d" % time.time(), timeout=300000)
        await pg.wait_for_function("window.__ch !== undefined", timeout=300000)
        await pg.wait_for_timeout(2000)
        for name, (dish, steps) in CASES.items():
            if (await pg.evaluate("__ch.state()"))["screen"] != "title": await pg.evaluate("__ch.press('back')")
            await pg.evaluate("__ch.press('mode_battle')")
            await pg.evaluate(f"__ch.press('dish{dish}')")
            await pg.wait_for_timeout(200)
            for act, sec in steps:
                if act: await pg.evaluate("a => __ch.press(a)", act)
                if sec: await pg.evaluate("s => __ch.step(s)", sec)
            await pg.wait_for_timeout(2500)
            r = (await pg.evaluate("__ch.state()")).get("result", {})
            print(name, r.get("grade"), r.get("look_text"))
            await pg.screenshot(path=f"{OUT}/se_{name}_result.png")
        await b.close()
asyncio.run(main())
