
import asyncio, sys, json
from playwright.async_api import async_playwright
URL = sys.argv[1]; OUT = sys.argv[2]; TAG = sys.argv[3] if len(sys.argv) > 3 else ""
SIZES = {"pc": (1280, 800), "foldopen": (884, 717), "foldcover": (344, 882), "iphone": (390, 844), "iphone_land": (844, 390), "se": (375, 667)}
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        allerr = {}
        for name, (w, h) in SIZES.items():
            pg = await b.new_page(viewport={"width": w, "height": h}, device_scale_factor=2)
            errs = []
            pg.on("console", lambda m: errs.append(m.type + ": " + m.text) if m.type in ("error",) else None)
            pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
            await pg.goto(URL + ("&" if "?" in URL else "?") + "nc=%d" % __import__("time").time())
            await pg.wait_for_function("window.__ch !== undefined", timeout=90000)
            await pg.wait_for_timeout(2500)
            await pg.mouse.click(w / 2, 3)
            await pg.screenshot(path=f"{OUT}/{TAG}{name}_title.png")
            st = await pg.evaluate("__ch.state()")
            if st["mode"] != "tutorial":
                await pg.evaluate("__ch.press('mode_tutorial')")
            # steak battle
            await pg.evaluate("__ch.press('mode_battle')")
            await pg.evaluate("__ch.press('dish1')")
            await pg.evaluate("__ch.press('heat4')")
            await pg.evaluate("__ch.step(9)")
            await pg.evaluate("__ch.press('flip')")
            await pg.wait_for_timeout(900)
            await pg.screenshot(path=f"{OUT}/{TAG}{name}_steak_battle.png")
            await pg.evaluate("__ch.press('back')")
            await pg.evaluate("__ch.press('mode_tutorial')")
            await pg.evaluate("__ch.press('dish0')")
            await pg.evaluate("__ch.press('heat2')")
            await pg.evaluate("__ch.step(8)")
            await pg.evaluate("__ch.press('oil')")
            await pg.evaluate("__ch.step(4)")
            await pg.evaluate("__ch.press('egg_in')")
            await pg.evaluate("__ch.step(12)")
            await pg.wait_for_timeout(600)
            await pg.screenshot(path=f"{OUT}/{TAG}{name}_egg_tutorial.png")
            await pg.evaluate("__ch.press('serve')")
            await pg.wait_for_timeout(1200)
            await pg.screenshot(path=f"{OUT}/{TAG}{name}_egg_result.png")
            st = await pg.evaluate("__ch.state()")
            print(name, st["layout"], st["screen"], st.get("result", {}).get("grade"), "errs", len(errs))
            allerr[name] = errs
            await b.close() if name == "se" else None
            await pg.close()
        print("ERRS", json.dumps(allerr, ensure_ascii=False))
        await b.close()
asyncio.run(main())
