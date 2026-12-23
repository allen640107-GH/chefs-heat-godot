
import asyncio, sys, json
from playwright.async_api import async_playwright
URL = sys.argv[1]
PLAN = json.loads(sys.argv[2])  # [[dish, mode, [[action, sec], ...]], ...]
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        pg = await b.new_page(viewport={"width": 1280, "height": 800})
        errs = []
        pg.on("console", lambda m: errs.append(m.type + ": " + m.text) if m.type in ("error",) else None)
        pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
        await pg.goto(URL)
        await pg.wait_for_function("window.__ch !== undefined", timeout=90000)
        await pg.wait_for_timeout(2500)
        await pg.mouse.click(5, 5)
        for dish, mode, steps, shot in PLAN:
            st = await pg.evaluate("__ch.state()")
            if st["mode"] != mode:
                await pg.evaluate("__ch.press('mode')")
            if st["screen"] != "title":
                await pg.evaluate("__ch.press('back')")
            await pg.evaluate(f"__ch.press('dish{dish}')")
            await pg.wait_for_timeout(300)
            log = []
            for act, sec in steps:
                if act:
                    await pg.evaluate(f"__ch.press('{act}')")
                    await pg.evaluate("__ch.step(0.01)")
                if sec:
                    await pg.evaluate(f"__ch.step({sec})")
                s = await pg.evaluate("__ch.state()")
                keys = {k[2:]: (round(v, 2) if isinstance(v, float) else v) for k, v in s.items() if k.startswith("s_")}
                log.append((act, sec, keys, s.get("bubble"), s.get("chef")))
            for l in log:
                print("  ", l)
            await pg.wait_for_timeout(800)
            s = await pg.evaluate("__ch.state()")
            print("RESULT", dish, mode, s["screen"], json.dumps(s.get("result", {}), ensure_ascii=False))
            if shot:
                await pg.screenshot(path=shot)
            await pg.evaluate("__ch.press('back')")
            await pg.wait_for_timeout(300)
        print("ERRS", errs)
        await b.close()
asyncio.run(main())
