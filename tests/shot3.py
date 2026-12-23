import asyncio, sys, json
from playwright.async_api import async_playwright
URL = sys.argv[1]; OUT = sys.argv[2]
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        pg = await b.new_page(viewport={"width": 1280, "height": 800})
        errs = []
        pg.on("console", lambda m: errs.append(m.type + ": " + m.text) if m.type in ("error", "warning") else None)
        pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
        await pg.goto(URL + ("&" if "?" in URL else "?") + "nc=%d" % __import__("time").time())
        await pg.wait_for_function("window.__ch !== undefined", timeout=60000)
        await pg.wait_for_timeout(2500)
        await pg.mouse.click(5, 5)
        for i, name in [(0, "egg"), (2, "scramble"), (3, "greens"), (4, "chicken")]:
            await pg.evaluate(f"__ch.press('dish{i}')")
            await pg.wait_for_timeout(800)
            await pg.evaluate("__ch.press('heat3')")
            await pg.evaluate("__ch.step(12)")
            await pg.wait_for_timeout(700)
            await pg.screenshot(path=f"{OUT}/pc_{name}_empty.png")
            st = await pg.evaluate("__ch.state()")
            print(name, round(st.get("s_pan", 0)), st.get("s_heat"))
        print("ERRS", errs)
        await b.close()
asyncio.run(main())
