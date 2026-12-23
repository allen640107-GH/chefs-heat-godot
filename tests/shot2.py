import asyncio, sys, json
from playwright.async_api import async_playwright
URL = sys.argv[1]; OUT = sys.argv[2]; W=int(sys.argv[3]); H=int(sys.argv[4]); TAG=sys.argv[5]
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        pg = await b.new_page(viewport={"width": W, "height": H})
        errs = []
        pg.on("console", lambda m: errs.append(m.type + ": " + m.text) if m.type in ("error", "warning") else None)
        pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
        await pg.goto(URL)
        await pg.wait_for_function("window.__ch !== undefined", timeout=60000)
        await pg.wait_for_timeout(2500)
        await pg.mouse.click(5, 5)
        await pg.screenshot(path=f"{OUT}/{TAG}_title.png")
        await pg.evaluate("__ch.press('dish1')")
        await pg.wait_for_timeout(1500)
        await pg.screenshot(path=f"{OUT}/{TAG}_steak.png")
        st = await pg.evaluate("__ch.state()")
        print(json.dumps(st.get("ui"), ensure_ascii=False))
        print(st["bubble"], st["layout"])
        print("ERRS", errs)
        await b.close()
asyncio.run(main())
