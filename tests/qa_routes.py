#!/usr/bin/env python3
"""全路線 QA：python3 tests/qa_routes.py <URL> <輸出資料夾>。以 window.__ch 操作，檢查評級／評語／狀態。"""
import asyncio, sys, json, os, time
from playwright.async_api import async_playwright
URL = sys.argv[1]; OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)
ST = ["", 3]
def ok_steak(extra_butter=True):
    s = [["heat4",12],["flip",0],["",2.5],["heat2",0]]
    s += [["butter",3.5]] if extra_butter else [["",3.5]]
    return s + [["serve",0]]
# 12 秒剛好接近蛋白凝固門檻 0.85；多煎 1 秒，仍在完美熟度範圍內
EGG = [["heat2",8],["oil",4],["egg_in",0],["",13],["serve",0]]
SCR = [["heat2",8],["oil",3],["scramble_in",0],ST,["stir",0],ST,["stir",0],ST,["stir",0],["",2],["serve",0]]
GRN = [["heat4",7],["oil",1],["garlic",0],["",3],["greens_in",0],ST,["stir",0],["",2],["stir",0],["",1.5],["serve",0]]
CHK = [["heat2",18],["chicken_in",0],["",9],["turn",0],["",9],["turn",0],["heat4",4],["",0.5],["serve",0]]
# 名稱, 料理, 模式, 步驟, 允許評級
ROUTES = [
 ("egg_ok_tutorial",0,"tutorial",EGG,"S"), ("egg_ok_battle",0,"battle",EGG,"S"),
 ("egg_no_oil",0,"battle",[["heat2",8],["egg_in",0],["",12],["serve",0]],"失敗"),
 ("egg_high_broken",0,"battle",[["heat4",6],["oil",2],["egg_in",0],["",9],["serve",0]],"B 失敗"),
 ("egg_early_raw",0,"tutorial",[["heat2",8],["oil",4],["egg_in",0],["",3],["serve",0]],"失敗"),
 ("egg_slightly_raw",0,"battle",[["heat2",8],["oil",4],["egg_in",0],["",9],["serve",0]],"B"),
 ("egg_burnt",0,"battle",[["heat4",7],["oil",2],["egg_in",0],["",25],["serve",0]],"失敗"),
 ("egg_cold_heat_off",0,"battle",[["egg_in",0],["",150],["serve",0]],"失敗"),
 ("steak_ok_tutorial",1,"tutorial",ok_steak(),"S"), ("steak_ok_battle",1,"battle",ok_steak(),"S"),
 ("steak_no_butter",1,"battle",ok_steak(False),"B 失敗"),
 ("steak_no_butter_done",1,"battle",[["heat4",12],["flip",0],["",2.5],["heat1",0],["",24],["serve",0]],"B"),
 ("steak_noflip_12",1,"battle",[["heat4",12],["serve",0]],"失敗"),
 ("steak_noflip_14",1,"battle",[["heat4",14],["serve",0]],"失敗"),
 ("steak_noflip_med",1,"battle",[["heat3",26],["serve",0]],"失敗"),
 ("steak_weak_side",1,"battle",[["heat3",18],["flip",0],["",10],["butter",3],["serve",0]],"B 失敗"),
 ("steak_outraw_18",1,"battle",[["heat4",18],["serve",0]],"失敗"),
 ("steak_outraw_20",1,"battle",[["heat4",20],["serve",0]],"失敗"),
 ("steak_outraw_flip",1,"battle",[["heat4",9],["flip",0],["",10],["serve",0]],"失敗"),
 ("steak_early_raw",1,"tutorial",[["heat2",4],["serve",0]],"失敗"),
 ("steak_overdone",1,"battle",[["heat4",12],["flip",0],["",3],["heat2",0],["butter",30],["serve",0]],"B 失敗"),
 ("scramble_ok_tutorial",2,"tutorial",SCR,"S"), ("scramble_ok_battle",2,"battle",SCR,"S"),
 ("scramble_no_oil",2,"battle",[["heat2",8],["scramble_in",0],ST,["stir",0],ST,["stir",0],["",4],["serve",0]],"失敗"),
 ("scramble_no_stir",2,"battle",[["heat2",8],["oil",3],["scramble_in",0],["",10],["serve",0]],"B 失敗"),
 ("scramble_burnt",2,"tutorial",[["heat3",7],["oil",3],["scramble_in",0],["",30],["serve",0]],"失敗"),
 ("scramble_cold_heat_off",2,"battle",[["scramble_in",0],["",40],["serve",0]],"失敗"),
 ("greens_ok_tutorial",3,"tutorial",GRN,"S"), ("greens_ok_battle",3,"battle",GRN,"S"),
 ("greens_no_oil",3,"battle",[x for x in GRN if x[0] != "oil"],"B 失敗"),
 ("greens_watery",3,"battle",[["heat1",8],["oil",1],["garlic",0],["",5],["greens_in",0],["",25],["serve",0]],"失敗"),
 ("greens_burnt",3,"tutorial",[["heat4",7],["oil",1],["garlic",0],["",4],["greens_in",0],ST,["stir",0],ST,["stir",0],["",25],["serve",0]],"失敗"),
 ("greens_early_raw",3,"battle",[["heat4",7],["oil",1],["garlic",0],["",4],["greens_in",0],["",1],["serve",0]],"失敗"),
 ("chicken_ok_tutorial",4,"tutorial",CHK,"S"), ("chicken_ok_battle",4,"battle",CHK,"S"),
 ("chicken_overcooked",4,"battle",[["heat2",18],["chicken_in",0],["",20],["turn",0],["",20],["heat4",4],["",2],["serve",0]],"A B 失敗"),
 ("chicken_nocrisp",4,"battle",[["heat2",18],["chicken_in",0],["",9],["turn",0],["",9],["serve",0]],"B 失敗"),
 ("chicken_pale_cooked",4,"battle",[["heat2",18],["chicken_in",0],["",9],["turn",0],["",9],["serve",0]],"B"),
 ("greens_near_miss",3,"battle",[["heat4",7],["oil",1],["garlic",0],["",3],["greens_in",0],ST,["stir",0],["",2.6],["serve",0]],"A"),
 ("chicken_hot_burnt",4,"battle",[["heat4",12],["chicken_in",0],["",6],["turn",0],["",5],["serve",0]],"失敗"),
 ("chicken_hot_raw_inside",4,"battle",[["heat4",12],["chicken_in",0],["",4],["serve",0]],"失敗"),
 ("chicken_low_soggy",4,"battle",[["heat1",20],["chicken_in",0],["",10],["turn",0],["",10],["serve",0]],"失敗"),
]
DISH = ["egg","steak","scramble","greens","chicken"]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qa_tutorial import decide, ORDER
IDS = ORDER
# 鮭魚之後的 6 道：以提示駕駛（教學），實戰重播同一套操作時序；另測各種失敗／瑕疵結局
AUTO_DISHES = ["salmon","gyoza","shrimp","teriyaki","sanbei","pork_belly"]
AUTO = [("ok_tutorial","S"),("ok_battle","S"),("empty","失敗"),("incomplete","失敗"),("early_serve","A B 失敗"),("overwait","A B 失敗"),("burnt","失敗")]

async def auto_route(pg, d, kind, cache):
    st = await pg.evaluate("__ch.state()")
    if st["screen"] != "title": await pg.evaluate("__ch.press('back')")
    mode = "battle" if kind == "ok_battle" else "tutorial"
    await pg.evaluate(f"__ch.press('mode_{mode}')"); await pg.evaluate(f"__ch.press('dish{IDS.index(d)}')")
    await pg.wait_for_timeout(150)
    if kind == "empty":
        await pg.evaluate("__ch.press('heat2')"); await pg.evaluate("__ch.step(6)"); await pg.evaluate("__ch.press('serve')")
    elif kind == "ok_battle":
        for i in range(400):
            st = await pg.evaluate("__ch.state()")
            if st["screen"] != "play": break
            if (st.get("v24") or {}).get("incident") == "active":
                await pg.evaluate("__ch.press('lid24')")
            st["hint"] = st.get("thint", "")  # 實戰模式不顯示提示，QA 讀隱藏提示駕駛
            a = decide(d, st)
            if a: await pg.evaluate(f"__ch.press('{a}')")
            await pg.evaluate("__ch.step(0.5)")
            await pg.wait_for_timeout(15)
    else:
        acts = []; food = False
        for i in range(400):
            st = await pg.evaluate("__ch.state()")
            if st["screen"] != "play": break
            a = decide(d, st)
            if a and not a.startswith("heat") and a not in ("oil", "serve"): food = True
            if kind == "early_serve" and i >= len(cache[d]) - 11:
                await pg.evaluate("__ch.press('serve')"); break  # 比完美時序早約 5 秒起鍋
            if a == "serve" and kind == "overwait":
                await pg.evaluate("__ch.step(14)"); await pg.evaluate("__ch.press('serve')"); break
            acts.append(a)
            if a: await pg.evaluate(f"__ch.press('{a}')")
            if food and kind == "incomplete":
                await pg.evaluate("__ch.step(3)"); await pg.evaluate("__ch.press('serve')"); break
            if food and kind == "burnt":
                await pg.evaluate("__ch.press('heat4')"); await pg.evaluate("__ch.step(45)"); await pg.evaluate("__ch.press('serve')"); break
            await pg.evaluate("__ch.step(0.5)")
            await pg.wait_for_timeout(15)
        if kind == "ok_tutorial":
            acts.append("serve") if not acts or acts[-1] != "serve" else None
            cache[d] = acts
    await pg.wait_for_timeout(1400)
    return await pg.evaluate("__ch.state()")


async def wait_for(pg, cond, step=0.1, limit=120.0):
    t = 0.0
    st = await pg.evaluate("__ch.state()")
    while t < limit:
        if st.get("screen") == "play" and (st.get("v24") or {}).get("incident") == "active":
            await pg.evaluate("__ch.press('lid24')")
        if st.get("screen") != "play" or cond(st):
            return st
        await pg.evaluate(f"__ch.step({step})")
        st = await pg.evaluate("__ch.state()")
        t += step
    return st

async def run_state_route(pg, name, dish_id, out_dir):
    if dish_id == "egg":
        await pg.evaluate("__ch.press('heat2')")
        await wait_for(pg, lambda s: s.get("s_pan", 0) >= 120)
        await pg.evaluate("__ch.press('oil')")
        await wait_for(pg, lambda s: s.get("s_pan", 0) >= 145)
        await pg.evaluate("__ch.press('egg_in')")
        pre = await wait_for(pg, lambda s: s.get("s_white", 0) >= 0.94)
        await pg.evaluate("__ch.press('serve')")
        return pre
    if dish_id == "steak":
        await pg.evaluate("__ch.press('heat4')")
        await wait_for(pg, lambda s: s.get("s_side_a", 0) >= 0.72, step=0.05)
        await pg.evaluate("__ch.press('flip')")
        await pg.wait_for_timeout(400)
        await pg.screenshot(path=f"{out_dir}/{name}_before_butter.png")
        await wait_for(pg, lambda s: s.get("s_side_b", 0) >= 0.60, step=0.05)
        await pg.evaluate("__ch.press('heat2')")
        await pg.evaluate("__ch.press('butter')")
        await wait_for(pg, lambda s: s.get("s_butter_melt", 0) >= 0.50, step=0.05)
        await pg.screenshot(path=f"{out_dir}/{name}_after_butter.png")
        pre = await wait_for(pg, lambda s: s.get("s_core", 0) >= 56.5, step=0.05)
        await pg.evaluate("__ch.press('serve')")
        return pre
    if dish_id == "scramble":
        await pg.evaluate("__ch.press('heat2')")
        await wait_for(pg, lambda s: s.get("s_pan", 0) >= 120)
        await pg.evaluate("__ch.press('oil')")
        await wait_for(pg, lambda s: s.get("s_pan", 0) >= 140)
        await pg.evaluate("__ch.press('scramble_in')")
        t = 0.0
        pre = await pg.evaluate("__ch.state()")
        while t < 90.0 and pre.get("screen") == "play" and pre.get("s_set", 0) < 0.96:
            if pre.get("s_since_stir", 0) >= 2.8:
                await pg.evaluate("__ch.press('stir')")
            await pg.evaluate("__ch.step(0.1)")
            pre = await pg.evaluate("__ch.state()")
            t += 0.1
        await pg.evaluate("__ch.press('serve')")
        return pre
    if dish_id == "greens":
        await pg.evaluate("__ch.press('heat4')")
        await wait_for(pg, lambda s: s.get("s_pan", 0) >= 150)
        await pg.evaluate("__ch.press('oil')")
        await pg.evaluate("__ch.press('garlic')")
        await wait_for(pg, lambda s: s.get("s_garlic_brown", 0) >= 0.45)
        await pg.evaluate("__ch.press('greens_in')")
        t = 0.0
        pre = await pg.evaluate("__ch.state()")
        while t < 90.0 and pre.get("screen") == "play" and not (pre.get("s_green", 0) >= 0.95 and pre.get("s_water", 1) <= 0.12):
            if pre.get("s_since_stir", 0) >= 2.5:
                await pg.evaluate("__ch.press('stir')")
            await pg.evaluate("__ch.step(0.1)")
            pre = await pg.evaluate("__ch.state()")
            t += 0.1
        await pg.evaluate("__ch.press('serve')")
        return pre
    if dish_id == "chicken":
        await pg.evaluate("__ch.press('heat2')")
        await wait_for(pg, lambda s: s.get("s_pan", 0) >= 158)
        await pg.evaluate("__ch.press('chicken_in')")
        t = 0.0
        st = await pg.evaluate("__ch.state()")
        while t < 90.0 and st.get("screen") == "play" and st.get("s_core", 0) < 72.0:
            if st.get("s_since_turn", 0) >= 8.0:
                await pg.evaluate("__ch.press('turn')")
            await pg.evaluate("__ch.step(0.1)")
            st = await pg.evaluate("__ch.state()")
            t += 0.1
        await pg.evaluate("__ch.press('heat4')")
        pre = await wait_for(pg, lambda s: s.get("s_crisp", 0) >= 2.5 or s.get("s_surf", 0) >= 0.92)
        await pg.evaluate("__ch.press('serve')")
        return pre
    return {}

async def run_greens_near_miss(pg):
    # 只依遊戲狀態決定下一步，不用固定秒數：青菜炒到接近熟、但還沒到 S 的熟度就起鍋
    await pg.evaluate("__ch.press('heat4')")
    await wait_for(pg, lambda s: s.get("s_pan", 0) >= 170)
    await pg.evaluate("__ch.press('oil')")
    await pg.evaluate("__ch.press('garlic')")
    await wait_for(pg, lambda s: s.get("s_garlic_brown", 0) >= 0.45)
    await pg.evaluate("__ch.press('greens_in')")
    pre = await wait_for(pg, lambda s: s.get("s_green", 0) >= 0.78, step=0.05)
    if pre.get("s_since_stir", 0) >= 2.5:
        await pg.evaluate("__ch.press('stir')")
        pre = await pg.evaluate("__ch.state()")
    await pg.evaluate("__ch.press('serve')")
    return pre

async def main():

    results = []; bad = []
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True, args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"])
        pg = await b.new_page(viewport={"width": 1280, "height": 800})
        errs = []
        pg.on("console", lambda m: errs.append(m.text) if m.type == "error" else None)
        pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
        await pg.goto(URL + "?nc=%d" % time.time())
        await pg.wait_for_function("window.__ch !== undefined", timeout=120000)
        await pg.wait_for_timeout(2000)
        await pg.mouse.click(640, 3)
        only = os.environ.get("ONLY")
        for name, dish, mode, steps, allow in ROUTES:
            if only and only not in name: continue
            st = await pg.evaluate("__ch.state()")
            if st["screen"] != "title": await pg.evaluate("__ch.press('back')")
            await pg.evaluate(f"__ch.press('mode_{mode}')")
            await pg.evaluate(f"__ch.press('dish{IDS.index(DISH[dish])}')")
            if name == "greens_near_miss":
                await pg.wait_for_function("__ch.state().screen === 'play' && __ch.state().dish_id === 'greens'", timeout=30000)
            else:
                await pg.wait_for_timeout(150)
            pre = {}
            if name.endswith(("_ok_tutorial", "_ok_battle")) and DISH[dish] in ("egg", "steak", "scramble", "greens", "chicken"):
                pre = await run_state_route(pg, name, DISH[dish], OUT)
            elif name == "greens_near_miss":
                pre = await run_greens_near_miss(pg)
            else:
                for act, sec in steps:
                    if act == "serve": pre = await pg.evaluate("__ch.state()")
                    if act: await pg.evaluate(f"__ch.press('{act}')")
                    if DISH[dish] in ("egg","scramble","greens"): sec = round(sec / 0.85, 2)  # 第1章節奏放寬（時間流速 0.85）
                    if sec: await pg.evaluate(f"__ch.step({sec})")
            if name.startswith(("greens_ok", "chicken_ok", "scramble_ok", "egg_ok")):
                pass
            if name == "greens_near_miss":
                await pg.wait_for_function("__ch.state().screen === 'result'", timeout=30000)
                await pg.evaluate('() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)))')
            else:
                await pg.wait_for_timeout(1400)
            st = await pg.evaluate("__ch.state()")
            await pg.screenshot(path=f"{OUT}/{name}_result.png")
            r = st.get("result", {})
            keys = ["s_core","s_side_a","s_side_b","s_bottom","s_surf","s_crisp","s_absorb","s_pan","s_white","s_set","s_green","s_water","s_burn"]
            row = {"route": name, "grade": r.get("grade"), "expect": allow, "total": round(r.get("total", 0), 1), "done": r.get("done_text"), "look": r.get("look_text"),
                   "reasons": r.get("reasons"), "chef": st.get("chef"), "state": {k[2:]: round(pre[k], 2) for k in keys if k in pre}}
            row["pass"] = r.get("grade") in allow.split()
            if "outraw" in name and not any("外焦內生" in x for x in (r.get("reasons") or [])): row["pass"] = False
            if row["grade"] == "S" and row["reasons"] != ["火候掌控完美，這道菜可以端上桌了！"]: row["pass"] = False
            if row["chef"] == "eating" and DISH[dish] != "steak": row["pass"] = False
            img = st.get("result_img", ""); row["img"] = img
            core = r.get("core")
            if DISH[dish] == "chicken" and core is not None:
                raw_imgs = ("plated_chicken_raw", "plated_chicken_outraw", "plated_chicken_soggyraw")
                if (img in raw_imgs) != (core < 70): row["pass"] = False
            if name == "chicken_pale_cooked" and img != "plated_chicken_pale": row["pass"] = False
            if row["grade"] != "S" and any("火候掌控完美" in x for x in (r.get("reasons") or [])): row["pass"] = False
            if name == "greens_near_miss" and (r.get("heat", 100) >= 90 or r.get("done_text") == "熟度剛好・翠綠"): row["pass"] = False
            if not row["pass"]: bad.append(name)
            results.append(row)
            print(json.dumps(row, ensure_ascii=False), flush=True)
        cache = {}
        for d in AUTO_DISHES:
            for kind, allow in AUTO:
                name = f"{d}_{kind}"
                if only and only not in name: continue
                st = await auto_route(pg, d, kind, cache)
                await pg.screenshot(path=f"{OUT}/{name}_result.png")
                r = st.get("result") or {}
                row = {"route": name, "grade": r.get("grade"), "expect": allow, "total": round(r.get("total", 0), 1), "done": r.get("done_text"), "look": r.get("look_text"), "reasons": r.get("reasons"), "img": st.get("result_img", "")}
                row["pass"] = st.get("screen") == "result" and r.get("grade") in allow.split()
                if row["grade"] == "S" and row["reasons"] != ["火候掌控完美，這道菜可以端上桌了！"]: row["pass"] = False
                if not row["pass"]: bad.append(name)
                results.append(row)
                print(json.dumps(row, ensure_ascii=False), flush=True)
        print("ERRS", errs)
        print("ROUTES", len(results), "FAILED", bad)
        await b.close()
    json.dump(results, open(f"{OUT}/routes.json", "w"), ensure_ascii=False, indent=1)
    return bool(bad or errs or not results)
sys.exit(1 if asyncio.run(main()) else 0)
