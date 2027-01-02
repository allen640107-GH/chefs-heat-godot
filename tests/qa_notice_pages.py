"""公告欄逐頁檢查 + 7天過濾檢查：
- 依實際頁數停止，檢查每頁文字在黑板內、不重疊按鈕/裝飾/日期
- 檢查 7 天內（今日）、剛好 7 天邊界（2027-01-04：12-28 顯示、12-24 隱藏）、超過 7 天（2027-01-05：更新空狀態、公告分頁仍顯示）
- 覆蓋電腦、Fold 外螢幕、iPhone SE × 中文、英文
"""
import asyncio, os, sys
from playwright.async_api import async_playwright

URL = sys.argv[1]
OUT = sys.argv[2]
os.makedirs(OUT, exist_ok=True)
SIZES = [('desk', 1280, 720), ('cover', 344, 882), ('se', 375, 667), ('fold', 768, 900)]

ZH_WORDS = [
    '大廚', '皺眉', '搖頭', '鼓掌', '擺盤', '動畫', '分享', '成果圖', '實戰', '客人', '點單', '達成', '就有', '小費',
    '後段', '章節', '油爆', '起火', '鍋蓋', '關火', '處理', '寫實', '火候', '食物', '加熱', '上色', '焦脆', '可見',
    '油泡', '蒸氣', '黑煙', '新增', '翻面', '淋油', '翻炒', '壓煎', '手勢', '按鈕', '仍可用', '可用', '滋滋聲', '變大',
    '快燒焦', '燒焦', '換成', '警示聲', '道菜', '香煎', '豆腐', '蔥油餅', '糖醋', '排骨', '焦糖', '烤布蕾', '全部',
    '菜色', '難度', '重排', '標示', '舊存檔', '自動', '保留', '修正', '公告', '缺字', '改善', '直式', '讀取', '畫面',
    '中英文', '切換', '公告欄', '暫停', '確認', '存檔', '匯出', '匯入', '補齊', '溫柔', '師父', '英文', '配音', '加快',
    '載入', '放大', '手機', '字體', '街機版', '限時', '挑戰', '星級', '解鎖', '鍋具', '黑鐵鍋', '養鍋', '結局', '玩家',
    '小提醒', '提醒', '關閉', '不再', '跳出', '想再看', '選單', '裝置', '進度', '再到', '新裝置',
]

def check_words_and_pages(qa, tag, lang):
    probs = []
    texts = qa.get('texts', [])
    for t in texts:
        if t[0] == 'head' and ('(cont.)' in t[5] or '（續）' in t[5]):
            probs.append(f'{tag}: 公告溢出到第二頁 head={t[5]}')
    if lang == 'zh':
        lines = [t[5].strip() for t in texts if t[0] == 'line']
        for a, b in zip(lines, lines[1:]):
            if not a or not b or b.startswith('•'):
                continue
            for w in ZH_WORDS:
                for k in range(1, len(w)):
                    if a.endswith(w[:k]) and b.startswith(w[k:]):
                        probs.append(f'{tag}: 中文詞「{w}」跨行拆開 ({a[-6:]} | {b[:6]})')
    return probs

def overlap(a, b, pad=2.0):
    return (a[0] + pad < b[0] + b[2] and a[0] + a[2] - pad > b[0] and
            a[1] + pad < b[1] + b[3] and a[1] + a[3] - pad > b[1])

def inside(t, bd, pad=2.0):
    return (t[0] >= bd[0] - pad and t[1] >= bd[1] - pad and
            t[0] + t[2] <= bd[0] + bd[2] + pad and t[1] + t[3] <= bd[1] + bd[3] + pad)

def check_layout(qa, tag):
    probs = []
    if not qa or not qa.get('board'):
        return [f'{tag}: missing notice_qa']
    bd = qa['board']
    btns = qa.get('buttons', [])
    decor = qa.get('decor', [])
    texts = qa.get('texts', [])
    date_boxes = [t for t in texts if t[0] == 'date']
    for t in texts:
        kind, x, y, w, h, s = t[0], t[1], t[2], t[3], t[4], t[5]
        box = [x, y, w, h]
        if not inside(box, bd, pad=4.0):
            probs.append(f'{tag}: {kind}「{s[:14]}」超出黑板 box={[round(v) for v in box]} bd={[round(v) for v in bd]}')
        for b in btns:
            if overlap(box, b[1:5], pad=2.0):
                probs.append(f'{tag}: {kind}「{s[:14]}」重疊按鈕 {b[0]}')
        if decor and overlap(box, decor, pad=2.0):
            probs.append(f'{tag}: {kind}「{s[:14]}」重疊裝飾')
        if kind != 'date':
            for db in date_boxes:
                if overlap(box, db[1:5], pad=1.0):
                    probs.append(f'{tag}: {kind}「{s[:14]}」重疊日期')
    return probs

async def boot(pg, lang):
    await pg.goto(URL, wait_until='domcontentloaded')
    await pg.wait_for_function('() => window.__ch && window.__ch.state().screen', timeout=45000)
    await pg.evaluate(f"() => {{ window.__ch.qa({{lang:'{lang}', notice_seen:'', now_date:''}}); }}")
    await pg.reload(wait_until='domcontentloaded')
    await pg.wait_for_function('() => window.__ch && window.__ch.state().screen', timeout=45000)
    try:
        await pg.wait_for_function('() => window.__ch && window.__ch.state().notice_open === true', timeout=8000)
    except Exception:
        pass
    await asyncio.sleep(0.4)

async def main():
    fails, errs = [], []
    def chk(cond, msg):
        print(('PASS' if cond else 'FAIL'), msg)
        if not cond: fails.append(msg)

    async with async_playwright() as p:
        br = await p.chromium.launch(headless=True, args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-webgl'])
        for sname, w, h in SIZES:
            for lang in ('zh', 'en'):
                ctx = await br.new_context(viewport={'width': w, 'height': h}, device_scale_factor=2 if w < 500 else 1)
                pg = await ctx.new_page()
                pg.on('console', lambda m: errs.append(f'{sname}_{lang}: {m.text}') if m.type == 'error' else None)
                pg.on('pageerror', lambda e: errs.append(f'{sname}_{lang} PAGEERR: {e}'))
                await boot(pg, lang)
                st = await pg.evaluate('() => window.__ch.state()')
                chk(st.get('notice_open') == True, f'{sname}_{lang} 自動跳出公告欄')

                # 1) 7天內（正常今日）：驗證近 7 天更新都在（v2.3、v2.2、v2.1），超過 7 天的 v2.0 隱藏 + 逐頁版面
                for tab in ('update', 'notice'):
                    await pg.evaluate(f"() => window.__ch.press('notice_tab_{tab}')")
                    await asyncio.sleep(0.25)
                    st = await pg.evaluate('() => window.__ch.state()')
                    qa = st.get('notice_qa') or {}
                    ids = qa.get('item_ids', [])
                    if tab == 'update':
                        chk('2027.01.02-1' in ids and '2027.01.01-1' in ids and '2026.12.28-2' in ids and '2026.12.28-1' in ids and '2026.12.24-v2.0' not in ids,
                            f'{sname}_{lang} 7天內顯示近7天更新 (ids={ids})')
                    else:
                        chk('2026.12.28-howto' in ids, f'{sname}_{lang} 公告分頁顯示 (ids={ids})')
                    total = int(qa.get('pages', 1))
                    chk(total == len(ids), f'{sname}_{lang}_{tab} 每則公告單頁顯示 ({total}頁 == {len(ids)}則)')
                    tab_probs = []
                    for i in range(1, total + 1):
                        st = await pg.evaluate('() => window.__ch.state()')
                        qa = st.get('notice_qa') or {}
                        await pg.screenshot(path=f'{OUT}/{sname}_{lang}_{tab}_p{i}.png')
                        tab_probs.extend(check_layout(qa, f'{sname}_{lang}_{tab}_p{i}'))
                        tab_probs.extend(check_words_and_pages(qa, f'{sname}_{lang}_{tab}_p{i}', lang))
                        if i < total:
                            await pg.evaluate("() => window.__ch.press('notice_next')")
                            await asyncio.sleep(0.25)
                    chk(len(tab_probs) == 0, f'{sname}_{lang}_{tab} 逐頁版面 ({total}頁)' + ('' if not tab_probs else ' -> ' + '; '.join(tab_probs[:3])))

                # 2) 剛好 7 天邊界：2027-01-08（v2.3 2027-01-01 剛好 7 天應顯示；2026-12-28 已 11 天應隱藏）
                await pg.evaluate("() => { window.__ch.qa({now_date:'2027-01-08'}); window.__ch.press('notice_tab_update'); }")
                await asyncio.sleep(0.3)
                st = await pg.evaluate('() => window.__ch.state()')
                qa = st.get('notice_qa') or {}
                ids7 = qa.get('item_ids', [])
                await pg.screenshot(path=f'{OUT}/{sname}_{lang}_day7_boundary.png')
                probs7 = check_layout(qa, f'{sname}_{lang}_day7')
                chk('2027.01.02-1' in ids7 and '2027.01.01-1' in ids7 and '2026.12.28-2' not in ids7 and '2026.12.24-v2.0' not in ids7 and len(probs7) == 0,
                    f'{sname}_{lang} 剛好7天邊界 (ids={ids7})' + ('' if not probs7 else ' -> ' + '; '.join(probs7[:2])))

                # 3) 超過 7 天：2027-01-10（v2.4 已 8 天，全部過期 -> 顯示空狀態；公告分頁仍正常）
                await pg.evaluate("() => { window.__ch.qa({now_date:'2027-01-10'}); window.__ch.press('notice_tab_update'); }")
                await asyncio.sleep(0.3)
                st = await pg.evaluate('() => window.__ch.state()')
                qa = st.get('notice_qa') or {}
                ids8 = qa.get('item_ids', [])
                await pg.screenshot(path=f'{OUT}/{sname}_{lang}_day8_empty.png')
                probs8 = check_layout(qa, f'{sname}_{lang}_day8')
                empty_texts = [t[5] for t in qa.get('texts', []) if t[0] == 'empty']
                chk(len(ids8) == 0 and qa.get('pages') == 0 and len(empty_texts) > 0 and len(probs8) == 0,
                    f'{sname}_{lang} 超過7天空狀態 (ids={ids8}, text={empty_texts})' + ('' if not probs8 else ' -> ' + '; '.join(probs8[:2])))

                # 確認「公告」分頁不受 7 天更新過期影響
                await pg.evaluate("() => window.__ch.press('notice_tab_notice')")
                await asyncio.sleep(0.25)
                st = await pg.evaluate('() => window.__ch.state()')
                qa_n = st.get('notice_qa') or {}
                chk('2026.12.28-howto' in qa_n.get('item_ids', []), f'{sname}_{lang} 超過7天公告分頁仍保留')

                # 還原時間
                await pg.evaluate("() => window.__ch.qa({now_date:''})")
                await ctx.close()
        await br.close()
    chk(len(errs) == 0, f'console/pageerror ({len(errs)})' + ('' if not errs else ' -> ' + '; '.join(errs[:3])))
    print(f'SUMMARY: {len(fails)} fails')
    sys.exit(1 if fails else 0)

asyncio.run(main())
