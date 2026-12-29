#!/usr/bin/env python3
"""v2.2 新 4 道菜：照教學提示（thint）操作，教學／實戰／限時挑戰都要能完成並拿 S；另測錯誤操作不會拿 S。
用法：qa_new_dishes.py URL"""
import asyncio, sys, time, json
from playwright.async_api import async_playwright
URL = sys.argv[1]
NEW = ['tofu', 'scallion', 'ribs', 'brulee']

async def idx(pg, d):
    ids = (await pg.evaluate('__ch.state()'))['dish_ids']
    return ids.index(d)

async def start(pg, d, mode):
    await pg.evaluate("__ch.press('back')")
    await pg.evaluate(f"__ch.press('mode_{mode}')")
    await pg.evaluate(f"__ch.press('dish{await idx(pg, d)}')")
    await pg.wait_for_timeout(200)
    for _ in range(40):
        st = await pg.evaluate('__ch.state()')
        if st['screen'] == 'play' and st.get('dish_id') == d:
            return
        await pg.wait_for_timeout(250)

def decide(d, st, mode):
    h = st.get('thint', '') if mode != 'tutorial' else st.get('hint', '')
    heat = st.get('s_heat', 0)
    g = st.get('golden', '')
    def H(n): return None if heat == n else f'heat{n}'
    has = lambda *k: any(x in h for x in k)
    if mode != 'tutorial':
        # 實戰／限時：依黃金提示與狀態操作
        if d == 'brulee':
            s = st.get('s_stage', 0)
            if s == 0: return 'custard'
            if s == 1: return H(1) or 'bake'
            if s == 2:
                if st.get('s_set', 0) >= 0.95:
                    return H(0) or 'chill'
                if st.get('s_pan', 0) > 132: return H(0)
                return H(1)
            if s == 4: return H(0)
            if s == 5: return 'sugar'
            if s == 6: return 'torch'
            if s == 7:
                return 'serve' if st.get('s_caramel', 0) >= 0.9 else ('torch' if st.get('golden') == 'torch' or True else None)
        if g: return g
        if d == 'tofu':
            if not st.get('s_dried'): return 'pat'
            if not st.get('s_oil'): return 'oil'
            if not st.get('s_food'):
                if heat != 3: return 'heat3'
                return 'tofu_in' if st.get('s_pan', 0) >= 140 else None
            return H(3)
        if d == 'scallion':
            if not st.get('s_oil'): return 'oil'
            if not st.get('s_food'):
                if heat != 3: return 'heat3'
                return 'dough_in' if st.get('s_pan', 0) >= 130 else None
            return H(3)
        if d == 'ribs':
            if not st.get('s_food'):
                if heat != 3: return 'heat3'
                return 'ribs_in' if st.get('s_pan', 0) >= 160 else None
            return H(3) if not st.get('s_sauced') else H(2)
        return None
    # 教學：照提示
    if d == 'tofu':
        if has('擦乾豆腐」'): return 'pat'
        if has('按「倒油」'): return 'oil'
        if has('開「中火」預熱'): return H(3)
        if has('按「下豆腐」'): return 'tofu_in'
        if has('按「翻面」'): return 'flip'
        if has('按「起鍋」'): return 'serve'
        if has('轉「中小火」'): return H(2)
    if d == 'scallion':
        if has('按「倒油」'): return 'oil'
        if has('開「中火」預熱'): return H(3)
        if has('按「下麵餅」'): return 'dough_in'
        if has('按「壓平」'): return 'press'
        if has('按「翻面」'): return 'flip'
        if has('按「起鍋」'): return 'serve'
        if has('轉「中小火」'): return H(2)
    if d == 'ribs':
        if has('開「中火」預熱'): return H(3)
        if has('按「下排骨」'): return 'ribs_in'
        if has('按「翻動排骨」'): return 'turn'
        if has('按「倒糖醋醬」'): return 'sauce'
        if has('轉「中小火」'): return H(2)
        if has('按「翻炒裹醬」'): return 'coat'
        if has('按「起鍋」'): return 'serve'
    if d == 'brulee':
        if has('按「倒蛋奶液」'): return 'custard'
        if has('開「小火」'): return H(1)
        if has('按「隔水烘烤」'): return 'bake'
        if has('轉「小火」或「關火」'): return H(1)
        if has('先按「關火」'): return H(0)
        if has('按「冷藏定型」'): return 'chill'
        if has('保持「關火」'): return H(0)
        if has('按「撒糖」'): return 'sugar'
        if has('按「炙燒」') or has('繼續按「炙燒」'): return 'torch'
        if has('按「上桌」'): return 'serve'
    return None

async def play(pg, d, mode, bad=None):
    await start(pg, d, mode)
    trace = []
    last_torch = -9
    for i in range(500):
        st = await pg.evaluate('__ch.state()')
        if st['screen'] != 'play': break
        h = st.get('hint') or st.get('thint')
        if not trace or trace[-1][0] != h: trace.append((h, round(i * 0.5, 1)))
        if bad == 'early_serve' and i == 6:
            a = 'serve'
        elif bad == 'skip' and d == 'tofu' and not st.get('s_food') and st.get('s_oil'):
            a = 'tofu_in'
        else:
            a = decide(d, st, mode)
        if a == 'torch' and i - last_torch < 2:
            a = None
        if a:
            if a == 'torch': last_torch = i
            await pg.evaluate(f"__ch.press('{a}')")
        await pg.evaluate('__ch.step(0.5)')
        await pg.wait_for_timeout(10)
    await pg.wait_for_timeout(300)
    st = await pg.evaluate('__ch.state()')
    r = st.get('result') or {}
    return st['screen'], r.get('grade'), r.get('reasons'), trace

async def main():
    fails = 0
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', headless=True, args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        pg = await b.new_page(viewport={'width': 1280, 'height': 800}); errs = []
        pg.on('console', lambda m: errs.append(m.text) if m.type == 'error' else None)
        pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(URL + '?nc=%d' % time.time()); await pg.wait_for_function('window.__ch !== undefined', timeout=120000)
        await pg.wait_for_timeout(1500)
        await pg.evaluate("__ch.qa({best: {}, notice_seen: '2026.12.28-2'})")
        for mode in ['tutorial', 'battle', 'timeattack']:
            for d in NEW:
                scr, gr, rs, tr = await play(pg, d, mode)
                ok = gr == 'S'
                fails += 0 if ok else 1
                print(f"{'ok ' if ok else 'FAIL'} {mode} {d}: {scr} {gr} {rs}")
                if not ok:
                    for t in tr[-12:]: print('     ', t)
        for d, bad in [('tofu', 'skip'), ('scallion', 'early_serve'), ('ribs', 'early_serve'), ('brulee', 'early_serve')]:
            scr, gr, rs, tr = await play(pg, d, 'tutorial', bad)
            ok = gr != 'S'
            fails += 0 if ok else 1
            print(f"{'ok ' if ok else 'FAIL'} bad-{bad} {d}: {gr} {rs}")
        print('console errors', len(errs), errs[:5])
        await b.close()
    print('NEW DISHES fails', fails)
    sys.exit(0 if fails == 0 and not errs else 1)
asyncio.run(main())
