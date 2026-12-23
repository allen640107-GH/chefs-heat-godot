
import asyncio, sys, json, os
from playwright.async_api import async_playwright
URL = sys.argv[1]; OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)
# (名稱, 料理index, 模式, 步驟)
ROUTES = [
 ("egg_ok_tutorial", 0, "tutorial", [["heat2",8],["oil",4],["egg_in",0],["",12],["serve",0]]),
 ("egg_ok_battle", 0, "battle", [["heat2",8],["oil",4],["egg_in",0],["",12],["serve",0]]),
 ("egg_no_oil_stuck", 0, "battle", [["heat2",8],["egg_in",0],["",12],["serve",0]]),
 ("egg_high_broken", 0, "battle", [["heat4",6],["oil",2],["egg_in",0],["",9],["serve",0]]),
 ("egg_early_raw", 0, "tutorial", [["heat2",8],["oil",4],["egg_in",0],["",3],["serve",0]]),
 ("egg_burnt", 0, "battle", [["heat4",7],["oil",2],["egg_in",0],["",25],["serve",0]]),
 ("steak_ok_tutorial", 1, "tutorial", [["heat4",7],["",2],["heat3",0],["flip",0],["",5],["heat2",0],["butter",2],["serve",0]]),
 ("steak_ok_battle", 1, "battle", [["heat4",7],["",2],["heat3",0],["flip",0],["",5],["heat2",0],["butter",2],["serve",0]]),
 ("steak_no_flip", 1, "battle", [["heat4",9],["",8],["serve",0]]),
 ("steak_high_burnt", 1, "battle", [["heat4",10],["flip",0],["",14],["serve",0]]),
 ("steak_early_raw", 1, "tutorial", [["heat2",4],["serve",0]]),
 ("steak_overdone", 1, "battle", [["heat4",8],["flip",0],["",6],["butter",12],["serve",0]]),
 ("scramble_ok_tutorial", 2, "tutorial", [["heat2",8],["oil",3],["scramble_in",0],["",3],["stir",0],["",3],["stir",0],["",3],["stir",0],["",2],["serve",0]]),
 ("scramble_ok_battle", 2, "battle", [["heat2",8],["oil",3],["scramble_in",0],["",3],["stir",0],["",3],["stir",0],["",3],["stir",0],["",2],["serve",0]]),
 ("scramble_no_oil", 2, "battle", [["heat2",8],["scramble_in",0],["",3],["stir",0],["",3],["stir",0],["",4],["serve",0]]),
 ("scramble_no_stir_burnt", 2, "tutorial", [["heat3",7],["oil",3],["scramble_in",0],["",30],["serve",0]]),
 ("scramble_early_raw", 2, "battle", [["heat2",8],["oil",3],["scramble_in",0],["",2],["serve",0]]),
 ("scramble_dry", 2, "battle", [["heat2",8],["oil",3],["scramble_in",0],["",3],["stir",0],["",3],["stir",0],["",3],["stir",0],["",16],["serve",0]]),
 ("greens_ok_tutorial", 3, "tutorial", [["heat4",7],["garlic",0],["",4],["greens_in",0],["",3],["stir",0],["",2],["stir",0],["serve",0]]),
 ("greens_ok_battle", 3, "battle", [["heat4",7],["garlic",0],["",4],["greens_in",0],["",3],["stir",0],["",2],["stir",0],["serve",0]]),
 ("greens_low_watery", 3, "battle", [["heat1",8],["garlic",0],["",5],["greens_in",0],["",25],["serve",0]]),
 ("greens_burnt", 3, "tutorial", [["heat4",7],["garlic",0],["",4],["greens_in",0],["",3],["stir",0],["",3],["stir",0],["",25],["serve",0]]),
 ("greens_early_raw", 3, "battle", [["heat4",7],["garlic",0],["",4],["greens_in",0],["",1],["serve",0]]),
 ("chicken_ok_tutorial", 4, "tutorial", [["heat2",18],["chicken_in",0],["",7],["turn",0],["",6],["turn",0],["heat4",4],["",1],["serve",0]]),
 ("chicken_ok_battle", 4, "battle", [["heat2",18],["chicken_in",0],["",7],["turn",0],["",6],["turn",0],["heat4",4],["",1],["serve",0]]),
 ("chicken_hot_burnt", 4, "battle", [["heat4",12],["chicken_in",0],["",6],["turn",0],["",5],["serve",0]]),
 ("chicken_hot_raw_inside", 4, "battle", [["heat4",12],["chicken_in",0],["",4],["serve",0]]),
 ("chicken_low_soggy", 4, "battle", [["heat1",20],["chicken_in",0],["",10],["turn",0],["",10],["serve",0]]),
 ("chicken_early_raw", 4, "tutorial", [["heat2",18],["chicken_in",0],["",6],["serve",0]]),
 ("egg_B_candidate", 0, "battle", [["heat2",8],["oil",4],["egg_in",0],["",7],["serve",0]]),
 ("steak_B_nobutter", 1, "battle", [["heat4",7],["",2],["heat3",0],["flip",0],["",5],["heat2",0],["",2],["serve",0]]),
 ("scramble_B_candidate", 2, "battle", [["heat2",8],["oil",3],["scramble_in",0],["",3],["stir",0],["",3],["stir",0],["",3],["stir",0],["",9],["serve",0]]),
 ("greens_B_slightly_raw", 3, "battle", [["heat4",7],["garlic",0],["",4],["greens_in",0],["",3],["stir",0],["",2],["stir",0],["serve",0]]),
 ("chicken_B_nocrip", 4, "battle", [["heat2",18],["chicken_in",0],["",7],["turn",0],["",7],["turn",0],["",1],["serve",0]]),
 ("steak_outraw", 1, "battle", [["heat4",10],["",5],["serve",0]]),
 ("egg_B_long", 0, "battle", [["heat2",8],["oil",4],["egg_in",0],["",17],["serve",0]]),
 ("steak_B_late", 1, "battle", [["heat4",7],["",2],["heat3",0],["flip",0],["",5],["heat2",0],["butter",6],["serve",0]]),
 ("scramble_B_late", 2, "battle", [["heat2",8],["oil",3],["scramble_in",0],["",3],["stir",0],["",3],["stir",0],["",3],["stir",0],["",12],["serve",0]]),
 ("greens_B_late", 3, "battle", [["heat4",7],["garlic",0],["",4],["greens_in",0],["",3],["stir",0],["",3],["stir",0],["",6],["serve",0]]),
 ("chicken_B_late", 4, "battle", [["heat2",18],["chicken_in",0],["",7],["turn",0],["",6],["turn",0],["heat4",4],["",6],["serve",0]]),
 ("steak_outraw2", 1, "battle", [["heat4",7],["",3],["serve",0]]),
 ("steak_outraw3", 1, "battle", [["heat4",8],["flip",0],["",2],["serve",0]]),
]
DISH = ["egg","steak","scramble","greens","chicken"]
async def main():
    results = []
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        pg = await b.new_page(viewport={"width": 1280, "height": 800}, device_scale_factor=1.5)
        errs = []; audio_reqs = []
        pg.on("console", lambda m: errs.append(m.type + ": " + m.text) if m.type == "error" else None)
        pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
        pg.on("response", lambda r: audio_reqs.append((r.url.split("/")[-1], r.status)) if (".ogg" in r.url or "audio" in r.url) else None)
        await pg.goto(URL)
        await pg.wait_for_function("window.__ch !== undefined", timeout=90000)
        await pg.wait_for_timeout(2500)
        await pg.mouse.click(5, 5)
        for name, dish, mode, steps in ROUTES:
            st = await pg.evaluate("__ch.state()")
            if st["screen"] != "title":
                await pg.evaluate("__ch.press('back')"); await pg.wait_for_timeout(200)
            if st["mode"] != mode:
                await pg.evaluate(f"__ch.press('mode_{mode}')")
            await pg.evaluate(f"__ch.press('dish{dish}')")
            await pg.wait_for_timeout(200)
            mid = None
            for i, (act, sec) in enumerate(steps):
                if act: await pg.evaluate(f"__ch.press('{act}')")
                if sec: await pg.evaluate(f"__ch.step({sec})")
                if i == len(steps) - 2 and len(steps) > 2:
                    await pg.wait_for_timeout(500)
                    await pg.screenshot(path=f"{OUT}/{name}_cooking.png")
            await pg.wait_for_timeout(1200)
            st = await pg.evaluate("__ch.state()")
            await pg.screenshot(path=f"{OUT}/{name}_result.png")
            r = st.get("result", {})
            row = {"route": name, "dish": DISH[dish], "mode": st["mode"], "screen": st["screen"], "grade": r.get("grade"),
                   "visual": r.get("visual"), "done_text": r.get("done_text"), "look_text": r.get("look_text"),
                   "total": round(r.get("total", 0), 1), "reasons": r.get("reasons"), "bubble": st.get("bubble"), "chef": st.get("chef")}
            results.append(row)
            print(json.dumps(row, ensure_ascii=False))
        print("ERRS", errs)
        print("AUDIO_REQS", audio_reqs[:5], len(audio_reqs))
        await b.close()
    json.dump(results, open(f"{OUT}/routes.json", "w"), ensure_ascii=False, indent=1)
asyncio.run(main())
