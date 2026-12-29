import asyncio, sys, time, os, json
from playwright.async_api import async_playwright
BASE = sys.argv[1]; OUT = sys.argv[2]; os.makedirs(OUT, exist_ok=True)
SIZES = {'desk': (1280, 800), 'cover': (344, 882), 'se': (375, 667), 'fold': (884, 1104)}
R = []
def chk(name, cond, info=''):
    R.append((name, bool(cond))); print(('PASS ' if cond else 'FAIL ') + name, info, flush=True)
async def boot(pg):
    await pg.wait_for_function('window.__ch !== undefined', timeout=180000)
    for _ in range(40):
        await pg.wait_for_timeout(250)
        if (await pg.evaluate('__ch.state()'))['notice_open']: break
    await pg.wait_for_timeout(600)
async def st(pg): return await pg.evaluate('__ch.state()')
async def press(pg, i, t=400):
    await pg.evaluate("__ch.press('%s')" % i); await pg.wait_for_timeout(t)
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', headless=True, args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
        # PWA files
        pg0 = await b.new_page()
        for f in ['manifest.webmanifest', 'sw.js', 'icon-192.png', 'icon-512.png']:
            r = await pg0.request.get(BASE.rsplit('/', 1)[0] + '/' + f)
            chk('pwa file ' + f, r.status == 200, r.status)
        man = await (await pg0.request.get(BASE.rsplit('/', 1)[0] + '/manifest.webmanifest')).json()
        chk('manifest start_url relative', man.get('start_url', '').startswith('./'), man.get('start_url'))
        await pg0.close()
        for name, (w, h) in SIZES.items():
            ctx = await b.new_context(viewport={'width': w, 'height': h}, accept_downloads=True)
            pg = await ctx.new_page(); errs = []
            pg.on('console', lambda m: errs.append(m.text) if m.type == 'error' else None)
            pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(BASE + '?nc=%d' % time.time()); await boot(pg)
            s = await st(pg)
            chk(name + ' new player notice auto', s['notice_open'])
            await pg.screenshot(path=f'{OUT}/{name}_notice_auto.png')
            sw = await pg.evaluate("navigator.serviceWorker ? navigator.serviceWorker.getRegistration().then(r => !!r) : false")
            chk(name + ' service worker registered', sw)
            ml = await pg.evaluate("!!document.querySelector('link[rel=manifest]')")
            chk(name + ' manifest linked', ml)
            await press(pg, 'notice_close')
            chk(name + ' notice closed', not (await st(pg))['notice_open'])
            await pg.reload(); await boot(pg)
            chk(name + ' closed notice not auto again', not (await st(pg))['notice_open'])
            await press(pg, 'notice_open')
            chk(name + ' notice reopen from menu', (await st(pg))['notice_open'])
            await pg.screenshot(path=f'{OUT}/{name}_notice_reopen.png')
            await press(pg, 'notice_tab_notice')
            await pg.screenshot(path=f'{OUT}/{name}_notice_tab2.png')
            await press(pg, 'notice_close')
            # language persistence immediate reload
            await press(pg, 'lang_en', 50); await pg.reload(); await boot(pg)
            chk(name + ' en kept after immediate reload', (await st(pg))['lang'] == 'en')
            await pg.screenshot(path=f'{OUT}/{name}_menu_en.png')
            await press(pg, 'lang_zh', 0); await pg.reload(); await boot(pg)
            chk(name + ' zh kept after immediate reload', (await st(pg))['lang'] == 'zh')
            # save export
            await press(pg, 'save_open')
            await pg.screenshot(path=f'{OUT}/{name}_save_panel.png')
            try:
                async with pg.expect_download(timeout=15000) as dl:
                    await pg.evaluate("__ch.press('save_export')")
                d = await dl.value
                path = f'{OUT}/{name}_export.json'; await d.save_as(path)
                data = json.load(open(path))
                chk(name + ' save export valid json', isinstance(data, dict), d.suggested_filename)
            except Exception as e:
                chk(name + ' save export valid json', False, str(e)[:80])
            # import invalid
            bad = f'{OUT}/bad.json'; open(bad, 'w').write('{"hello": 1}')
            try:
                async with pg.expect_file_chooser(timeout=10000) as fc:
                    await pg.evaluate("__ch.press('save_import')")
                await (await fc.value).set_files(bad); await pg.wait_for_timeout(1200)
                s = await st(pg)
                chk(name + ' invalid import rejected', not s.get('import_pending'), s.get('save_msg'))
                await pg.screenshot(path=f'{OUT}/{name}_import_bad.png')
            except Exception as e:
                chk(name + ' invalid import rejected', False, str(e)[:80])
            # import valid -> confirm
            try:
                good = f'{OUT}/{name}_export.json'
                g = json.load(open(good)); g['lang'] = 'en'
                gp = f'{OUT}/{name}_import_en.json'; json.dump(g, open(gp, 'w'))
                async with pg.expect_file_chooser(timeout=10000) as fc:
                    await pg.evaluate("__ch.press('save_import')")
                await (await fc.value).set_files(gp); await pg.wait_for_timeout(1200)
                s = await st(pg)
                chk(name + ' valid import asks confirm', s.get('import_pending'))
                await pg.screenshot(path=f'{OUT}/{name}_import_confirm.png')
                await press(pg, 'import_no')
                chk(name + ' import cancel keeps lang', (await st(pg))['lang'] == 'zh')
                async with pg.expect_file_chooser(timeout=10000) as fc:
                    await pg.evaluate("__ch.press('save_import')")
                await (await fc.value).set_files(gp); await pg.wait_for_timeout(1200)
                await press(pg, 'import_yes', 800)
                chk(name + ' import confirmed applies', (await st(pg))['lang'] == 'en')
                await press(pg, 'lang_zh')
            except Exception as e:
                chk(name + ' valid import flow', False, str(e)[:100])
            await press(pg, 'save_close')
            s = await st(pg)
            if s.get('save_panel'): await press(pg, 'save_open')
            # pause
            await press(pg, 'mode_tutorial'); await press(pg, 'dish2', 800)
            await press(pg, 'pause')
            chk(name + ' pause button', (await st(pg))['paused'])
            await pg.screenshot(path=f'{OUT}/{name}_pause.png')
            await press(pg, 'pause_quit')
            chk(name + ' leave asks confirm', (await st(pg)).get('confirm_quit'))
            await pg.screenshot(path=f'{OUT}/{name}_quit_confirm.png')
            await press(pg, 'quit_no')
            s = await st(pg)
            chk(name + ' cancel leave stays in round', s['screen'] == 'play')
            if s['paused']: await press(pg, 'pause_resume')
            chk(name + ' resume', not (await st(pg))['paused'])
            await pg.evaluate("window.dispatchEvent(new Event('blur')); document.dispatchEvent(new Event('visibilitychange'))")
            await pg.wait_for_timeout(500)
            # auto pause on hidden: emulate via CDP
            cdp = await ctx.new_cdp_session(pg)
            await pg.evaluate("Object.defineProperty(document, 'hidden', {configurable: true, get: () => true}); Object.defineProperty(document, 'visibilityState', {configurable: true, get: () => 'hidden'}); window.__chHiddenFlag = 1")
            await pg.wait_for_timeout(600)
            chk(name + ' auto pause when hidden', (await st(pg))['paused'])
            await pg.evaluate("Object.defineProperty(document, 'hidden', {configurable: true, get: () => false}); Object.defineProperty(document, 'visibilityState', {configurable: true, get: () => 'visible'}); document.dispatchEvent(new Event('visibilitychange'))")
            s = await st(pg)
            if s['paused']: await press(pg, 'pause_resume')
            await press(pg, 'pause'); await press(pg, 'pause_quit'); await press(pg, 'quit_yes', 600)
            chk(name + ' confirm leave returns menu', (await st(pg))['screen'] == 'title')
            # time attack countdown text: screenshot
            await press(pg, 'mode_timeattack'); await press(pg, 'dish0', 800)
            await pg.screenshot(path=f'{OUT}/{name}_ta.png')
            await press(pg, 'back'); await pg.wait_for_timeout(300)
            if (await st(pg)).get('confirm_quit'): await press(pg, 'quit_yes')
            chk(name + ' no console errors', not errs, errs[:3])
            await ctx.close()
        await b.close()
    print('TOTAL', sum(1 for _, ok in R if ok), '/', len(R))
    return bool(R) and all(ok for _, ok in R)
sys.exit(0 if asyncio.run(main()) else 1)
