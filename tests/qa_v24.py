#!/usr/bin/env python3
"""v2.4 專項 QA：python3 tests/qa_v24.py <URL> <OUT_DIR>
1. 大廚反應：燒焦皺眉、漏做步驟搖頭、漂亮翻面鼓掌、S 結果鼓掌（並截圖）
2. 分享結果圖：下載成功、內容為 PNG；強制不支援 Web Share 時走下載備援；0 錯誤
3. 客人點單與小費：實戰模式有點單卡；達成給小費並存檔；未達成沒有小費；教學模式沒有點單
4. 突發狀況：教學模式與前段章節不出現；第 3 章與隱藏菜出現；鍋蓋按鈕、往下滑、關火都能處理；放任會扣分
5. v2.3 → v2.4 存檔遷移：成績、星星、限時、鍋具、養鍋、語言保留，補上小費欄位，新公告自動跳出
6. 中英文 × 1280×720、344×882、375×667、768×900 截圖
所有等待都等遊戲狀態出現，不用固定秒數決定操作時機（僅畫面動畫用短暫等待）。
"""
import asyncio, json, os, sys, time
from playwright.async_api import async_playwright

URL = sys.argv[1]
OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)
ORDER = ['egg','greens','scramble','tofu','shrimp','scallion','salmon','gyoza','teriyaki','steak','chicken','ribs','sanbei','brulee','pork_belly']
SIZES = {'desk': (1280, 720), 'cover': (344, 882), 'se': (375, 667), 'fold': (768, 900)}
fails, errors = [], []

def chk(cond, msg):
    if not cond:
        fails.append(msg)
    print(('PASS' if cond else 'FAIL'), msg, flush=True)

async def state(pg):
    return await pg.evaluate('__ch.state()')

async def press(pg, b):
    await pg.evaluate(f"__ch.press('{b}')")

async def step_until(pg, cond, step=0.25, limit=90.0):
    t = 0.0
    st = await state(pg)
    while t < limit:
        if st.get('screen') != 'play' or cond(st):
            return st
        await pg.evaluate(f"__ch.step({step})")
        st = await state(pg)
        t += step
    return st

async def wait_real(pg, cond, timeout=20.0):
    t = 0.0
    st = await state(pg)
    while t < timeout:
        if cond(st):
            return st
        await pg.wait_for_timeout(200)
        st = await state(pg)
        t += 0.2
    return st

async def boot(pg, lang='zh', close_notice=True):
    await pg.goto(URL + '?nc=%d' % int(time.time() * 1000))
    await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
    await wait_real(pg, lambda s: s.get('screen') == 'title', 60)
    await pg.evaluate(f"__ch.qa({{lang:'{lang}'}})")
    await pg.reload()
    await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
    st = await wait_real(pg, lambda s: s.get('screen') == 'title', 60)
    if close_notice:
        st = await wait_real(pg, lambda s: s.get('notice_open') or s.get('notice_seen') == s.get('notice_version'), 8)
        if st.get('notice_open'):
            await press(pg, 'notice_close')
            await wait_real(pg, lambda s: not s.get('notice_open'), 5)
    return await state(pg)

async def enter(pg, dish, mode):
    st = await state(pg)
    if st['screen'] == 'play':
        await press(pg, 'back'); await press(pg, 'quit_yes')
    elif st['screen'] != 'title':
        await press(pg, 'back')
    await wait_real(pg, lambda s: s['screen'] == 'title', 10)
    await press(pg, 'mode_' + mode)
    await press(pg, 'dish%d' % ORDER.index(dish))
    st = await wait_real(pg, lambda s: s['screen'] == 'play' and s['dish_id'] == dish, 60)
    # 等 extra.pck 載入完成後畫面穩定
    await wait_real(pg, lambda s: s.get('extra') in ('ready', 'idle', None) , 30)
    return await state(pg)

async def serve(pg):
    await press(pg, 'serve')
    return await wait_real(pg, lambda s: s['screen'] == 'result', 15)

async def steak_good(pg):
    async def until(cond):
        t = 0.0
        while t < 90.0:
            st = await state(pg)
            if st.get('screen') != 'play':
                return
            if st['v24']['incident'] == 'active':
                await press(pg, 'lid24')
            if cond(st):
                return
            await pg.evaluate("__ch.step(0.05)")
            t += 0.05
    await press(pg, 'heat4')
    await until(lambda s: s.get('s_side_a', 0) >= 0.72)
    await press(pg, 'flip')
    await until(lambda s: s.get('s_side_b', 0) >= 0.60)
    await press(pg, 'heat2')
    await press(pg, 'butter')
    await until(lambda s: s.get('s_butter_melt', 0) >= 0.50)
    await until(lambda s: s.get('s_core', 0) >= 56.5)


def watch(pg, tag):
    pg.on('console', lambda m: errors.append(tag + ': ' + m.text) if m.type == 'error' else None)
    pg.on('pageerror', lambda e: errors.append(tag + ' PAGEERR: ' + str(e)))

async def shot(pg, name):
    await pg.screenshot(path=os.path.join(OUT, name + '.png'))

async def new_page(br, size=(1280, 720), lang='zh', tag='p', **kw):
    ctx = await br.new_context(viewport={'width': size[0], 'height': size[1]}, **kw)
    pg = await ctx.new_page()
    watch(pg, tag)
    await boot(pg, lang)
    return ctx, pg

# ---------------------------------------------------------------- 1 大廚反應
async def test_reactions(br):
    ctx, pg = await new_page(br, tag='react')
    await enter(pg, 'steak', 'battle')
    await steak_good(pg)
    st = await step_until(pg, lambda s: 'clap:good_flip' in s['v24']['react_log'], 0.05, 3)
    chk('clap:good_flip' in st['v24']['react_log'], f"漂亮翻面 → 鼓掌 {st['v24']['react_log']}")
    await shot(pg, 'react_good_flip_desk_zh')
    st = await serve(pg)
    chk(st['result']['grade'] == 'S', f"牛排好路線 S（實得 {st['result']['grade']}）")
    chk(st['v24']['react'] == 'clap' and st['chef'] == 'clap', f"S 結果 → 大廚鼓掌 react={st['v24']['react']} chef={st['chef']}")
    await pg.wait_for_timeout(2200)
    await shot(pg, 'react_s_result_desk_zh')
    # 漏做步驟：炒蛋不翻炒
    await enter(pg, 'scramble', 'battle')
    await press(pg, 'heat3'); await press(pg, 'oil'); await press(pg, 'scramble_in')
    st = await step_until(pg, lambda s: 'shake:missed_step' in s['v24']['react_log'], 0.25, 30)
    chk('shake:missed_step' in st['v24']['react_log'], f"漏做步驟（炒蛋不翻炒）→ 搖頭 {st['v24']['react_log']}")
    await shot(pg, 'react_missed_step_desk_zh')
    # 燒焦
    await enter(pg, 'steak', 'battle')
    await press(pg, 'heat4')
    st = await step_until(pg, lambda s: 'frown:burning' in s['v24']['react_log'], 0.25, 40)
    chk('frown:burning' in st['v24']['react_log'], f"燒焦 → 皺眉 {st['v24']['react_log']}")
    await shot(pg, 'react_burning_desk_zh')
    st = await serve(pg)
    chk(st['chef'] == 'shake', f"失敗結果 → 大廚搖頭 chef={st['chef']}")
    await ctx.close()

# ---------------------------------------------------------------- 2 分享圖
async def test_share(br):
    for lang in ['zh', 'en']:
        ctx, pg = await new_page(br, SIZES['se'], lang, tag='share_' + lang, accept_downloads=True)
        await enter(pg, 'egg', 'battle')
        await press(pg, 'heat2')
        await step_until(pg, lambda s: s.get('s_pan', 0) >= 120)
        await press(pg, 'oil')
        await step_until(pg, lambda s: s.get('s_pan', 0) >= 145)
        await press(pg, 'egg_in')
        await step_until(pg, lambda s: s.get('s_white', 0) >= 0.94)
        await serve(pg)
        await pg.wait_for_timeout(2000)
        try:
            async with pg.expect_download(timeout=30000) as dl:
                await press(pg, 'share24')
            d = await dl.value
            path = os.path.join(OUT, f'share_card_se_{lang}.png')
            await d.save_as(path)
            head = open(path, 'rb').read(8)
            chk(head == b'\x89PNG\r\n\x1a\n', f'{lang} 分享圖為 PNG（{os.path.getsize(path)} bytes）')
        except Exception as e:
            chk(False, f'{lang} 分享圖下載失敗 {e}')
        st = await wait_real(pg, lambda s: s['v24']['share_state'] not in ('', 'working'), 10)
        chk(st['v24']['share_state'] in ('downloaded', 'shared'), f"{lang} 分享狀態 {st['v24']['share_state']}")
        ui = st.get('ui') or {}
        toast = ui.get('share_toast')
        photo = ui.get('dish_photo_rect')
        chef_r = ui.get('chef')
        chk(bool(toast) and toast[2] >= 400 and toast[3] >= 48, f'{lang} SE 分享成功提示放大 toast={toast}')
        if toast and photo:
            chk(not _ov(toast, photo), f'{lang} SE 分享提示不重疊成品圖')
        if photo and chef_r:
            chk(photo[3] >= 200 and chef_r[3] >= 190, f'{lang} SE 成品圖與大廚放大 photo_h={photo[3]:.0f} chef_h={chef_r[3]:.0f}')
        await shot(pg, f'share_result_se_{lang}')
        # 備援：停用 Web Share API
        await pg.evaluate("window.__ch.state(); ")
        await pg.evaluate("__ch.qa({})")
        await ctx.close()
    # 強制備援
    ctx, pg = await new_page(br, SIZES['desk'], 'en', tag='share_fb', accept_downloads=True)
    await pg.evaluate("navigator.share = undefined; navigator.canShare = undefined;")
    await enter(pg, 'greens', 'battle')
    await press(pg, 'heat4'); await press(pg, 'oil'); await press(pg, 'garlic'); await press(pg, 'greens_in')
    await step_until(pg, lambda s: s.get('s_green', 0) >= 1.0)
    await serve(pg)
    try:
        async with pg.expect_download(timeout=30000) as dl:
            await press(pg, 'share24')
        d = await dl.value
        await d.save_as(os.path.join(OUT, 'share_card_fallback_en.png'))
        st = await wait_real(pg, lambda s: s['v24']['share_state'] not in ('', 'working'), 10)
        chk(st['v24']['share_state'] == 'downloaded', f"不支援 Web Share 時改為下載：{st['v24']['share_state']}")
    except Exception as e:
        chk(False, f'備援下載失敗 {e}')
    await shot(pg, 'share_fallback_desk_en')
    await ctx.close()

# ---------------------------------------------------------------- 3 點單與小費
async def test_orders(br):
    ctx, pg = await new_page(br, tag='order')
    await pg.evaluate("__ch.qa({tips:0, tips_by_dish:{}, orders_met:0})")
    await enter(pg, 'egg', 'tutorial')
    st = await state(pg)
    chk(not st['v24']['order'], '教學模式沒有客人點單')
    await enter(pg, 'egg', 'battle')
    st = await state(pg)
    chk(bool(st['v24']['order']), f"實戰模式有客人點單 {st['v24']['order'].get('kind')}")
    chk('order_card' in st['ui'], '點單卡有顯示')
    await press(pg, 'heat2')
    await step_until(pg, lambda s: s.get('s_pan', 0) >= 120)
    await press(pg, 'oil')
    await step_until(pg, lambda s: s.get('s_pan', 0) >= 145)
    await press(pg, 'egg_in')
    await step_until(pg, lambda s: s.get('s_white', 0) >= 0.94)
    st = await serve(pg)
    od = st['result'].get('order', {})
    chk(st['result']['grade'] == 'S' and od.get('met') and od.get('tip') == 50, f"達成點單得小費 {st['result']['grade']} {od}")
    chk(st['v24']['tips_total'] == 50, f"小費存入存檔 {st['v24']['tips_total']}")
    await pg.wait_for_timeout(2000)
    await shot(pg, 'order_met_result_desk_zh')
    # 重新載入後小費仍在
    await pg.reload()
    await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
    st = await wait_real(pg, lambda s: s['screen'] == 'title')
    chk(st['v24']['tips_total'] == 50, f"重新載入後小費保留 {st['v24']['tips_total']}")
    if st.get('notice_open'):
        await press(pg, 'notice_close')
    # 未達成
    await enter(pg, 'egg', 'battle')
    await press(pg, 'heat4'); await press(pg, 'oil'); await press(pg, 'egg_in')
    await step_until(pg, lambda s: s.get('s_bottom', 0) > 1.3, 0.25, 60)
    st = await serve(pg)
    od = st['result'].get('order', {})
    chk(not od.get('met') and od.get('tip') == 0 and st['v24']['tips_total'] == 50, f"未達成點單沒有小費 {od} 累計 {st['v24']['tips_total']}")
    await ctx.close()

# ---------------------------------------------------------------- 4 突發狀況
async def burn_long(pg, secs=70):
    await press(pg, 'heat4')
    return await step_until(pg, lambda s: s['v24']['incident'] == 'active', 0.5, secs)

async def test_incidents(br):
    ctx, pg = await new_page(br, tag='inc')
    await pg.evaluate("__ch.qa({keep_hidden_v22:true})")
    for dish, mode in [('steak', 'tutorial'), ('chicken', 'tutorial'), ('egg', 'battle'), ('salmon', 'battle'), ('greens', 'timeattack')]:
        await enter(pg, dish, mode)
        st = await burn_long(pg, 60)
        chk(st['v24']['incident'] == 'none' and not st['v24']['incident_allowed'], f"{dish} {mode}：不出現突發狀況（{st['v24']['incident']}）")
    # 鍋蓋按鈕
    await enter(pg, 'steak', 'battle')
    st = await burn_long(pg)
    chk(st['v24']['incident'] == 'active', f"牛排實戰出現突發狀況 {st['v24']['incident_kind']}")
    chk('btn_lid24' in st['ui'], '出現「蓋鍋蓋」按鈕')
    await shot(pg, 'incident_desk_zh')
    await press(pg, 'lid24')
    st = await state(pg)
    chk(st['v24']['incident'] == 'handled' and st['v24']['incident_handled'] == 1, f"鍋蓋處理成功 {st['v24']['incident']}")
    await pg.wait_for_timeout(300)
    await shot(pg, 'incident_lid_desk_zh')
    # 往下滑
    await enter(pg, 'chicken', 'battle')
    await press(pg, 'chicken_in')
    st = await burn_long(pg)
    chk(st['v24']['incident'] == 'active', f"炸雞腿實戰出現突發狀況 {st['v24']['incident_kind']}")
    stage = st['ui']['stage']
    cx = stage[0] + stage[2] * 0.5
    y0 = stage[1] + stage[3] * 0.35
    pts = [[cx, y0 + i * stage[3] * 0.06] for i in range(7)]
    await pg.evaluate(f"__ch.gesture('down', {json.dumps(pts)}, 0)")
    st = await state(pg)
    chk(st['v24']['incident'] == 'handled', f"往下滑蓋鍋蓋處理成功 {st['v24']['incident']}")
    # 關火
    await enter(pg, 'pork_belly', 'battle')
    await press(pg, 'pork_in')
    st = await burn_long(pg)
    chk(st['v24']['incident'] == 'active', f"隱藏菜實戰出現突發狀況 {st['v24']['incident_kind']}")
    await press(pg, 'heat0')
    st = await step_until(pg, lambda s: s['v24']['incident'] != 'active', 0.1, 3)
    chk(st['v24']['incident'] == 'handled', f"關火處理成功 {st['v24']['incident']}")
    # 放任
    await enter(pg, 'ribs', 'battle')
    await press(pg, 'ribs_in')
    st = await burn_long(pg)
    chk(st['v24']['incident'] == 'active', '排骨實戰出現突發狀況')
    st = await step_until(pg, lambda s: s['v24']['incident'] == 'failed', 0.25, 15)
    chk(st['v24']['incident'] == 'failed', f"放任不處理 → 失敗 {st['v24']['incident']}")
    st = await serve(pg)
    chk(any('油爆或起火' in r for r in st['result']['reasons']), f"放任會扣分 {st['result']['reasons']}")
    await ctx.close()

# ---------------------------------------------------------------- 5 遷移
IDB_PUT_LS = None
async def test_migrate(br):
    save = {"version": 2, "audio_pref_v2": True, "persona": "gentle", "mode": "battle", "last_dish_id": "salmon", "lang": "en",
            "best": {"egg_tutorial": "S", "steak_battle": "A", "salmon_battle": "S", "pork_belly_battle": "B"},
            "pan": "iron_wok", "wok_clears": 4, "ta": {"steak": {"time": 60, "score": 1500}},
            "order_v22": True, "v23": True, "notice_seen": "2027.01.01-1", "keep_hidden_v22": True}
    ctx = await br.new_context(viewport={'width': 1280, 'height': 800})
    pg = await ctx.new_page(); watch(pg, 'migrate')
    await pg.goto(URL + '?nc=%d' % int(time.time() * 1000))
    await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
    await wait_real(pg, lambda s: s['screen'] == 'title', 60)
    await pg.evaluate("(t) => { localStorage.setItem('chefs_heat_save', t); }", json.dumps(save))
    # 同步寫入 IndexedDB：直接以 localStorage 為準（遊戲讀取時取較新者）
    await pg.evaluate("""async (t) => { try { const db = await new Promise((ok, no) => { const r = indexedDB.open('/userfs'); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
        const tx = db.transaction('FILE_DATA', 'readwrite'); const st = tx.objectStore('FILE_DATA');
        const keys = await new Promise((ok) => { const q = st.getAllKeys(); q.onsuccess = () => ok(q.result); });
        const key = keys.find(k => String(k).endsWith('save.json'));
        if (key !== undefined) { const rec = await new Promise((ok) => { const q = st.get(key); q.onsuccess = () => ok(q.result); }); rec.contents = new TextEncoder().encode(t); rec.timestamp = new Date(); st.put(rec, key); }
        await new Promise((ok) => { tx.oncomplete = ok; }); db.close(); } catch (e) { console.log('idb skip', e); } }""", json.dumps(save))
    await pg.reload()
    await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
    st = await wait_real(pg, lambda s: s['screen'] == 'title', 60)
    chk(st['best'] == save['best'], f"遷移：成績保留 {st['best']}")
    chk(st['ta'] == save['ta'], f"遷移：限時紀錄保留 {st['ta']}")
    chk(st['pan'] == 'iron_wok' and st['wok_clears'] == 4, f"遷移：鍋具與養鍋保留 {st['pan']} {st['wok_clears']}")
    chk(st['lang'] == 'en', f"遷移：語言保留 {st['lang']}")
    chk(st['stars'] == 3 + 2 + 3 + 1, f"遷移：星星保留 {st['stars']}")
    chk(st['hidden'], '遷移：隱藏菜解鎖保留')
    chk(st['v24']['save_v24'] and st['v24']['tips_total'] == 0, '遷移：補上 v2.4 小費欄位')
    st = await wait_real(pg, lambda s: s.get('notice_open'), 10)
    chk(st.get('notice_open') and st.get('notice_version') == '2027.01.02-1', f"遷移：v2.4 新公告自動跳出 {st.get('notice_version')}")
    await shot(pg, 'migrate_notice_desk_en')
    await ctx.close()
    # 新玩家
    ctx = await br.new_context(viewport={'width': 375, 'height': 667})
    pg = await ctx.new_page(); watch(pg, 'newplayer')
    await pg.goto(URL + '?nc=%d' % int(time.time() * 1000))
    await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
    st = await wait_real(pg, lambda s: s.get('notice_open'), 15)
    chk(st.get('notice_open'), '新玩家：公告自動跳出')
    await shot(pg, 'newplayer_notice_se_zh')
    await ctx.close()

# ---------------------------------------------------------------- 6 尺寸截圖
async def test_sizes(br):
    for sname, size in SIZES.items():
        for lang in ['zh', 'en']:
            ctx, pg = await new_page(br, size, lang, tag=f'size_{sname}_{lang}')
            await pg.evaluate("__ch.qa({keep_hidden_v22:true})")
            await enter(pg, 'egg', 'battle')
            await press(pg, 'heat2')
            await step_until(pg, lambda s: s.get('s_pan', 0) >= 120)
            await shot(pg, f'order_{sname}_{lang}')
            await enter(pg, 'steak', 'battle')
            await steak_good(pg)
            await step_until(pg, lambda s: 'clap:good_flip' in s['v24']['react_log'], 0.05, 3)
            await shot(pg, f'react_{sname}_{lang}')
            await enter(pg, 'chicken', 'battle')
            await press(pg, 'chicken_in')
            st = await burn_long(pg)
            st = await wait_real(pg, lambda s: 'splatter_fx' in s['ui'], 5)
            chk(st['v24']['incident_kind'] == 'splatter' and st['v24'].get('splatter_visible', False) and 'splatter_fx' in st['ui'],
                f'{sname}_{lang} 油爆效果顯示在食材上方')
            if 'splatter_fx' in st['ui']:
                chk(_inside(st['ui']['splatter_fx'], st['ui']['stage']), f'{sname}_{lang} 油爆效果在烹飪區內')
            await shot(pg, f'incident_{sname}_{lang}')
            if st['v24']['incident'] == 'active':
                await press(pg, 'lid24')
            await enter(pg, 'steak', 'battle')
            await steak_good(pg)
            await serve(pg)
            st = await wait_real(pg, lambda s: s['v24']['plate_t'] >= 0.30, 10)
            p_ui = st.get('ui') or {}
            pr, dr, orr = p_ui.get('plate_rect'), p_ui.get('dish_photo_rect'), p_ui.get('order_result')
            chk(bool(pr) and bool(dr) and bool(orr), f'{sname}_{lang} 擺盤白盤、成品圖與點單橫幅均存在')
            if pr and dr:
                chk(_inside(pr, dr), f'{sname}_{lang} 擺盤白盤不超出成品圖 plate={pr} dish={dr}')
            if pr and orr:
                chk(not _ov(pr, orr), f'{sname}_{lang} 擺盤白盤不被點單橫幅遮蓋 plate={pr} order={orr}')
            if dr and orr:
                chk(not _ov(dr, orr), f'{sname}_{lang} 成品圖不被點單橫幅遮蓋 dish={dr} order={orr}')
            await shot(pg, f'plating_{sname}_{lang}')
            st = await wait_real(pg, lambda s: s['v24']['plate_t'] >= 2.1, 15)
            await pg.evaluate('() => new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)))')
            st = await state(pg)
            chk(st['v24']['plate_t'] >= 2.1 and not st['v24']['banner_visible'], f'{sname}_{lang} 結算畫面已收起烹飪橫幅')
            chk(st['result']['grade'] in ('S', 'A'), f"{sname}_{lang} 處理突發狀況後的牛排評級 {st['result']['grade']}")
            chk(not st.get('i18n_missing'), f"{sname}_{lang} 結算畫面翻譯完整 {st.get('i18n_missing')}")
            await shot(pg, f'result_{sname}_{lang}')
            await enter(pg, 'steak', 'tutorial')
            st = await burn_long(pg, 20)
            chk(st['screen'] == 'play' and st['v24']['incident'] == 'none' and not st['v24']['incident_allowed'] and not st['v24']['banner_visible'],
                f"{sname}_{lang} 教學模式沒有突發狀況 {st['v24']['incident']}")
            tg = st.get('gauge_qa') or {}
            if st.get('s_pan', 0) >= 225:
                chk(tg.get('status') == '危險' and tg.get('color') == 'ff5a4a' and tg.get('over') is True,
                    f"{sname}_{lang} 教學牛排高溫 {st.get('s_pan', 0):.0f}°C 溫度條顯示危險 gauge={tg}")
            await shot(pg, f'tutorial_{sname}_{lang}')
            await serve(pg)
            await press(pg, 'back')
            await wait_real(pg, lambda s: s['screen'] == 'title', 10)
            await press(pg, 'notice_open')
            await wait_real(pg, lambda s: s.get('notice_open'), 5)
            await shot(pg, f'notice_{sname}_{lang}_update_p1')
            for p in range(2, 6):
                bt = [b['id'] for b in await pg.evaluate('__ch.buttons()')]
                before = (await state(pg)).get('notice_page')
                await press(pg, 'notice_next')
                await pg.wait_for_timeout(250)
                after = (await state(pg)).get('notice_page')
                if after == before:
                    break
                await shot(pg, f'notice_{sname}_{lang}_update_p{p}')
            await press(pg, 'notice_tab_notice')
            await pg.wait_for_timeout(250)
            await shot(pg, f'notice_{sname}_{lang}_notice_p1')
            await ctx.close()


def _ov(a, b, pad=1.0):
    return (a[0] + pad < b[0] + b[2] and a[0] + a[2] - pad > b[0] and
            a[1] + pad < b[1] + b[3] and a[1] + a[3] - pad > b[1])

def _inside(inner, outer, pad=1.5):
    return (inner[0] >= outer[0] - pad and inner[1] >= outer[1] - pad and
            inner[0] + inner[2] <= outer[0] + outer[2] + pad and
            inner[1] + inner[3] <= outer[1] + outer[3] + pad)

# ---------------------------------------------------------------- 7 溫度條顏色與文字一致性
async def test_temp_gauge(br):
    ctx, pg = await new_page(br, SIZES['desk'], 'zh', tag='gauge_check')
    # 1) 牛排教學加熱到 >=230°C：必須是紅字「危險」而非綠字「安全」
    await enter(pg, 'steak', 'tutorial')
    await press(pg, 'heat4')
    st = await step_until(pg, lambda s: s.get('s_pan', 0) >= 230, 0.25, 30)
    g = st.get('gauge_qa') or {}
    chk(g.get('status') == '危險' and g.get('color') == 'ff5a4a' and g.get('over') is True,
        f"牛排教學 {st.get('s_pan', 0):.0f}°C 顯示紅字危險 (gauge={g})")
    # 2) 牛排實戰加熱到 >=230°C：也必須顯示紅字「危險」
    await enter(pg, 'steak', 'battle')
    await press(pg, 'heat4')
    st = await step_until(pg, lambda s: s.get('s_pan', 0) >= 230, 0.25, 30)
    g = st.get('gauge_qa') or {}
    chk(g.get('status') == '危險' and g.get('color') == 'ff5a4a' and g.get('over') is True,
        f"牛排實戰 {st.get('s_pan', 0):.0f}°C 顯示紅字危險 (gauge={g})")
    # 3) 荷包蛋教學：安全區綠字「安全」，過熱 >=190°C 紅字「危險」
    await enter(pg, 'egg', 'tutorial')
    await press(pg, 'heat2')
    st = await step_until(pg, lambda s: 140 <= s.get('s_pan', 0) <= 165, 0.1, 20)
    g = st.get('gauge_qa') or {}
    chk(g.get('status') == '安全' and g.get('color') == '6dff7f' and g.get('over') is False,
        f"荷包蛋教學 {st.get('s_pan', 0):.0f}°C 顯示綠字安全 (gauge={g})")
    await press(pg, 'heat4')
    st = await step_until(pg, lambda s: s.get('s_pan', 0) >= 190, 0.2, 25)
    g = st.get('gauge_qa') or {}
    chk(g.get('status') == '危險' and g.get('color') == 'ff5a4a' and g.get('over') is True,
        f"荷包蛋教學 {st.get('s_pan', 0):.0f}°C 顯示紅字危險 (gauge={g})")
    # 4) 烤布蕾（DishesPlus）教學過熱 >=145°C：紅字「危險」
    await enter(pg, 'brulee', 'tutorial')
    await press(pg, 'heat4')
    st = await step_until(pg, lambda s: s.get('s_pan', 0) >= 145, 0.2, 25)
    g = st.get('gauge_qa') or {}
    chk(g.get('status') == '危險' and g.get('color') == 'ff5a4a' and g.get('over') is True,
        f"烤布蕾教學 {st.get('s_pan', 0):.0f}°C 顯示紅字危險 (gauge={g})")
    # 5) 紅燒控肉／三杯雞（DishesNew）教學過熱 >=195°C：紅字「危險」
    await enter(pg, 'sanbei', 'tutorial')
    await press(pg, 'heat4')
    st = await step_until(pg, lambda s: s.get('s_pan', 0) >= 195, 0.2, 25)
    g = st.get('gauge_qa') or {}
    chk(g.get('status') == '危險' and g.get('color') == 'ff5a4a' and g.get('over') is True,
        f"三杯雞教學 {st.get('s_pan', 0):.0f}°C 顯示紅字危險 (gauge={g})")
    # All dishes, phases and modes: temperature, text, status colour and bar colour agree.
    rows = await pg.evaluate('__ch.gauge_sweep()')
    bad = []
    for g in rows:
        pan, lo, hi = g['pan'], g['zone'][0], g['zone'][1]
        danger = g['status'] == '危險'
        ok = g['over'] == danger
        if danger:
            ok = ok and g['color'] == 'ff5a4a' and pan > hi
        elif lo <= pan <= hi:
            ok = ok and g['bar'] == '35c46a'
            if g['mode'] == 'tutorial':
                ok = ok and g['status'] == '安全' and g['color'] == '6dff7f'
        elif pan < lo:
            ok = ok and g['bar'] == '3a9be0'
            if g['mode'] == 'tutorial':
                ok = ok and g['status'] == '偏低'
        else:
            ok = ok and g['bar'] == 'ffb04a'
            if g['mode'] == 'tutorial':
                ok = ok and g['status'] == '偏高'
        if pan >= hi + 12:
            ok = ok and danger
        if g['burn'] >= 0 and pan > g['burn']:
            ok = ok and danger
        if danger:
            ok = ok and g['bar'] == 'f02a1a'
        if g['dish'] == 'steak' and pan >= 225:
            ok = ok and danger
        if not ok:
            bad.append(g)
    covered = {(g['dish'], g['mode']) for g in rows}
    chk(len(covered) == len(ORDER) * 3 and not bad,
        f'全部料理／階段／模式溫度條 {len(rows)} 組，{len(covered)} 道菜模式組合；不符 {len(bad)} {bad[:3]}')

    await ctx.close()

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch(executable_path='/usr/bin/google-chrome', headless=True, args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        for fn in [test_reactions, test_share, test_orders, test_incidents, test_migrate, test_temp_gauge, test_sizes]:
            print('=== ', fn.__name__, time.strftime('%H:%M:%S'), flush=True)
            try:
                await fn(br)
            except Exception as e:
                chk(False, f'{fn.__name__} 例外 {e!r}')
        await br.close()
    chk(not errors, f'console errors {len(errors)} {errors[:5]}')
    print('QA_V24', 'PASS' if not fails else f'FAIL {len(fails)}', flush=True)
    for f in fails:
        print('  -', f)
    sys.exit(1 if fails else 0)

asyncio.run(main())
