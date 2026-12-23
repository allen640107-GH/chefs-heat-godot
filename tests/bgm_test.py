import asyncio, sys, json, time
from playwright.async_api import async_playwright
URL = sys.argv[1]; OUT = sys.argv[2] if len(sys.argv) > 2 else None
def brief(s):
    return {k: (round(v, 1) if isinstance(v, float) else v) for k, v in s.items() if k in ("screen","mode","bgm_track","bgm_db","bgm_playing","bgm_duck_db","danger_gain","danger_db","jingle_playing","voice_playing","music_off","muted","music_bus_mute","sfx_bus_mute","persona")}
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--autoplay-policy=no-user-gesture-required"])
        pg = await b.new_page(viewport={"width": 1280, "height": 800})
        errs = []; bad = []; ogg = []
        pg.on("console", lambda m: errs.append(m.type + ": " + m.text) if m.type == "error" else None)
        pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
        pg.on("response", lambda r: (ogg.append(r.url.split("/")[-1]) if ".ogg" in r.url else None, bad.append((r.url, r.status)) if r.status >= 400 else None))
        await pg.goto(URL + ("&" if "?" in URL else "?") + "nc=%d" % time.time())
        await pg.wait_for_function("window.__ch !== undefined", timeout=90000)
        await pg.wait_for_timeout(2500)
        print("before click", brief(await pg.evaluate("__ch.state()")))
        await pg.mouse.click(640, 20)
        await pg.wait_for_timeout(2500)
        print("title after click", brief(await pg.evaluate("__ch.state()")))
        # ensure music on & sfx on
        st = await pg.evaluate("__ch.state()")
        if st["music_off"]: await pg.evaluate("__ch.press('music')")
        if st["muted"]: await pg.evaluate("__ch.press('mute')")
        # tutorial steak
        await pg.evaluate("__ch.press('mode_tutorial')"); await pg.evaluate("__ch.press('dish1')")
        await pg.wait_for_timeout(2500)
        print("tutorial play", brief(await pg.evaluate("__ch.state()")))
        await pg.evaluate("__ch.press('back')")
        # battle steak: danger by leaving on high heat
        await pg.evaluate("__ch.press('mode_battle')"); await pg.evaluate("__ch.press('dish1')")
        await pg.wait_for_timeout(2500)
        print("battle play", brief(await pg.evaluate("__ch.state()")))
        await pg.evaluate("__ch.press('heat4')")
        samples = []
        for i in range(16):
            await pg.evaluate("__ch.step(1)"); await pg.wait_for_timeout(250)
            s = await pg.evaluate("__ch.state()")
            samples.append((i + 1, round(s.get("s_pan", 0)), round(s["danger_gain"], 2), round(s["danger_db"], 1), s["voice_playing"], round(s["bgm_duck_db"], 1), round(s["bgm_db"], 1)))
        for x in samples: print("t", x)
        # ducking observation: watch voice start
        ducks = []
        for i in range(30):
            s = await pg.evaluate("__ch.state()")
            ducks.append((s["voice_playing"], round(s["bgm_duck_db"], 1)))
            await pg.wait_for_timeout(200)
        print("duck samples", ducks)
        # music toggle
        await pg.evaluate("__ch.press('music')"); await pg.wait_for_timeout(300)
        print("music off", brief(await pg.evaluate("__ch.state()")))
        await pg.evaluate("__ch.press('mute')"); await pg.wait_for_timeout(300)
        print("music off + sfx off", brief(await pg.evaluate("__ch.state()")))
        await pg.evaluate("__ch.press('mute')"); await pg.evaluate("__ch.press('music')"); await pg.wait_for_timeout(300)
        print("both on", brief(await pg.evaluate("__ch.state()")))
        # persistence
        await pg.evaluate("__ch.press('music')")
        await pg.reload()
        await pg.wait_for_function("window.__ch !== undefined", timeout=90000)
        await pg.wait_for_timeout(2500)
        await pg.mouse.click(640, 20); await pg.wait_for_timeout(1500)
        s = await pg.evaluate("__ch.state()")
        print("after reload music_off persisted", s["music_off"], brief(s))
        if s["music_off"]: await pg.evaluate("__ch.press('music')")
        # result jingles: success and fail
        await pg.evaluate("__ch.press('mode_battle')"); await pg.evaluate("__ch.press('dish0')")
        for act, sec in [["heat2",8],["oil",4],["egg_in",0],["",12],["serve",0]]:
            if act: await pg.evaluate(f"__ch.press('{act}')")
            if sec: await pg.evaluate(f"__ch.step({sec})")
        await pg.wait_for_timeout(1200)
        s = await pg.evaluate("__ch.state()")
        print("result success", s["result"]["grade"], brief(s))
        if OUT: await pg.screenshot(path=f"{OUT}/bgm_result_success.png")
        await pg.evaluate("__ch.press('back')")
        await pg.evaluate("__ch.press('dish0')")
        for act, sec in [["heat2",8],["egg_in",0],["",12],["serve",0]]:
            if act: await pg.evaluate(f"__ch.press('{act}')")
            if sec: await pg.evaluate(f"__ch.step({sec})")
        await pg.wait_for_timeout(1200)
        s = await pg.evaluate("__ch.state()")
        print("result fail", s["result"]["grade"], brief(s))
        print("HTTP>=400", bad)
        print("OGG requests", len(ogg))
        print("ERRS", errs)
        await b.close()
asyncio.run(main())
