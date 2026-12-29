#!/usr/bin/env python3
"""v2.0 QA：python3 tests/qa_v2.py URL OUT [logic|尺寸,...]
logic＝解鎖門檻／鍋具／養鍋／限時／舊檔遷移／重整保留；尺寸＝各畫面截圖＋按鍵出界與重疊檢查＋英文缺漏。"""
import asyncio, sys, time, json, os
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from qa_tutorial import play, ORDER
URL = sys.argv[1]; OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
SIZES = {'desk': (1280, 800, 1, False), 'fhd': (1920, 1080, 1, False), 'fold': (884, 1104, 1, True), 'cover': (344, 882, 2, True), 'se': (375, 667, 2, True), 'iphone': (390, 844, 2, True)}
MAIN = ORDER[:-1]
OLD_MAIN = ['egg','scramble','greens','steak','salmon','gyoza','shrimp','chicken','teriyaki','sanbei']
FAILS = []
def check(c, m):
    if not c: FAILS.append(m); print('FAIL', m)
def best(n_s, extra=None):
    # 依序給主線料理 S（3★）直到湊滿指定星數
    d = {}
    left = n_s
    for k in MAIN:
        if left <= 0: break
        g = 'S' if left >= 3 else ('A' if left == 2 else 'B')
        d[k + '_battle'] = g; left -= min(3, left)
    d.update(extra or {})
    return d
async def boot(b, name):
    w, h, dpr, mob = SIZES[name]
    ctx = await b.new_context(viewport={'width': w, 'height': h}, has_touch=mob, is_mobile=mob, device_scale_factor=dpr)
    pg = await ctx.new_page(); errs = []
    pg.on('console', lambda m: errs.append(m.text) if m.type == 'error' else None)
    pg.on('pageerror', lambda e: errs.append(str(e)))
    await load(pg)
    return ctx, pg, errs
async def load(pg):
    await pg.goto(URL + '?nc=%d' % time.time()); await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
    await pg.wait_for_timeout(1800)
E = lambda pg, s: pg.evaluate(s)
async def press(pg, i): await E(pg, f"__ch.press('{i}')")
async def qa(pg, o): await E(pg, '__ch.qa(%s)' % json.dumps(o))
async def state(pg): await pg.wait_for_timeout(60); return await E(pg, '__ch.state()')
def layout(st, buttons, tag):
    W, H = st['vw'], st['vh']
    bs = [x for x in buttons]
    for x in bs:
        check(x['x'] >= -1 and x['y'] >= -1 and x['x'] + x['w'] <= W + 1 and x['y'] + x['h'] <= H + 1, f"{tag} 出界 {x['id']} {x}")
    for i, a in enumerate(bs):
        for c in bs[i + 1:]:
            ox = min(a['x'] + a['w'], c['x'] + c['w']) - max(a['x'], c['x']); oy = min(a['y'] + a['h'], c['y'] + c['h']) - max(a['y'], c['y'])
            check(not (ox > 3 and oy > 3), f"{tag} 重疊 {a['id']} × {c['id']} ({ox:.0f},{oy:.0f})")

async def logic(b):
    ctx, pg, errs = await boot(b, 'desk')
    st = await state(pg)
    check(st['stars'] == 0 and st['pan'] == 'cast_iron' and not st['hidden'], '初始狀態')
    # 門檻：鍋具與隱藏料理
    for stars, unlocked, hid in [(5, [], False), (6, ['iron_wok'], False), (11, ['iron_wok'], False), (12, ['iron_wok', 'stainless'], False), (18, ['iron_wok', 'stainless', 'copper'], False), (19, ['iron_wok', 'stainless', 'copper'], False), (20, ['iron_wok', 'stainless', 'copper'], True), (24, ['iron_wok', 'stainless', 'copper', 'gold'], True)]:
        await qa(pg, {'best': best(stars), 'pan': 'cast_iron'})
        got = []
        for p in ['iron_wok', 'stainless', 'copper', 'gold']:
            await qa(pg, {'pan': 'cast_iron'}); await press(pg, 'pan_' + p); s2 = await state(pg)
            if s2['pan'] == p: got.append(p)
        s2 = await state(pg)
        check(s2['stars'] == stars and got == unlocked and s2['hidden'] == hid, f'{stars}★ 解鎖 {got} hidden={s2["hidden"]}')
    # 10 道全通關（各 B，共 14★）→ 黃金鍋與隱藏料理解鎖
    await qa(pg, {'best': {k + '_tutorial': 'B' for k in MAIN}, 'pan': 'gold', 'finale_seen': True})
    st = await state(pg)
    check(st['stars'] == 14 and st['pan'] == 'gold' and st['hidden'], f'全通關解鎖 {st["stars"]} {st["pan"]} {st["hidden"]}')
    # 重整保留：鍋具、語言、紀錄
    await qa(pg, {'best': best(24), 'pan': 'copper', 'lang': 'en', 'wok_clears': 5})
    await pg.wait_for_timeout(2500); await load(pg); st = await state(pg)
    check(st['pan'] == 'copper' and st['lang'] == 'en' and st['stars'] == 24 and st['wok_clears'] == 5, f'重整保留 {st["pan"]} {st["lang"]} {st["stars"]} {st["wok_clears"]}')
    await press(pg, 'lang'); st = await state(pg); check(st['lang'] == 'zh', '語言切回中文')
    # 養鍋：0→3→8 自動進化＋結算慶祝
    await qa(pg, {'best': best(9), 'pan': 'iron_wok', 'wok_clears': 0, 'finale_seen': True})
    seen = []
    for n in range(1, 9):
        ok = await play(pg, 'egg') if n in (1,) else await play(pg, 'egg')
        st = await state(pg)
        seen.append((st['wok_clears'], [k for k in st['result']['celebrate'] if k.startswith('wok')]))
        if n in (1, 3, 8):
            await pg.wait_for_timeout(1800); await pg.screenshot(path=f'{OUT}/desk_wok_result_{n}.png')
            await press(pg, 'back'); await press(pg, 'dish0'); await press(pg, 'heat2'); await press(pg, 'oil'); await E(pg, '__ch.step(9)'); await press(pg, 'egg_in'); await E(pg, '__ch.step(3)')
            st = await state(pg)
            check(st['pan_tex'] == 'pan_iron%d' % (1 if n < 3 else 2 if n < 8 else 3), f'黑鐵鍋第 {n} 道貼圖 {st["pan_tex"]}')
            await pg.wait_for_timeout(900); await pg.screenshot(path=f'{OUT}/desk_wok_stage_{n}.png')
    check([s[0] for s in seen] == list(range(1, 9)), f'wok_clears 累計 {seen}')
    check(seen[2][1] == ['wok2'] and seen[7][1] == ['wok3'], f'養鍋進階提示 {seen}')
    await pg.wait_for_timeout(2000); await load(pg); st = await state(pg)
    check(st['wok_clears'] == 8 and st['pan'] == 'iron_wok', '養鍋重整保留')
    # 新鍋具解鎖提示
    await qa(pg, {'best': best(3), 'pan': 'cast_iron', 'wok_clears': 0})
    await play(pg, 'scramble'); st = await state(pg)
    check(st['result']['celebrate'] == ['iron_wok'], f'6★ 解鎖提示 {st["result"]["celebrate"]}')
    await pg.wait_for_timeout(2200); await pg.screenshot(path=f'{OUT}/desk_unlock_toast.png')
    await qa(pg, {'best': best(18)}); await play(pg, 'salmon'); st = await state(pg)
    check(set(st['result']['celebrate']) == {'hidden'}, f'隱藏料理解鎖提示 {st["result"]["celebrate"]}')
    await pg.wait_for_timeout(2200); await pg.screenshot(path=f'{OUT}/desk_hidden_toast.png')
    # 實戰鍋具渲染
    await qa(pg, {'best': best(27), 'finale_seen': True})
    for pan, dn in [('copper', 'shrimp'), ('gold', 'pork_belly'), ('stainless', 'salmon'), ('iron_wok', 'sanbei')]:
        dish = ORDER.index(dn)
        await qa(pg, {'pan': pan, 'wok_clears': 8}); await press(pg, 'back'); await press(pg, 'mode_tutorial'); await press(pg, f'dish{dish}')
        for i in range(60):
            st = await state(pg)
            from qa_tutorial import decide
            a = decide(ORDER[dish], st)
            if a == 'serve' or (st.get('s_step', 0) >= 3 and ORDER[dish] != 'salmon') or (ORDER[dish] == 'salmon' and st.get('s_flips', 0) >= 1): break
            if a: await press(pg, a)
            await E(pg, '__ch.step(0.7)')
        await E(pg, '__ch.step(2.5)'); await pg.wait_for_timeout(1000)
        await pg.screenshot(path=f'{OUT}/desk_pan_{pan}.png')
    # 限時挑戰
    await qa(pg, {'best': {}, 'ta': {}, 'pan': 'cast_iron'}); await press(pg, 'back'); await press(pg, 'mode_timeattack'); await press(pg, 'dish0')
    st = await state(pg); check(st['mode'] == 'timeattack' and 50 < st['ta_left'] <= 55, f'限時倒數 {st["ta_left"]}')
    await press(pg, 'heat2'); await press(pg, 'oil'); await E(pg, '__ch.step(9)'); await pg.wait_for_timeout(300); await press(pg, 'egg_in')
    for i in range(60):
        st = await state(pg)
        if st['golden'] == 'serve': break
        await E(pg, '__ch.step(0.5)')
    await pg.screenshot(path=f'{OUT}/desk_ta_hud.png')
    await press(pg, 'serve'); st = await state(pg); r = st['result']
    check(r.get('grade') == 'S' and r.get('ta_score', 0) > 1000 and r.get('ta_new'), f'限時得分 {r}')
    check(st['ta'].get('egg', {}).get('score') == r.get('ta_score'), '限時紀錄寫入')
    await pg.wait_for_timeout(2000); await pg.screenshot(path=f'{OUT}/desk_ta_result.png')
    await press(pg, 'back'); await press(pg, 'dish0'); await E(pg, '__ch.ta(8)'); await pg.wait_for_timeout(500); await pg.screenshot(path=f'{OUT}/desk_ta_warn.png')
    await E(pg, '__ch.step(12)'); st = await state(pg)
    check(st['screen'] == 'result' and st['result']['grade'] == '失敗' and st['result']['timeup'] and '時間到' in st['result']['reasons'][0], f'超時 {st.get("result")}')
    await pg.wait_for_timeout(1500); await pg.screenshot(path=f'{OUT}/desk_ta_timeup.png')
    await pg.wait_for_timeout(1500); await load(pg); st = await state(pg)
    check(st['ta'].get('egg', {}).get('score', 0) > 1000, '限時紀錄重整保留')
    # 舊存檔：舊 10 道已全通關、新菜未玩 → 結局資格保留
    await qa(pg, {'best': {k + '_battle': 'B' for k in OLD_MAIN}, 'finale_seen': True, 'pan': 'gold', 'order_v22': True})
    st = await state(pg)
    check(st['hidden'] and st['pan'] == 'gold', f'舊版全通關解鎖保留 hidden={st["hidden"]} pan={st["pan"]}')
    await press(pg, 'back'); await press(pg, 'finale_replay'); st = await state(pg)
    check(st['screen'] == 'finale', '舊版全通關仍可看通關回顧')
    await press(pg, 'finale_skip'); await press(pg, 'finale_done')
    # 新玩家：只完成舊 10 道但未全通關舊版？ 改為：完成 13 道主線，最後一道完成後自動播放結局
    # 通關過場：主線 14 道完成後自動播放、可略過、不重播、回顧鍵
    await qa(pg, {'best': {k + '_battle': 'A' for k in MAIN if k != 'egg'}, 'finale_seen': False, 'mode': 'tutorial'})
    await play(pg, 'egg'); await pg.wait_for_timeout(6500); st = await state(pg)
    check(st['screen'] == 'finale' and st['finale_seen'], f'通關自動播放 {st["screen"]}')
    await press(pg, 'finale_skip'); await pg.wait_for_timeout(500); await press(pg, 'finale_done'); st = await state(pg)
    check(st['screen'] == 'title', '略過後回主選單')
    await play(pg, 'egg'); await pg.wait_for_timeout(6500); st = await state(pg); check(st['screen'] == 'result', '已看過不再強制重播')
    await press(pg, 'back'); await press(pg, 'finale_replay'); st = await state(pg); check(st['screen'] == 'finale', '通關回顧鍵')
    check(not errs, f'logic console errors {errs[:5]}')
    await ctx.close()

async def sizes(b, name):
    ctx, pg, errs = await boot(b, name)
    # 新玩家會自動跳出公告欄；先關閉，才能檢查底下選單的按鍵配置（公告欄本身由 qa_v21 檢查）
    # 公告欄在遊戲就緒後約 3～4 秒才自動跳出（低幀率時更晚），要等它出現再關閉，否則之後才跳出會蓋住選單
    for _ in range(40):
        if (await state(pg)).get('notice_open'): break
        await pg.wait_for_timeout(250)
    check((await state(pg)).get('notice_open'), f'{name} 新玩家公告欄自動跳出')
    if (await state(pg)).get('notice_open'):
        await press(pg, 'notice_close'); await pg.wait_for_timeout(500)
    check(not (await state(pg)).get('notice_open'), f'{name} 公告欄可關閉')
    missing = set()
    async def shot(tag, wait=800, lay=True):
        await pg.wait_for_timeout(wait)
        st = await state(pg)
        if lay: layout(st, await E(pg, '__ch.buttons()'), f'{name} {tag}')
        missing.update(st.get('i18n_missing', []))
        await pg.screenshot(path=f'{OUT}/{name}_{tag}.png')
        return st
    await press(pg, 'mode_battle')
    for t in range(4):
        await press(pg, f'tab{t}'); await shot(f'tab{t+1}_locked')
    await press(pg, 'pans'); await shot('pans_locked'); await press(pg, 'pan_close')
    await qa(pg, {'best': best(27), 'wok_clears': 4, 'pan': 'iron_wok', 'finale_seen': True})
    await press(pg, 'tab3'); await shot('tab4_unlocked')
    await press(pg, 'pans'); await shot('pans_unlocked'); await press(pg, 'pan_close')
    for lang in ['en', 'zh']:
        await qa(pg, {'lang': lang})
        if lang == 'en':
            for t in range(3):
                await press(pg, f'tab{t}'); await shot(f'en_tab{t+1}')
            await press(pg, 'pans'); await shot('en_pans'); await press(pg, 'pan_close')
        await qa(pg, {'pan': 'copper' if lang == 'en' else 'gold'})
        dishes = [6, 8, 10] if lang == 'en' else [4, 5, 6, 8, 9, 10]
        for d in dishes:
            md = 'mode_timeattack' if (d == 8 and lang == 'en') else 'mode_tutorial'
            await press(pg, 'back'); await press(pg, md); await press(pg, f'dish{d}')
            from qa_tutorial import decide
            shotted = False
            for i in range(400):
                st = await state(pg)
                if st['screen'] != 'play': break
                if md != 'mode_tutorial':
                    st = dict(st); 
                a = decide(ORDER[d], st) if md == 'mode_tutorial' else (st['golden'] or None)
                if md != 'mode_tutorial' and i > 6: break
                if not shotted and st.get('golden') and st.get('s_food') and st['golden'] in ('serve', 'teriyaki', 'butter_toss', 'herbs', 'three_cup', 'water', 'flip', 'baste'):
                    await shot(f'{lang}_cook_{ORDER[d]}', 500); shotted = True
                if a: await press(pg, a)
                await E(pg, '__ch.step(0.6)')
            if md != 'mode_tutorial':
                await press(pg, 'heat3'); await E(pg, '__ch.step(8)'); await press(pg, 'thigh_in'); await E(pg, '__ch.step(6)')
                await shot(f'{lang}_ta_{ORDER[d]}', 600); continue
            if not shotted: await shot(f'{lang}_cook_{ORDER[d]}', 300)
            st = await state(pg)
            if st['screen'] == 'result':
                await shot(f'{lang}_result_{ORDER[d]}', 2200)
        for k, t in enumerate([2.6, 7.5, 12.6, 22.0, 29.0, 33.9]):
            if lang == 'en' and k in (1, 3): continue
            await E(pg, f'__ch.finale({t})'); await shot(f'{lang}_finale_{["1a", "1c", "2", "3", "4", "end"][k]}', 900)
        await press(pg, 'finale_done'); await press(pg, 'tab0'); await shot(f'{lang}_menu_replay')
    check(not missing, f'{name} 英文缺漏 {list(missing)[:20]}')
    check(not errs, f'{name} console errors {errs[:5]}')
    st = await state(pg); print(name, 'fps', st['fps'])
    await ctx.close()

async def main():
    which = sys.argv[3].split(',') if len(sys.argv) > 3 else ['logic'] + list(SIZES)
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', headless=True, args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        for w in which:
            if w == 'logic': await logic(b)
            else: await sizes(b, w)
            print('done', w, 'fails so far', len(FAILS), flush=True)
        await b.close()
    print('TOTAL FAILS', len(FAILS))
    sys.exit(1 if FAILS else 0)
asyncio.run(main())
