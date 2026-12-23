
import asyncio, sys, json
from playwright.async_api import async_playwright
URL = sys.argv[1]
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        pg = await b.new_page(viewport={"width": 1280, "height": 800})
        errs = []; bad = []; reqs = []
        pg.on("console", lambda m: errs.append(m.type + ": " + m.text) if m.type == "error" else None)
        pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
        pg.on("response", lambda r: (reqs.append(r.url.split("/")[-1]), bad.append((r.url, r.status)) if r.status >= 400 else None))
        await pg.goto(URL)
        await pg.wait_for_function("window.__ch !== undefined", timeout=90000)
        await pg.wait_for_timeout(3000)
        s0 = await pg.evaluate("__ch.state()")
        print("before click: unlocked", s0["audio_unlocked"], "ambient", s0["ambient_playing"])
        await pg.mouse.click(640, 780)  # real click on empty bottom area? choose safe spot
        await pg.wait_for_timeout(800)
        s1 = await pg.evaluate("__ch.state()")
        print("after real click: unlocked", s1["audio_unlocked"], "ambient", s1["ambient_playing"], "screen", s1["screen"])
        if s1["screen"] != "title":
            await pg.evaluate("__ch.press('back')")
        # persona cycle
        seq = []
        for i in range(3):
            st = await pg.evaluate("__ch.state()"); seq.append(st["persona"])
            await pg.evaluate("__ch.press('persona')")
        st = await pg.evaluate("__ch.state()"); seq.append(st["persona"])
        print("persona cycle", seq)
        # set toxic
        while (await pg.evaluate("__ch.state()"))["persona"] != "toxic":
            await pg.evaluate("__ch.press('persona')")
        # volume cycle & mute
        vols = []
        for i in range(4):
            st = await pg.evaluate("__ch.state()"); vols.append((st["volume"], st["muted"]))
            await pg.evaluate("__ch.press('vol')")
        print("volume cycle", vols)
        await pg.evaluate("__ch.press('mute')")
        print("mute on", (await pg.evaluate("__ch.state()"))["muted"])
        await pg.evaluate("__ch.press('mute')")
        print("mute off", (await pg.evaluate("__ch.state()"))["muted"])
        while (await pg.evaluate("__ch.state()"))["volume"] < 0.7:
            await pg.evaluate("__ch.press('vol')")
        # cook steak and watch sizzle & voice
        await pg.evaluate("__ch.press('mode_tutorial')")
        await pg.evaluate("__ch.press('dish1')")
        await pg.wait_for_timeout(1500)
        st = await pg.evaluate("__ch.state()")
        print("steak start voice_playing", st["voice_playing"], "bubble", st["bubble"])
        await pg.evaluate("__ch.press('heat1')"); await pg.evaluate("__ch.step(10)"); await pg.wait_for_timeout(1200)
        a = await pg.evaluate("__ch.state()")
        await pg.evaluate("__ch.press('heat4')"); await pg.evaluate("__ch.step(10)"); await pg.wait_for_timeout(1500)
        c = await pg.evaluate("__ch.state()")
        print("sizzle low heat db/pitch", round(a["sizzle_db"],1), round(a["sizzle_pitch"],2), " high heat", round(c["sizzle_db"],1), round(c["sizzle_pitch"],2), "pan", round(c["s_pan"]))
        await pg.evaluate("__ch.press('flip')"); await pg.wait_for_timeout(500)
        # chicken fry loop
        await pg.evaluate("__ch.press('serve')"); await pg.wait_for_timeout(500)
        await pg.evaluate("__ch.press('back')")
        await pg.evaluate("__ch.press('dish4')")
        await pg.evaluate("__ch.press('heat3')"); await pg.evaluate("__ch.step(14)")
        await pg.evaluate("__ch.press('chicken_in')"); await pg.evaluate("__ch.step(6)"); await pg.wait_for_timeout(1500)
        c = await pg.evaluate("__ch.state()")
        print("chicken fry db", round(c["fry_db"],1), "voice", c["voice_playing"], "bubble", c["bubble"])
        # mute persona
        while (await pg.evaluate("__ch.state()"))["persona"] != "mute":
            await pg.evaluate("__ch.press('persona')")
        await pg.evaluate("__ch.press('turn')"); await pg.wait_for_timeout(500)
        c = await pg.evaluate("__ch.state()")
        print("persona mute: bubble", repr(c["bubble"]), "voice", c["voice_playing"])
        # gentle
        await pg.evaluate("__ch.press('persona')")
        c = await pg.evaluate("__ch.state()")
        print("persona now", c["persona"])
        await pg.evaluate("__ch.press('back')")
        await pg.evaluate("__ch.press('dish0')"); await pg.wait_for_timeout(1200)
        c = await pg.evaluate("__ch.state()")
        print("gentle start bubble", c["bubble"], "voice", c["voice_playing"])
        print("HTTP>=400", bad)
        print("ERRS", errs)
        await b.close()
asyncio.run(main())
