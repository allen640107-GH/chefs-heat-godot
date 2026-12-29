#!/usr/bin/env python3
"""照著教學提示玩全部 15 道：讀提示、按提示叫你按的鍵，必須全部拿 S。用法：qa_tutorial.py URL [dish_ids]"""
import asyncio, sys, time, re, json
from playwright.async_api import async_playwright
URL = sys.argv[1]
ORDER = ['egg','greens','scramble','tofu','shrimp','scallion','salmon','gyoza','teriyaki','steak','chicken','ribs','sanbei','brulee','pork_belly']  # v2.2 依難度排序，共 15 道
HEATS = {'關火':0,'小火':1,'中小火':2,'中火':3,'大火':4}
ACT = {'爆香蒜末':'garlic','下大蝦':'shrimp_in','奶油翻炒':'butter_toss','下雞腿排':'thigh_in','翻面':'flip','倒照燒醬':'teriyaki','麻油爆薑':'ginger','下雞塊':'chicken_pieces','下三杯醬':'three_cup','九層塔嗆香':'basil','皮朝下入鍋':'pork_in','翻煎四面':'flip','蒜香大火爆脆':'herbs','起鍋':'serve','倒油':'oil'}
def decide(d, st):
    h = st['hint']; heat = st.get('s_heat', 0); since = st.get('s_since_stir', 0); g = st.get('golden', '')
    def H(n): return None if heat == n else f'heat{n}'
    def has(*k): return any(x in h for x in k)
    if d == 'egg':
        if has('步驟 1'): return H(2)
        if has('倒油'): return 'oil'
        if has('太高'): return H(1)
        if has('油溫剛好'): return 'egg_in'
        if has('步驟 4'): return H(2)
        if has('起鍋'): return 'serve'
    if d == 'steak':
        if has('步驟 1', '步驟 2'): return H(4)
        if has('步驟 3'): return 'flip'
        if has('步驟 5'): return H(2) or 'butter'
        if has('步驟 6'): return H(2)
        if has('起鍋'): return 'serve'
    if d == 'scramble':
        if has('步驟 1'): return H(2)
        if has('倒油'): return 'oil'
        if has('步驟 3：按「下蛋液」'): return 'scramble_in'
        if has('步驟 5'): return 'serve'
        if has('步驟 4') and since > 2.8: return 'stir'
    if d == 'greens':
        if has('步驟 1'): return H(4)
        if has('倒油'): return 'oil' if st.get('s_pan', 0) > 120 else None
        if has('按「爆香蒜頭」'): return 'garlic'
        if has('快按「下青菜」'): return 'greens_in'
        if has('步驟 5') and since > 2.5: return 'stir'
        if has('步驟 6'): return 'serve'
    if d == 'chicken':
        if has('步驟 1'): return H(2)
        if has('步驟 2') and has('剛好'): return 'chicken_in'
        if has('步驟 3'): return H(2) or ('turn' if st.get('s_since_turn', 0) > 8 else None)
        if has('步驟 4'): return H(4)
        if has('步驟 5'): return 'serve'
    if d == 'salmon':
        if has('步驟 1'): return H(2)
        if has('按「倒油」'): return 'oil'
        if has('步驟 3：按「下鮭魚」'): return H(2) or 'salmon_in'
        if has('步驟 4'): return H(2)
        if has('步驟 5'): return 'flip'
        if has('步驟 6'): return H(2) or 'baste'
        if has('步驟 8'): return 'serve'
        if has('太大', '降溫'): return H(2)
    if d == 'gyoza':
        if has('步驟 1'): return H(3)
        if has('步驟 2'): return 'oil'
        if has('步驟 3：按「排鍋貼」'): return 'gyoza_in'
        if has('步驟 4', '步驟 6'): return H(3)
        if has('步驟 5'): return 'water'
        if has('步驟 7'): return 'uncover'
        if has('步驟 8'): return H(3)
        if has('步驟 9'): return 'serve'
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
        if has('按「冷藏定型」'): return H(0) if heat != 0 else 'chill'
        if has('按「關火」'): return H(0)
        if has('按「撒糖」'): return 'sugar'
        if has('按「炙燒」'): return 'torch'
        if has('按「上桌」'): return 'serve'
    if d in ('shrimp','teriyaki','sanbei','pork_belly'):
        # 提示裡第一個「X」：動作鍵就按；若是火力就切火力
        step = st.get('s_step', 0)
        if d == 'shrimp' and step == 0 and not st.get('s_oil') and has('倒油'): return 'oil'
        heats = [HEATS[x] for x in re.findall('「([^」]+)」', h) if x in HEATS]
        acts = [ACT[x] for x in re.findall('按「([^」]+)」', h) if x in ACT and ACT[x] != 'oil']
        if acts:
            if g == acts[0] or has('鍋溫到了', '快燒焦'): return acts[0]
            if g == '' and has('黃金', '完美'): return acts[0]
        if heats and heat != heats[-1]:
            return f'heat{heats[-1]}'
        if acts and has('黃金','完美'): return acts[0]
    return None
async def play(pg, d, log=False):
    await pg.evaluate("__ch.press('back')"); await pg.evaluate("__ch.press('mode_tutorial')"); await pg.evaluate(f"__ch.press('dish{ORDER.index(d)}')")
    await pg.wait_for_timeout(150)
    trace = []; st = {}
    for i in range(400):
        st = await pg.evaluate('__ch.state()')
        if st['screen'] != 'play': break
        if not trace or trace[-1][0] != st['hint']: trace.append((st['hint'], round(i * 0.5, 1), st.get('s_pan')))
        a = decide(d, st)
        if a: await pg.evaluate(f"__ch.press('{a}')")
        await pg.evaluate('__ch.step(0.5)')
        await pg.wait_for_timeout(15)
    await pg.wait_for_timeout(200)
    st = await pg.evaluate('__ch.state()')
    r = st.get('result') or {}
    print(f"{d}: screen={st['screen']} grade={r.get('grade')} t={i*0.5:.0f}s {r.get('reasons')}")
    if log or r.get('grade') != 'S':
        for t in trace[-14:]: print('    ', t)
    return r.get('grade') == 'S'
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', headless=True, args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        pg = await b.new_page(viewport={'width': 1280, 'height': 800}); errs = []
        pg.on('console', lambda m: errs.append(m.text) if m.type == 'error' else None)
        pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(URL + '?nc=%d' % time.time()); await pg.wait_for_function('window.__ch !== undefined', timeout=120000)
        await pg.wait_for_timeout(1500)
        ids = sys.argv[2].split(',') if len(sys.argv) > 2 else ORDER
        ok = 0
        for d in ids:
            ok += await play(pg, d)
        print(f'S: {ok}/{len(ids)}  console errors: {len(errs)}', errs[:6])
        await b.close()
    sys.exit(0 if ok == len(ids) and not errs else 1)
if __name__ == '__main__':
    asyncio.run(main())
