import asyncio, sys, json
from playwright.async_api import async_playwright
URL = sys.argv[1]; OUT = sys.argv[2]
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--autoplay-policy=no-user-gesture-required"])
        pg = await b.new_page(viewport={"width": 1280, "height": 800})
        errs = []
        pg.on("console", lambda m: errs.append(m.type + ": " + m.text) if m.type in ("error", "warning") else None)
        pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
        await pg.goto(URL)
        await pg.wait_for_function("window.__ch !== undefined", timeout=60000)
        await pg.wait_for_timeout(3000)
        await pg.mouse.click(5, 5)
        await pg.screenshot(path=OUT + "/pc_title.png")
        st = await pg.evaluate("__ch.state()")
        print(json.dumps({k: st[k] for k in st if k not in ("ui",)}, ensure_ascii=False))
        print(json.dumps(st.get("ui"), ensure_ascii=False))
        print("ERRS", errs)
        await b.close()
asyncio.run(main())
