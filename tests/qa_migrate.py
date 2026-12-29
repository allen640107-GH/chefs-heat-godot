#!/usr/bin/env python3
"""舊存檔音訊遷移 QA：python3 tests/qa_migrate.py <URL> [輸出.json]
在瀏覽器 IndexedDB 寫入不含 audio_pref_v2、全部靜音、帶 S 級獎章的舊存檔，重新載入後驗證：
獎章保留、音訊偏好回預設、首次點擊 BGM 立刻出聲；之後手動關音樂，重整後仍維持關閉。"""
import asyncio, json, os, sys, time
from playwright.async_api import async_playwright
URL = sys.argv[1]
JS = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'qa_audio_probe.js')).read()
BEST = {"egg_tutorial": "S", "egg_battle": "S", "steak_battle": "S", "scramble_tutorial": "A", "greens_battle": "B"}
OLD = {"version": 2, "persona": "toxic", "volume": 0.0, "muted": True, "music_off": True, "mode": "battle", "last_dish": 1, "best": BEST}
IDB = """async (put) => {
  const db = await new Promise((ok, no) => { const r = indexedDB.open('/userfs'); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
  const req = r => new Promise((ok, no) => { r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
  const store = m => db.transaction('FILE_DATA', m).objectStore('FILE_DATA');
  const key = (await req(store('readonly').getAllKeys())).find(k => k.endsWith('/save.json'));
  const rec = await req(store('readonly').get(key));
  if (put !== null) { rec.contents = new TextEncoder().encode(put); rec.timestamp = new Date(); await req(store('readwrite').put(rec, key)); }
  if (put !== null) { try { localStorage.removeItem('chefs_heat_save'); } catch (e) {} }
  const out = new TextDecoder().decode(put !== null ? (await req(store('readonly').get(key))).contents : rec.contents);
  db.close(); return JSON.parse(out);
}"""

async def run(b, name, kw):
    cx = await b.new_context(**kw); errs, fails, data = [], [], {}
    W = kw['viewport']['width']; touch = kw.get('has_touch', False)
    def check(c, m):
        if not c: fails.append(m)

    async def game():
        pg = await cx.new_page()
        pg.on('console', lambda m: errs.append(m.text[:300]) if m.type == 'error' else None)
        pg.on('pageerror', lambda e: errs.append('pageerror ' + str(e)))
        await pg.add_init_script(JS)
        async with pg.expect_console_message(lambda m: 'OpenGL' in m.text, timeout=300000):
            await pg.goto(URL + '?nc=%d' % time.time(), timeout=300000)
        await pg.wait_for_timeout(int(os.environ.get('LOAD_WAIT', '25')) * 1000)
        return pg

    async def tap_xy(pg, x, y):
        await (pg.touchscreen.tap(x, y) if touch else pg.mouse.click(x, y))

    async def close_notice(pg):
        await pg.wait_for_timeout(1500)
        if (await pg.evaluate('__ch.state()')).get('notice_open'):
            await pg.evaluate("__ch.press('notice_close')"); await pg.wait_for_timeout(400)

    async def tap(pg, bid):
        bt = await pg.evaluate('__ch.buttons()'); k = W / (await pg.evaluate('__ch.state()'))['vw']
        d = [x for x in bt if x['id'] == bid and x['enabled']][0]
        await tap_xy(pg, (d['x'] + d['w'] / 2) * k, (d['y'] + d['h'] / 2) * k)

    async def rms(pg, sec=3.0):
        t = await pg.evaluate('performance.now()'); await pg.wait_for_timeout(int(sec * 1000))
        v = await pg.evaluate('t => __probe.samples.filter(s => s[0] >= t).map(s => s[1])', t)
        return round(sum(v) / max(1, len(v)), 5)

    async def stored(put=None):
        pg = await cx.new_page()                      # 同網域靜態檔，不啟動遊戲，避免覆寫
        await pg.goto(URL + 'index.icon.png?nc=%d' % time.time(), timeout=300000)
        r = await pg.evaluate(IDB, put); await pg.close(); return r

    # 1. 先讓引擎建立存檔結構，再換成舊版存檔
    pg = await game(); await tap_xy(pg, W // 2, 3); await close_notice(pg); await pg.evaluate("__ch.press('mode_battle')")
    await pg.wait_for_timeout(3000); await pg.close()
    # IndexedDB 非同步寫入；只在建立測試資料前等待初始存檔。逾期仍判定失敗。
    probe = await cx.new_page()
    await probe.goto(URL + 'index.icon.png?nc=%d' % time.time(), timeout=300000)
    ready_js = """async () => {
      const db = await new Promise((ok, no) => { const r = indexedDB.open('/userfs'); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
      try {
        if (!db.objectStoreNames.contains('FILE_DATA')) return false;
        const keys = await new Promise((ok, no) => { const r = db.transaction('FILE_DATA', 'readonly').objectStore('FILE_DATA').getAllKeys(); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
        return keys.some(k => typeof k === 'string' && k.endsWith('/save.json'));
      } finally { db.close(); }
    }"""
    ready = False
    for attempt in range(60):
        if await probe.evaluate(ready_js):
            ready = True
            break
        await probe.wait_for_timeout(500)
    await probe.close()
    if not ready:
        raise RuntimeError('初始存檔 30 秒內未寫入 IndexedDB')
    if attempt:
        print('等待 IndexedDB 初始存檔', name, attempt * 0.5, '秒', flush=True)
    s = await stored(json.dumps(OLD)); check('audio_pref_v2' not in s and s['muted'], '舊存檔寫入失敗')

    # 2. 重新載入：第一下真實點擊就要出聲（點擊前不可 evaluate，會被當成手勢）
    pg = await game(); await tap_xy(pg, W // 2, 3); await close_notice(pg)
    data['rms_after_migration'] = await rms(pg)
    st = await pg.evaluate('__ch.state()')
    data['migrated'] = {k: st[k] for k in ('music_off', 'muted', 'volume', 'audio_pref_v2', 'best', 'persona')}
    check(data['rms_after_migration'] > 0.01, '遷移後主選單 BGM 沒聲音')
    check(st['music_off'] is False and st['muted'] is False and abs(st['volume'] - 0.8) < 1e-6 and st['audio_pref_v2'] is True, '音訊偏好沒有遷移')
    check(st['best'] == BEST, '成績遺失')
    data['stars'] = st.get('stars')
    check(st.get('stars') == 9, '舊獎章沒有換算成星數（S=3、A=2、B=1，應為 9）')
    # 暫時關音效（連同廚房環境音），確認剩下的 BGM 本身有聲音，再開回來
    await tap(pg, 'mute'); await pg.wait_for_timeout(800)
    data['rms_bgm_only'] = await rms(pg)
    check(data['rms_bgm_only'] > 0.01, '只剩 BGM 時沒聲音')
    await tap(pg, 'mute'); await pg.wait_for_timeout(5000)
    check((await pg.evaluate('__ch.state()'))['muted'] is False, '音效開不回來'); await pg.close()
    s = await stored(); data['stored_after_migration'] = s
    check(s['audio_pref_v2'] is True and s['muted'] is False and s['music_off'] is False and s['best'] == BEST and s['mode'] == 'battle' and s['last_dish'] == 1, '遷移結果沒有寫回存檔')
    check(s.get('last_dish_id') == 'steak', '舊 last_dish 索引沒有對應到料理代號')

    # 3. 玩家手動關音樂 → 重整後維持關閉
    pg = await game(); await tap_xy(pg, W // 2, 3); await close_notice(pg); await pg.wait_for_timeout(500)
    await tap(pg, 'music'); await pg.wait_for_timeout(3000)
    check((await pg.evaluate('__ch.state()'))['music_off'] is True, '音樂鍵無效'); await pg.close()
    pg = await game(); await tap_xy(pg, W // 2, 3); await close_notice(pg); await pg.wait_for_timeout(1500)
    data['rms_music_off_reload'] = await rms(pg)
    st = await pg.evaluate('__ch.state()')
    data['after_reload'] = {k: st[k] for k in ('music_off', 'muted', 'volume', 'audio_pref_v2', 'best')}
    check(st['music_off'] is True and st['audio_pref_v2'] is True, '重整後音樂關沒有保留')
    await tap(pg, 'mute'); await pg.wait_for_timeout(1500)   # 再關音效：若配樂真的關閉就應全靜音
    data['rms_music_off_sfx_off'] = await rms(pg, 2.0)
    check(data['rms_music_off_sfx_off'] < 0.001, '音樂關仍有配樂')
    check(st['best'] == BEST, '成績遺失（重整後）')
    check(not errs, 'console errors')
    await cx.close()
    return dict(device=name, fails=fails, errors=errs[:10], data=data)

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', headless=True,
            ignore_default_args=['--autoplay-policy=no-user-gesture-required'],
            args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--autoplay-policy=document-user-activation-required'])
        out = []
        for name, kw in [('desktop', dict(viewport=dict(width=1280, height=800))),
                         ('fold', dict(viewport=dict(width=344, height=882), has_touch=True, is_mobile=True, device_scale_factor=2))]:
            r = await run(b, name, kw); out.append(r); print(json.dumps(r, ensure_ascii=False), flush=True)
        await b.close()
    if len(sys.argv) > 2: json.dump(out, open(sys.argv[2], 'w'), ensure_ascii=False, indent=1)
    bad = [r['device'] for r in out if r['fails']]
    print('MIGRATE QA', 'FAILED ' + str(bad) if bad else 'PASS')
    sys.exit(1 if bad else 0)
asyncio.run(main())
