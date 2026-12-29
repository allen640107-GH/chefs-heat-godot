#!/usr/bin/env python3
"""v2.2 舊存檔遷移 QA：python3 tests/qa_migrate_v22.py URL
寫入 v2.1 存檔（含成績、限時紀錄、鍋具、養鍋），重新載入後確認：
成績／星星／限時紀錄跟著原本的菜、鍋具與養鍋保留、舊版已解鎖的隱藏菜／黃金鍋／結局不收回、存檔沒有被刪除。"""
import asyncio, json, sys, time
from playwright.async_api import async_playwright
URL = sys.argv[1]
OLD_MAIN = ['egg','scramble','greens','steak','salmon','gyoza','shrimp','chicken','teriyaki','sanbei']
NEW_ORDER = ['egg','greens','scramble','tofu','shrimp','scallion','salmon','gyoza','teriyaki','steak','chicken','ribs','sanbei','brulee','pork_belly']
IDB_PUT = """async (put) => {
  const db = await new Promise((ok, no) => { const r = indexedDB.open('/userfs'); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
  const req = r => new Promise((ok, no) => { r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
  const store = m => db.transaction('FILE_DATA', m).objectStore('FILE_DATA');
  const keys = await req(store('readonly').getAllKeys());
  const key = keys.find(k => String(k).endsWith('save.json')) || keys[0];
  if (key === undefined) throw new Error('no save key ' + JSON.stringify(keys));
  const rec = await req(store('readonly').get(key));
  rec.contents = new TextEncoder().encode(put); rec.timestamp = new Date();
  await req(store('readwrite').put(rec, key));
  try { localStorage.removeItem('chefs_heat_save'); } catch (e) {}
  db.close(); return true;
}"""

CASES = {
  # 舊版主線 10 道全 B（10★）：舊規則下隱藏菜、黃金鍋、結局都已解鎖
  'old_all_clear': {"version": 2, "audio_pref_v2": True, "persona": "gentle", "mode": "battle", "last_dish_id": "salmon",
     "best": {k + '_battle': 'B' for k in OLD_MAIN}, "pan": "gold", "wok_clears": 4, "finale_seen": False,
     "ta": {"steak": {"time": 60, "score": 1500}}},
  # 部分進度：成績、星星、鍋具保留
  'partial': {"version": 2, "audio_pref_v2": True, "persona": "toxic", "mode": "tutorial", "last_dish_id": "shrimp",
     "best": {"egg_tutorial": "S", "steak_battle": "A", "shrimp_tutorial": "S", "pork_belly_battle": "A"}, "pan": "iron_wok", "wok_clears": 2,
     "ta": {"shrimp": {"time": 40, "score": 1800}}},
}

async def main():
    fails = []
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', headless=True, args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        for name, save in CASES.items():
            cx = await b.new_context(viewport={'width': 1280, 'height': 800}); errs = []
            pg = await cx.new_page()
            pg.on('console', lambda m: errs.append(m.text) if m.type == 'error' else None)
            pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(URL + '?nc=%d' % time.time()); await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
            await pg.wait_for_timeout(2500); await pg.close()
            sp = await cx.new_page(); await sp.goto(URL.replace('index.html', 'index.icon.png') + '?nc=%d' % time.time())
            await sp.evaluate("(t) => { localStorage.setItem('chefs_heat_save', t); }", json.dumps(save)); await sp.close()
            pg = await cx.new_page()
            pg.on('console', lambda m: errs.append(m.text) if m.type == 'error' else None)
            pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(URL + '?nc=%d' % time.time()); await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
            await pg.wait_for_timeout(3000)
            st = await pg.evaluate('__ch.state()')
            def ck(c, m):
                print(('ok  ' if c else 'FAIL') + f' {name}: {m}')
                if not c: fails.append(name + ' ' + m)
            ck(st['dish_ids'] == NEW_ORDER, f"排序 {st['dish_ids']}")
            ck(st['best'] == save['best'], f"成績保留 {st['best']}")
            ck(st['ta'] == save['ta'], f"限時紀錄保留 {st['ta']}")
            ck(st['wok_clears'] == save['wok_clears'], f"養鍋保留 {st['wok_clears']}")
            ck(st['pan'] == save['pan'], f"鍋具保留 {st['pan']}")
            exp_stars = sum({'S': 3, 'A': 2, 'B': 1}.get(max([v for k, v in save['best'].items() if k.startswith(d + '_')] or [''], key=lambda g: {'S':3,'A':2,'B':1}.get(g, 0)), 0) for d in set(k.rsplit('_', 1)[0] for k in save['best']))
            ck(st['stars'] == exp_stars, f"星星 {st['stars']} 應為 {exp_stars}")
            if name == 'old_all_clear':
                ck(st['hidden'], '舊版全通關：隱藏菜仍解鎖')
                ck(st['pan'] == 'gold', '舊版全通關：黃金鍋仍可用')
                # 等待自動公告出現並關閉，再確認選單畫面；有時限，逾時仍失敗。
                appeared = False
                for _ in range(60):
                    if (await pg.evaluate('__ch.state()')).get('notice_open'):
                        appeared = True
                        break
                    await pg.wait_for_timeout(250)
                ck(appeared, '舊版全通關：新公告自動跳出')
                if appeared:
                    await pg.evaluate("__ch.press('notice_close')")
                bt = []
                for _ in range(60):
                    bt = [x['id'] for x in await pg.evaluate('__ch.buttons()')]
                    now = await pg.evaluate('__ch.state()')
                    if not now.get('notice_open') and 'notice_close' not in bt and 'finale_replay' in bt:
                        break
                    await pg.wait_for_timeout(250)
                ck('finale_replay' in bt, f'舊版全通關：通關回顧仍在 {bt}')
            else:
                ck(not st['hidden'], '部分進度：隱藏菜仍未解鎖')
            ck(not errs, f'console errors {errs[:3]}')
            await cx.close()
        await b.close()
    print('MIGRATE V22', 'PASS' if not fails else f'FAIL {fails}')
    sys.exit(1 if fails else 0)
asyncio.run(main())
