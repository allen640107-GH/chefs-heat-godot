#!/usr/bin/env python3
"""v2.3 專項 QA：
1. 全 15 道菜（含隱藏菜主廚秘製脆皮豬五花）寫實熟度視覺進程：上色、焦脆、油泡、蒸氣、接近燒焦黑煙、起鍋擺盤特寫
2. 手勢操作：往上滑翻面、傾斜鍋子淋油（拖曳＋deviceorientation）、畫圈翻炒、按住壓煎；不符手勢不誤觸；按鈕仍照常可用
3. 震動：Android 支援時呼叫 navigator.vibrate；不支援時（undefined）靜默略過、0 錯誤
4. 火候音效：火越大滋滋聲越大；接近燒焦切換為警示聲；關音效時背景音樂與環境音不能靜音
5. v2.2 → v2.3 舊存檔遷移：保留成績、星星、限時、鍋具、養鍋、語言與隱藏解鎖，並自動跳出 v2.3 公告
6. 中英文 × 電腦(1280×720)、Fold 外螢幕(344×882)、iPhone SE(375×667)、Fold 展開(768×900) 實戰畫面截圖
用法：python3 tests/qa_v23.py <URL> <OUT_DIR>
"""
import asyncio, json, math, os, sys, time
from playwright.async_api import async_playwright

URL = sys.argv[1]
OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)

ORDER = ['egg','greens','scramble','tofu','shrimp','scallion','salmon','gyoza','teriyaki','steak','chicken','ribs','sanbei','brulee','pork_belly']
SETUP = {
    'egg': ['oil', 'egg_in'],
    'greens': ['oil', 'garlic', 'greens_in'],
    'scramble': ['oil', 'scramble_in'],
    'tofu': ['pat', 'oil', 'tofu_in'],
    'shrimp': ['oil', 'garlic', 'shrimp_in'],
    'scallion': ['oil', 'dough_in'],
    'salmon': ['oil', 'salmon_in'],
    'gyoza': ['oil', 'gyoza_in'],
    'teriyaki': ['thigh_in'],
    'steak': [],
    'chicken': ['chicken_in'],
    'ribs': ['ribs_in'],
    'sanbei': ['ginger', 'chicken_pieces'],
    'brulee': ['custard', 'bake'],
    'pork_belly': ['pork_in'],
}

fails = []
def chk(cond, msg):
    if not cond:
        fails.append(msg)
    print(('PASS' if cond else 'FAIL'), msg, flush=True)

async def boot(pg, lang='zh', close_notice=True):
    await pg.goto(URL + '?nc=%d' % int(time.time() * 1000))
    await pg.wait_for_function('window.__ch !== undefined', timeout=120000)
    await pg.wait_for_timeout(1800)
    await pg.evaluate(f"__ch.qa({{lang:'{lang}', persona:'mute', keep_hidden_v22:true}})")
    await pg.wait_for_timeout(200)
    st = await pg.evaluate('__ch.state()')
    if close_notice and st.get('notice_open'):
        await pg.evaluate("__ch.press('notice_close')")
        await pg.wait_for_timeout(200)
    return await pg.evaluate('__ch.state()')

async def enter_dish(pg, dish_id, mode='battle'):
    st = await pg.evaluate('__ch.state()')
    if st.get('screen') == 'play':
        await pg.evaluate("__ch.press('back')")
        await pg.evaluate("__ch.press('quit_yes')")
    elif st.get('screen') != 'title':
        await pg.evaluate("__ch.press('back')")
    await pg.evaluate(f"__ch.press('mode_{mode}')")
    await pg.evaluate(f"__ch.press('dish{ORDER.index(dish_id)}')")
    await pg.wait_for_timeout(450)
    return await pg.evaluate('__ch.state()')

async def test_15_dishes_visuals(br, errs):
    ctx = await br.new_context(viewport={'width': 1280, 'height': 720})
    pg = await ctx.new_page()
    pg.on('console', lambda m: errs.append('vis: ' + m.text) if m.type == 'error' else None)
    pg.on('pageerror', lambda e: errs.append('vis PAGEERR: ' + str(e)))
    await boot(pg, 'zh')
    for d in ORDER:
        st = await enter_dish(pg, d, 'battle')
        chk(st.get('screen') == 'play' and st.get('dish_id') == d, f'15菜進入 {d}')
        await pg.evaluate("__ch.press('heat3')")
        await pg.evaluate('__ch.step(6)')
        for a in SETUP[d]:
            await pg.evaluate(f"__ch.press('{a}')")
            await pg.evaluate('__ch.step(1.5)')
        await pg.wait_for_timeout(200)
        st1 = await pg.evaluate('__ch.state()')
        # 繼續加熱到明顯上色與接近燒焦
        await pg.evaluate("__ch.press('heat4')")
        await pg.evaluate('__ch.step(22)')
        await pg.wait_for_timeout(350)
        st2 = await pg.evaluate('__ch.state()')
        v1 = st1.get('v23') or {}
        v2 = st2.get('v23') or {}
        has_prog = (v2.get('brown', 0) > 0.05 or v2.get('crisp', 0) > 0.05) and (v2.get('steam', 0) > 0.05 or v2.get('smoke', 0) > 0.05)
        has_burn = v2.get('burn', 0) > 0.05 or v2.get('smoke', 0) > 0.1
        has_bub = v2.get('bubbles', 0) > 0.1 or v1.get('bubbles', 0) > 0.1
        chk(has_prog and has_burn and has_bub,
            f'15菜熟度視覺 {d} (brown={v2.get("brown",0):.2f} crisp={v2.get("crisp",0):.2f} burn={v2.get("burn",0):.2f} steam={v2.get("steam",0):.2f} bub={v2.get("bubbles",0):.2f} smoke={v2.get("smoke",0):.2f})')
        if d in ('steak', 'pork_belly', 'egg', 'chicken', 'brulee'):
            await pg.screenshot(path=f'{OUT}/vis_{d}.png')
    # 檢查起鍋擺盤特寫（serve_zoom）
    await pg.evaluate("__ch.press('serve')")
    await pg.wait_for_timeout(300)
    st_res = await pg.evaluate('__ch.state()')
    chk(st_res.get('screen') == 'result' and st_res.get('v23', {}).get('serve_zoom', 0) > 0.05,
        f'起鍋擺盤特寫動畫 serve_zoom={st_res.get("v23", {}).get("serve_zoom", 0):.2f}')
    await ctx.close()

async def test_gestures_and_vibration(br, errs):
    # (A) Android 支援 navigator.vibrate
    ctx = await br.new_context(viewport={'width': 1280, 'height': 720})
    await ctx.add_init_script("""
      window.__vibLog = [];
      Object.defineProperty(navigator, 'vibrate', {
        configurable: true,
        value: function(pat) { window.__vibLog.push(pat); return true; }
      });
    """)
    pg = await ctx.new_page()
    pg.on('console', lambda m: errs.append('gestA: ' + m.text) if m.type == 'error' else None)
    pg.on('pageerror', lambda e: errs.append('gestA PAGEERR: ' + str(e)))
    await boot(pg, 'zh')

    # 1. 牛排：真實滑鼠往上滑翻面 + 水平拖曳傾斜淋奶油 + 按鈕仍可用
    st = await enter_dish(pg, 'steak', 'battle')
    s = st['ui']['stage']
    cx, cy = s[0] + s[2] / 2, s[1] + s[3] / 2
    await pg.mouse.move(cx, cy + 90); await pg.mouse.down()
    for i in range(1, 11):
        await pg.mouse.move(cx, cy + 90 - i * 18)
        await pg.wait_for_timeout(15)
    await pg.mouse.up()
    await pg.wait_for_timeout(150)
    st = await pg.evaluate('__ch.state()')
    chk(st.get('s_flips') == 1 and st['v23']['gest_last'] == 'flip:flip' and st['v23']['cam'] > 0.0,
        f'手勢上滑翻面+鏡頭晃動 (flips={st.get("s_flips")} last={st["v23"]["gest_last"]} cam={st["v23"]["cam"]:.2f})')

    # 傾斜淋奶油（水平拖曳）
    await pg.mouse.move(cx - 120, cy); await pg.mouse.down()
    for i in range(1, 11):
        await pg.mouse.move(cx - 120 + i * 24, cy)
        await pg.wait_for_timeout(15)
    await pg.mouse.up()
    await pg.wait_for_timeout(150)
    st = await pg.evaluate('__ch.state()')
    chk(st.get('s_butter') is True and st['v23']['gest_last'] == 'tilt:butter',
        f'手勢傾斜淋油 (butter={st.get("s_butter")} last={st["v23"]["gest_last"]})')

    # 按鈕照常可用
    await pg.evaluate("__ch.press('flip')")
    st = await pg.evaluate('__ch.state()')
    chk(st.get('s_flips') == 2, f'原翻面按鈕照常可用 (flips={st.get("s_flips")})')

    # 2. 鮭魚：deviceorientation 傾斜感應淋奶油
    st = await enter_dish(pg, 'salmon', 'battle')
    await pg.evaluate("__ch.press('oil'); __ch.press('salmon_in')")
    await pg.wait_for_timeout(200)
    await pg.evaluate("window.__chGest.tilt = 35")
    await pg.wait_for_timeout(300)
    st = await pg.evaluate('__ch.state()')
    chk(st.get('s_butter') is True and st['v23']['gest_last'] == 'tilt:baste',
        f'陀螺儀傾斜淋奶油 (butter={st.get("s_butter")} last={st["v23"]["gest_last"]})')

    # 3. 滑嫩炒蛋：畫圈翻炒
    st = await enter_dish(pg, 'scramble', 'battle')
    await pg.evaluate("__ch.press('oil'); __ch.press('scramble_in')")
    await pg.wait_for_timeout(200)
    s = st['ui']['stage']; cx, cy = s[0] + s[2] / 2, s[1] + s[3] / 2
    pts = [[cx + math.cos(i / 16 * math.tau) * 80, cy + math.sin(i / 16 * math.tau) * 80] for i in range(18)]
    await pg.evaluate("__ch.gesture('circle', %s, 0)" % json.dumps(pts))
    st = await pg.evaluate('__ch.state()')
    chk(st.get('s_stirs', 0) >= 1 and st['v23']['gest_last'] == 'circle:stir',
        f'手勢畫圈翻炒 (stirs={st.get("s_stirs")} last={st["v23"]["gest_last"]})')

    # 4. 蔥油餅：按住壓煎
    st = await enter_dish(pg, 'scallion', 'battle')
    await pg.evaluate("__ch.press('oil'); __ch.press('dough_in')")
    await pg.wait_for_timeout(200)
    s = st['ui']['stage']; cx, cy = s[0] + s[2] / 2, s[1] + s[3] / 2
    await pg.evaluate("__ch.gesture('hold', %s, 0.7)" % json.dumps([[cx, cy], [cx + 2, cy + 1]]))
    st = await pg.evaluate('__ch.state()')
    chk(st.get('s_press_a', 0) >= 1 and st['v23']['gest_last'] == 'hold:press',
        f'手勢按住壓煎 (press_a={st.get("s_press_a")} last={st["v23"]["gest_last"]})')

    # 5. 不匹配的手勢（荷包蛋上滑）不誤觸
    st = await enter_dish(pg, 'egg', 'battle')
    s = st['ui']['stage']; cx, cy = s[0] + s[2] / 2, s[1] + s[3] / 2
    await pg.evaluate("__ch.gesture('flip', %s, 0)" % json.dumps([[cx, cy + 80], [cx, cy - 80]]))
    st = await pg.evaluate('__ch.state()')
    chk(st['v23']['gest_last'] == 'flip:none' and not st.get('s_food'),
        f'無手勢料理不誤觸 (last={st["v23"]["gest_last"]})')

    vib_log = await pg.evaluate('window.__vibLog')
    chk(len(vib_log) >= 4, f'Android 震動有呼叫 ({len(vib_log)} 次: {vib_log[:5]})')
    await ctx.close()

    # (B) 不支援 navigator.vibrate（模擬 iOS / 桌機）不能報錯
    ctx2 = await br.new_context(viewport={'width': 375, 'height': 667})
    await ctx2.add_init_script("""
      Object.defineProperty(navigator, 'vibrate', { configurable: true, value: undefined });
    """)
    pg2 = await ctx2.new_page()
    pg2.on('console', lambda m: errs.append('gestNoVib: ' + m.text) if m.type == 'error' else None)
    pg2.on('pageerror', lambda e: errs.append('gestNoVib PAGEERR: ' + str(e)))
    await boot(pg2, 'zh')
    st = await enter_dish(pg2, 'steak', 'battle')
    s = st['ui']['stage']; cx, cy = s[0] + s[2] / 2, s[1] + s[3] / 2
    await pg2.evaluate("__ch.gesture('flip', %s, 0)" % json.dumps([[cx, cy + 70], [cx, cy - 70]]))
    st = await pg2.evaluate('__ch.state()')
    chk(st.get('s_flips') == 1 and st['v23']['vib_supported'] is False,
        f'無震動裝置靜默相容 (flips={st.get("s_flips")} vib_supported={st["v23"]["vib_supported"]})')
    await ctx2.close()

async def test_audio_and_sfx(br, errs):
    ctx = await br.new_context(viewport={'width': 1280, 'height': 720})
    pg = await ctx.new_page()
    pg.on('console', lambda m: errs.append('aud: ' + m.text) if m.type == 'error' else None)
    pg.on('pageerror', lambda e: errs.append('aud PAGEERR: ' + str(e)))
    await boot(pg, 'zh')
    await pg.mouse.click(640, 3)  # 解鎖 Web Audio
    await pg.wait_for_timeout(300)
    await enter_dish(pg, 'steak', 'battle')
    # 小火滋滋聲
    await pg.evaluate("__ch.press('heat1')")
    await pg.evaluate('__ch.step(8)')
    await pg.wait_for_timeout(600)
    st_lo = await pg.evaluate('__ch.state()')
    # 大火滋滋聲（比小火響）
    await pg.evaluate("__ch.press('heat4')")
    await pg.evaluate('__ch.step(7)')
    await pg.wait_for_timeout(600)
    st_hi = await pg.evaluate('__ch.state()')
    chk(st_hi['sizzle_db'] > st_lo['sizzle_db'] + 6.0,
        f'火越大滋滋聲越響 (lo={st_lo["sizzle_db"]:.1f}dB hi={st_hi["sizzle_db"]:.1f}dB)')
    # 快燒焦換成警示聲
    await pg.evaluate('__ch.step(18)')
    await pg.wait_for_timeout(800)
    st_burn = await pg.evaluate('__ch.state()')
    chk(st_burn['v23']['burn_mix'] > 0.35 and st_burn['v23']['burn_db'] > -22.0 and st_burn['sizzle_db'] < st_hi['sizzle_db'] - 3.0,
        f'快燒焦切換警示聲 (burn_mix={st_burn["v23"]["burn_mix"]:.2f} burn_db={st_burn["v23"]["burn_db"]:.1f} sizzle_db={st_burn["sizzle_db"]:.1f})')
    # 關音效：背景音樂與環境音不可靜音
    await pg.evaluate("__ch.press('mute')")
    await pg.wait_for_timeout(200)
    st_m = await pg.evaluate('__ch.state()')
    chk(st_m['muted'] is True and st_m['sfx_bus_mute'] is True and st_m['music_bus_mute'] is False
        and st_m['bgm_playing'] is True and st_m['v23']['ambient_muted'] is False,
        f'關音效保留音樂與環境音 (sfx_mute={st_m["sfx_bus_mute"]} music_mute={st_m["music_bus_mute"]} bgm={st_m["bgm_playing"]} amb_mute={st_m["v23"]["ambient_muted"]})')
    # 還原音效開，關音樂：音效不可靜音
    await pg.evaluate("__ch.press('mute'); __ch.press('music')")
    await pg.wait_for_timeout(200)
    st_mo = await pg.evaluate('__ch.state()')
    chk(st_mo['muted'] is False and st_mo['sfx_bus_mute'] is False and st_mo['music_bus_mute'] is True and st_mo['v23']['ambient_muted'] is True,
        f'關音樂保留音效 (sfx_mute={st_mo["sfx_bus_mute"]} music_mute={st_mo["music_bus_mute"]})')
    await ctx.close()

async def test_migration_v23(br, errs):
    v22_save = {
        "version": 1, "audio_pref_v2": True, "order_v22": True,
        "persona": "gentle", "volume": 0.8, "muted": False, "music_off": False,
        "mode": "battle", "lang": "en", "last_dish_id": "tofu",
        "best": {"egg_battle": "S", "greens_battle": "S", "tofu_battle": "S", "steak_battle": "S", "salmon_battle": "S", "brulee_tutorial": "S"},
        "pan": "copper", "wok_clears": 5, "finale_seen": False,
        "keep_hidden_v22": True, "notice_seen": "2026.12.28-2",
        "ta": {"steak": {"time": 48.5, "score": 1620}}, "save_rev": 9
    }
    ctx = await br.new_context(viewport={'width': 1280, 'height': 720})
    pg = await ctx.new_page()
    pg.on('console', lambda m: errs.append('mig: ' + m.text) if m.type == 'error' else None)
    pg.on('pageerror', lambda e: errs.append('mig PAGEERR: ' + str(e)))
    await pg.goto(URL + '?nc=seed')
    await pg.evaluate("(t) => { localStorage.setItem('chefs_heat_save', t); }", json.dumps(v22_save))
    await pg.goto(URL + '?nc=%d' % int(time.time() * 1000))
    await pg.wait_for_function('window.__ch !== undefined', timeout=120000)
    try:
        await pg.wait_for_function("() => window.__ch && window.__ch.state().screen === 'title' && window.__ch.state().notice_open === true", timeout=30000)
    except Exception:
        pass  # 下方檢查會記錄實際狀態
    st = await pg.evaluate('__ch.state()')
    chk(st['v23']['save_v23'] is True, f'v2.3 遷移標記寫入 ({st["v23"]["save_v23"]})')
    chk(st['best'] == v22_save['best'], f'v2.2 成績保留 ({st["best"]})')
    chk(st['stars'] == 18, f'v2.2 星星保留 ({st["stars"]})')
    chk(st['pan'] == 'copper' and st['wok_clears'] == 5, f'v2.2 鍋具與養鍋保留 ({st["pan"]}, {st["wok_clears"]})')
    chk(st['lang'] == 'en' and st['hidden'] is True, f'v2.2 語言與隱藏解鎖保留 ({st["lang"]}, {st["hidden"]})')
    chk(st['ta'] == v22_save['ta'], f'v2.2 限時紀錄保留 ({st["ta"]})')
    chk(st['notice_open'] is True and st['notice_version'] == '2027.01.02-1',
        f'舊玩家自動跳出 v2.4 公告 (open={st["notice_open"]} ver={st["notice_version"]})')
    await ctx.close()

async def test_multi_size_shots(br, errs):
    sizes = [('desk', 1280, 720, 1), ('cover', 344, 882, 2), ('se', 375, 667, 2), ('fold', 768, 900, 1)]
    for sname, w, h, dpr in sizes:
        for lang in ('zh', 'en'):
            ctx = await br.new_context(viewport={'width': w, 'height': h}, device_scale_factor=dpr)
            pg = await ctx.new_page()
            pg.on('console', lambda m: errs.append(f'shot_{sname}_{lang}: ' + m.text) if m.type == 'error' else None)
            pg.on('pageerror', lambda e: errs.append(f'shot_{sname}_{lang} PAGEERR: ' + str(e)))
            await boot(pg, lang, close_notice=True)
            await enter_dish(pg, 'steak', 'battle')
            await pg.evaluate("__ch.press('heat4'); __ch.step(10)")
            await pg.wait_for_timeout(350)
            await pg.screenshot(path=f'{OUT}/play_{sname}_{lang}_sear.png')
            await pg.evaluate("__ch.step(12)")
            await pg.wait_for_timeout(350)
            await pg.screenshot(path=f'{OUT}/play_{sname}_{lang}_smoke.png')
            await ctx.close()

async def main():
    errs = []
    async with async_playwright() as p:
        br = await p.chromium.launch(executable_path='/usr/bin/google-chrome', headless=True,
                                     args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        await test_15_dishes_visuals(br, errs)
        await test_gestures_and_vibration(br, errs)
        await test_audio_and_sfx(br, errs)
        await test_migration_v23(br, errs)
        await test_multi_size_shots(br, errs)
        await br.close()
    chk(len(errs) == 0, f'console/pageerror ({len(errs)})' + ('' if not errs else ' -> ' + '; '.join(errs[:5])))
    print(f'SUMMARY: {len(fails)} fails', flush=True)
    sys.exit(1 if fails else 0)

if __name__ == '__main__':
    asyncio.run(main())
