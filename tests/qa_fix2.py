#!/usr/bin/env python3
"""v2.3 修正回歸測試：python3 tests/qa_fix2.py <URL> <OUT_DIR>
1. 停頓後再上滑仍可翻面（沒有長按動作的菜、以及有長按動作的菜），真實滑鼠事件，含低幀率
2. 溫度條與狀態、鍋子大小與置中、溫度計標題不超出面板：15 道菜 × 中英文 × 375×667、344×882、768×900、1280×720
3. 英文模式燒焦豆腐／蔥油餅結果不出現中文；程式中文字串都有英文翻譯
4. 中文公告每一頁在 344×882、375×667 不在詞中間斷行，頁數不變
"""
import asyncio, json, os, re, subprocess, sys, time
from playwright.async_api import async_playwright

URL = sys.argv[1]
OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ORDER = ['egg','greens','scramble','tofu','shrimp','scallion','salmon','gyoza','teriyaki','steak','chicken','ribs','sanbei','brulee','pork_belly']
SETUP = {'egg': ['oil', 'egg_in'], 'greens': ['oil', 'garlic', 'greens_in'], 'scramble': ['oil', 'scramble_in'],
         'tofu': ['pat', 'oil', 'tofu_in'], 'shrimp': ['oil', 'garlic', 'shrimp_in'], 'scallion': ['oil', 'dough_in'],
         'salmon': ['oil', 'salmon_in'], 'gyoza': ['oil', 'gyoza_in'], 'teriyaki': ['thigh_in'], 'steak': [],
         'chicken': ['chicken_in'], 'ribs': ['ribs_in'], 'sanbei': ['ginger', 'chicken_pieces'], 'brulee': ['custard', 'bake'],
         'pork_belly': ['pork_in']}
SIZES = [('se', 375, 667), ('cover', 344, 882), ('fold', 768, 900), ('desk', 1280, 720)]
fails, errs = [], []

def chk(cond, msg):
    print(('PASS' if cond else 'FAIL'), msg, flush=True)
    if not cond:
        fails.append(msg)

def watch(pg, tag):
    pg.on('console', lambda m: errs.append(f'{tag}: ' + m.text) if m.type == 'error' else None)
    pg.on('pageerror', lambda e: errs.append(f'{tag} PAGEERR: {e}'))

async def boot(pg, lang='zh'):
    await pg.goto(URL + '?nc=%d' % int(time.time() * 1000))
    await pg.wait_for_function('window.__ch !== undefined', timeout=120000)
    await pg.wait_for_timeout(1500)
    await pg.evaluate(f"__ch.qa({{lang:'{lang}', persona:'mute', keep_hidden_v22:true}})")
    await pg.wait_for_timeout(200)
    st = await pg.evaluate('__ch.state()')
    if st.get('notice_open'):
        await pg.evaluate("__ch.press('notice_close')")
        await pg.wait_for_timeout(200)

async def enter(pg, dish, mode='battle'):
    st = await pg.evaluate('__ch.state()')
    if st.get('screen') == 'play':
        await pg.evaluate("__ch.press('back')")
        await pg.evaluate("__ch.press('quit_yes')")
    elif st.get('screen') != 'title':
        await pg.evaluate("__ch.press('back')")
    await pg.evaluate(f"__ch.press('mode_{mode}')")
    await pg.evaluate(f"__ch.press('dish{ORDER.index(dish)}')")
    await pg.wait_for_function("__ch.state().screen === 'play'", timeout=60000)
    await pg.wait_for_timeout(400)

async def hesitate_swipe(pg, hold_ms):
    st = await pg.evaluate('__ch.state()')
    s = st['ui']['stage']
    k = pg.viewport_size['width'] / st['vw']
    cx, cy = (s[0] + s[2] / 2) * k, (s[1] + s[3] / 2) * k
    dist = min(85.0 * k, s[3] * k * 0.38)
    await pg.mouse.move(cx, cy + dist)
    await pg.mouse.down()
    await pg.wait_for_function("__ch.state().v23.gest_down === true", timeout=30000)
    await pg.wait_for_timeout(hold_ms)
    for i in range(1, 11):
        await pg.mouse.move(cx, cy + dist - i * dist * 0.2)
        await pg.wait_for_timeout(15)
    await pg.mouse.up()
    await pg.wait_for_function("__ch.state().v23.gest_down === false", timeout=30000)
    await pg.wait_for_timeout(200)
    return await pg.evaluate('__ch.state()')

async def test_swipe(br):
    for dish, slow in [('steak', False), ('teriyaki', False), ('pork_belly', False), ('tofu', False), ('scallion', False), ('steak', True)]:
        ctx = await br.new_context(viewport={'width': 375, 'height': 667}, has_touch=True, is_mobile=True)
        pg = await ctx.new_page()
        tag = f'swipe_{dish}' + ('_lowfps' if slow else '')
        watch(pg, tag)
        await boot(pg, 'zh')
        await enter(pg, dish)
        await pg.evaluate("__ch.press('heat3')")
        await pg.evaluate("__ch.step(6)")
        for a in SETUP[dish]:
            await pg.evaluate(f"__ch.press('{a}')")
            await pg.evaluate("__ch.step(1)")
        if slow:
            cdp = await ctx.new_cdp_session(pg)
            await cdp.send('Emulation.setCPUThrottlingRate', {'rate': 8})
            await pg.wait_for_timeout(500)
        before = await pg.evaluate('__ch.state()')
        st = await hesitate_swipe(pg, 700)
        flips0 = before.get('v23', {}).get('gest_count', 0) or 0
        flips1 = st.get('v23', {}).get('gest_count', 0) or 0
        last = st.get('v23', {}).get('gest_last')
        await pg.screenshot(path=f'{OUT}/{tag}.png')
        chk(flips1 > flips0 and last == 'flip:flip',
            f'停頓 0.7 秒後上滑翻面 {dish}{" 低幀率" if slow else ""} (flips {flips0}->{flips1} last={last} fps={st.get("fps")})')
        await ctx.close()
    # 有長按動作的菜：原地按住仍會觸發長按
    ctx = await br.new_context(viewport={'width': 375, 'height': 667})
    pg = await ctx.new_page()
    watch(pg, 'hold_scallion')
    await boot(pg, 'zh')
    await enter(pg, 'scallion')
    await pg.evaluate("__ch.press('heat3')")
    await pg.evaluate("__ch.step(6)")
    for a in SETUP['scallion']:
        await pg.evaluate(f"__ch.press('{a}')")
        await pg.evaluate("__ch.step(1)")
    st = await pg.evaluate('__ch.state()')
    s = st['ui']['stage']
    k = pg.viewport_size['width'] / st['vw']
    cx, cy = (s[0] + s[2] / 2) * k, (s[1] + s[3] / 2) * k
    p0 = st.get('s_press_a', 0) or 0
    await pg.mouse.move(cx, cy)
    await pg.mouse.down()
    await pg.wait_for_timeout(800)
    await pg.mouse.up()
    await pg.wait_for_timeout(200)
    st = await pg.evaluate('__ch.state()')
    chk((st.get('s_press_a', 0) or 0) > p0 and st['v23']['gest_last'] == 'hold:press',
        f'原地按住仍觸發壓煎 (press_a {p0}->{st.get("s_press_a")} last={st["v23"]["gest_last"]})')
    await ctx.close()

async def test_gauge(br):
    rows = []
    for sname, w, h in SIZES:
        for lang in ('zh', 'en'):
            ctx = await br.new_context(viewport={'width': w, 'height': h}, device_scale_factor=2 if w < 500 else 1)
            pg = await ctx.new_page()
            watch(pg, f'gauge_{sname}_{lang}')
            await boot(pg, lang)
            for d in ORDER:
                await enter(pg, d)
                await pg.evaluate("__ch.press('heat3')")
                await pg.evaluate("__ch.step(5)")
                for a in SETUP[d]:
                    await pg.evaluate(f"__ch.press('{a}')")
                    await pg.evaluate("__ch.step(1)")
                await pg.evaluate("__ch.step(4)")
                await pg.wait_for_timeout(150)
                st = await pg.evaluate('__ch.state()')
                g = st.get('gauge_qa') or {}
                pan = st.get('pan_qa') or {}
                rect = g.get('rect') or [0, 0, 0, 0]
                ok_bar = bool(g.get('bar')) and bool(g.get('status'))
                ok_label = g.get('label_w', 1e9) <= rect[2] + 0.5 and g.get('all_labels_fit', True)
                rows.append({'size': sname, 'lang': lang, 'dish': d, 'bar': ok_bar, 'bar_h': round(g.get('bar_h', 0), 1),
                             'label': g.get('label'), 'label_w': round(g.get('label_w', 0), 1), 'panel_w': round(rect[2], 1),
                             'label_fs': g.get('label_fs'), 'compact': g.get('compact'), 'status': g.get('status'),
                             'pan_w': round(pan.get('w', 0), 1), 'pan_cx': round(pan.get('cx', 0), 1), 'screen_cx': round(pan.get('screen_cx', 0), 1)})
                if not ok_bar:
                    chk(False, f'溫度條與狀態 {sname}_{lang}_{d} bar_h={g.get("bar_h")} status={g.get("status")}')
                if not ok_label:
                    chk(False, f'溫度計標題超出面板 {sname}_{lang}_{d} {g.get("label")} {g.get("label_w")} > {rect[2]}')
                rows[-1]['label_ok'] = ok_label
                if d in ('tofu', 'scallion'):
                    await pg.screenshot(path=f'{OUT}/gauge_{sname}_{lang}_{d}.png')
                    await pg.evaluate("__ch.press('heat4')")
                    for _ in range(100):
                        hot = await pg.evaluate('__ch.state()')
                        if hot.get('screen') != 'play' or hot.get('s_pan', 0) > 212:
                            break
                        await pg.evaluate("__ch.step(0.5)")
                        await pg.wait_for_timeout(30)
                    try:
                        await pg.wait_for_function("(__ch.state().gauge_qa || {}).status === '危險'", timeout=10000)
                    except Exception:
                        pass
                    hot = await pg.evaluate('__ch.state()')
                    hg = hot.get('gauge_qa') or {}
                    chk(bool(hg.get('bar')) and hg.get('status') == '危險',
                        f'危險狀態 {sname}_{lang}_{d} temp={hot.get("s_pan")} status={hg.get("status")}')
                    await pg.screenshot(path=f'{OUT}/danger_{sname}_{lang}_{d}.png')
                elif d in ('steak', 'chicken'):
                    await pg.screenshot(path=f'{OUT}/gauge_{sname}_{lang}_{d}.png')
            await ctx.close()
    json.dump(rows, open(f'{OUT}/gauge.json', 'w'), ensure_ascii=False, indent=1)
    bad_bar = [r for r in rows if not r['bar']]
    bad_lab = [r for r in rows if not r['label_ok']]
    chk(not bad_bar, f'溫度條與狀態全部顯示 ({len(rows)} 組合，失敗 {len(bad_bar)})')
    chk(not bad_lab, f'溫度計標題全部在面板內 ({len(rows)} 組合，失敗 {len(bad_lab)})')
    nonland = [r for r in rows if r['size'] != 'desk']
    off = [r for r in nonland if abs(r['pan_cx'] - r['screen_cx']) > 14]
    small = [r for r in rows if r['pan_w'] < (230 if r['size'] in ('se','cover') else 300)]
    chk(not off, f'直式與 Fold 展開鍋子置中 ({len(nonland)} 組合) ' + str([(r['size'],r['lang'],r['dish'],r['pan_cx'],r['screen_cx']) for r in off[:8]]))
    chk(not small, f'鍋子大小 ({len(rows)} 組合) ' + str([(r['size'],r['lang'],r['dish'],r['pan_w']) for r in small[:12]]))

CJK = re.compile(r'[\u3400-\u9fff]')

async def test_i18n(br):
    r = subprocess.run([sys.executable, os.path.join(ROOT, 'tools/check_i18n.py')], capture_output=True, text=True)
    chk(r.returncode == 0, '翻譯表與程式掃描：' + (r.stdout + r.stderr).strip().splitlines()[-1])
    for d in ('tofu', 'scallion'):
        ctx = await br.new_context(viewport={'width': 375, 'height': 667})
        pg = await ctx.new_page()
        watch(pg, f'burn_{d}')
        await boot(pg, 'en')
        await enter(pg, d)
        await pg.evaluate("__ch.press('heat4')")
        await pg.evaluate("__ch.step(8)")
        for a in SETUP[d]:
            await pg.evaluate(f"__ch.press('{a}')")
            await pg.evaluate("__ch.step(1)")
        await pg.evaluate("__ch.step(60)")
        await pg.evaluate("__ch.press('serve')")
        await pg.wait_for_timeout(1500)
        st = await pg.evaluate('__ch.state()')
        res = st.get('result') or {}
        reasons = res.get('reasons') or []
        await pg.screenshot(path=f'{OUT}/burn_{d}_en_result.png')
        burnt = any('燒焦發苦' in x for x in reasons)
        chk(st.get('screen') == 'result' and burnt and not st.get('i18n_missing'),
            f'英文燒焦結果 {d} 已翻譯（畫面不含中文） burnt={burnt} missing={st.get("i18n_missing")}')
        await ctx.close()

NOTICE_WORDS = None

def load_words():
    src = open(os.path.join(ROOT, 'scripts/main.gd'), encoding='utf-8').read()
    a = src.index('const NOTICE_WORDS')
    b = src.index(']', a)
    return sorted(set(re.findall(r'"([^"]+)"', src[a:b])), key=len, reverse=True)

def mid_word_breaks(lines, words):
    probs = []
    for i in range(len(lines) - 1):
        a = lines[i].rstrip()
        b = lines[i + 1].lstrip('・ ').lstrip()
        if not a or not b:
            continue
        if a[-1] in '，。！？；：、）」』':
            continue
        for w in words:
            for k in range(1, len(w)):
                if a.endswith(w[:k]) and b.startswith(w[k:]):
                    # 確認前段不是更長詞的一部分也無妨：只要詞被拆開就算
                    probs.append(f'{w}: …{a[-4:]}／{b[:4]}…')
                    break
            else:
                continue
            break
    return probs

async def test_notice(br):
    words = load_words()
    pages_seen = {}
    for sname, w, h in [('cover', 344, 882), ('se', 375, 667)]:
        ctx = await br.new_context(viewport={'width': w, 'height': h}, device_scale_factor=2)
        pg = await ctx.new_page()
        watch(pg, f'notice_{sname}')
        await pg.goto(URL + '?nc=%d' % int(time.time() * 1000))
        await pg.wait_for_function('window.__ch !== undefined', timeout=120000)
        await pg.evaluate("__ch.qa({lang:'zh', notice_seen:'', now_date:''})")
        await pg.reload()
        await pg.wait_for_function('window.__ch !== undefined', timeout=120000)
        try:
            await pg.wait_for_function('__ch.state().notice_open === true', timeout=10000)
        except Exception:
            pass
        await pg.wait_for_timeout(400)
        for tab in ('update', 'notice'):
            await pg.evaluate(f"__ch.press('notice_tab_{tab}')")
            await pg.wait_for_timeout(250)
            seen = 0
            for _ in range(12):
                st = await pg.evaluate('__ch.state()')
                qa = st.get('notice_qa') or {}
                texts = [t for t in qa.get('texts', []) if t[0] in ('line', 'head')]
                lines = [t[5] for t in texts]
                pg_no = st.get('notice_page', 0)
                await pg.screenshot(path=f'{OUT}/{sname}_zh_{tab}_p{pg_no + 1}.png')
                probs = mid_word_breaks(lines, words)
                chk(not probs, f'公告斷詞 {sname} {tab} 第 {pg_no + 1} 頁 {probs} | ' + ' / '.join(lines))
                seen += 1
                btns = await pg.evaluate('__ch.buttons()')
                nxt = [b for b in btns if b['id'] == 'notice_next' and b.get('enabled', True)]
                if not nxt:
                    break
                await pg.evaluate("__ch.press('notice_next')")
                await pg.wait_for_timeout(250)
                st2 = await pg.evaluate('__ch.state()')
                if st2.get('notice_page', 0) == pg_no:
                    break
            pages_seen[f'{sname}_{tab}'] = seen
        await ctx.close()
    print('INFO notice pages', pages_seen, flush=True)
    # 頁數：近 7 天每則更新各 1 頁、公告 1 頁
    import datetime
    today = datetime.date.today()
    notices = json.load(open(os.path.join(ROOT, 'assets/notices.json'), encoding='utf-8'))['notices']
    recent = [n for n in notices if n['category'] == 'update' and 0 <= (today - datetime.date.fromisoformat(n['date'])).days <= 7]
    for k, v in pages_seen.items():
        exp = len(recent) if k.endswith('update') else 1
        chk(v == exp, f'公告頁數 {k} = {v}（預期 {exp}）')

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch(executable_path='/usr/bin/google-chrome', headless=True,
                                     args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        only = os.environ.get('FIX2_ONLY', '')
        for name, fn in [('swipe', test_swipe), ('gauge', test_gauge), ('i18n', test_i18n), ('notice', test_notice)]:
            if not only or name in only.split(','):
                await fn(br)
        await br.close()
    chk(not errs, f'console/pageerror ({len(errs)}) {errs[:5]}')
    print('SUMMARY: %d fails' % len(fails), flush=True)
    sys.exit(1 if fails else 0)

asyncio.run(main())
