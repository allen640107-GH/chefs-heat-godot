#!/usr/bin/env python3
"""真實音訊輸出 QA：python3 tests/qa_audio_rms.py <URL> [輸出.json]
在喇叭輸出前插入 AnalyserNode 量 PCM RMS（不是看 Godot 內部狀態）。
桌機 1280x800、手機觸控 344x882 與 375x667；以真實點擊／觸控操作，自動播放政策設為需要使用者手勢。"""
import asyncio, sys, time, json, os
from playwright.async_api import async_playwright
URL = sys.argv[1]
JS = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "qa_audio_probe.js")).read()
DEVICES = [("desktop_1280x800", dict(viewport={"width": 1280, "height": 800})),
           ("fold_344x882", dict(viewport={"width": 344, "height": 882}, is_mobile=True, has_touch=True, device_scale_factor=2)),
           ("se_375x667", dict(viewport={"width": 375, "height": 667}, is_mobile=True, has_touch=True, device_scale_factor=2))]

async def run(b, name, kw):
    cx = await b.new_context(**kw); pg = await cx.new_page()
    errs = []; fails = []; data = {}
    pg.on("console", lambda m: errs.append(m.text[:300]) if m.type == "error" else None)
    pg.on("pageerror", lambda e: errs.append("pageerror " + str(e)))
    pg.on("response", lambda r: errs.append("HTTP %d %s" % (r.status, r.url)) if r.status >= 400 and "favicon" not in r.url else None)
    await pg.add_init_script(JS)
    # 不可先呼叫 evaluate（Playwright 的 evaluate 會被視為使用者手勢），改等引擎的 console 訊息
    async with pg.expect_console_message(lambda m: "OpenGL" in m.text, timeout=300000):
        await pg.goto(URL + "?nc=%d" % time.time(), timeout=300000)
    await pg.wait_for_timeout(int(os.environ.get("LOAD_WAIT", "30")) * 1000)
    W = kw["viewport"]["width"]; touch = kw.get("has_touch", False)

    async def tap_xy(x, y):
        if touch: await pg.touchscreen.tap(x, y)
        else: await pg.mouse.click(x, y)

    async def state(): return await pg.evaluate("__ch.state()")

    async def tap(bid, wait=350):
        bt = await pg.evaluate("__ch.buttons()"); st = await state(); k = W / st["vw"]
        d = [x for x in bt if x["id"] == bid and x["enabled"]]
        if not d: fails.append("找不到按鈕 " + bid); return
        d = d[0]
        await tap_xy((d["x"] + d["w"] / 2) * k, (d["y"] + d["h"] / 2) * k)
        await pg.wait_for_timeout(wait)

    async def rms(label, sec=3.0):
        t = await pg.evaluate("performance.now()")
        await pg.wait_for_timeout(int(sec * 1000))
        r = await pg.evaluate("""t => { const a = __probe.samples.filter(s => s[0] >= t); const v = a.map(s => s[1]);
            return {n: v.length, mean: +(v.reduce((x, y) => x + y, 0) / v.length).toFixed(5), max: +Math.max(...v).toFixed(5),
                    peak: +Math.max(...a.map(s => s[2])).toFixed(4)} }""", t)
        data[label] = r
        return r

    def check(cond, msg):
        if not cond: fails.append(msg)

    # 1. 首次真實手勢
    await tap_xy(W // 2, 3)
    pre = await pg.evaluate("__probe.first")
    data["first_gesture"] = pre
    data["ctx"] = await pg.evaluate("__probe.ctx.map(c => ({state: c.state, sr: c.sampleRate}))")
    data["worklets"] = await pg.evaluate("__probe.worklets")
    check(len(data["ctx"]) >= 1 and all(c["state"] == "running" for c in data["ctx"]), "手勢後 AudioContext 不是 running")

    # 2. 主選單配樂
    r = await rms("title_bgm", 5)
    check(r["mean"] > 0.005, "主選單 BGM RMS 不足")

    # 主選單開關矩陣（真實點按）
    await tap("music"); await pg.wait_for_timeout(1200)
    await rms("title_music_off_sfx_only", 2)
    await tap("mute"); await pg.wait_for_timeout(600)
    r = await rms("title_both_off", 2); check(r["max"] < 0.0005, "兩者全關仍有聲音")
    await tap("music"); await pg.wait_for_timeout(1500)
    r = await rms("title_sfx_off_bgm_only", 3); check(r["mean"] > 0.005, "關音效後 BGM 沒聲音")
    await tap("mute"); await pg.wait_for_timeout(600)

    # 重新整理後：「音效關」的存檔（含舊版存檔 muted=true）不可讓配樂跟著靜音
    await tap("mute")
    await pg.wait_for_timeout(1000)
    async with pg.expect_console_message(lambda m: "OpenGL" in m.text, timeout=300000):
        await pg.reload(timeout=300000)
    await pg.wait_for_function("window.__ch !== undefined", timeout=300000)
    await pg.wait_for_timeout(2000)
    await tap_xy(W // 2, 3)
    st = await state()
    data["after_reload"] = {k: st[k] for k in ("muted", "music_off", "volume")}
    check(st["muted"] and not st["music_off"], "重整後開關狀態沒有保留")
    r = await rms("reload_sfx_off_bgm", 5); check(r["mean"] > 0.005, "重整後（音效關）BGM 沒聲音")
    for _ in range(3): await tap("vol")   # 大→中→關→大
    st = await state(); check(st["muted"] and st["volume"] > 0.6, "調音量改到了音效開關")
    await tap("mute"); await pg.wait_for_timeout(600)

    # 3. 實戰：香煎厚切牛排（關掉配樂，單獨量配音／音效）
    await tap("music")
    await tap("mode_battle")
    await tap("tab1", 400)   # 牛排在第 2 章
    await tap("dish3", 250)
    if (await state())["screen"] != "play": await tap("dish3", 250)
    st = await state(); check(st["screen"] == "play", "沒有進入關卡")
    r = await rms("play_enter_voice_sfx", 2.5); check(r["max"] > 0.01, "進關卡配音／音效沒聲音")
    data["voice_playing_at_enter"] = st["voice_playing"]
    await tap("heat4", 0)
    r = await rms("ignite_sfx", 1.0); check(r["max"] > 0.01, "開火音效沒聲音")
    await pg.evaluate("__ch.step(12)")
    r = await rms("sizzle", 2.5); check(r["mean"] > 0.01, "滋滋聲沒聲音")
    await tap("flip", 0)
    r = await rms("flip_sfx_voice", 2.0); check(r["max"] > 0.01, "翻面沒聲音")
    await pg.evaluate("__ch.step(2.5)")
    await tap("heat2")
    await tap("butter", 0)
    r = await rms("butter_sfx_voice", 2.0); check(r["max"] > 0.01, "下奶油沒聲音")
    await pg.evaluate("__ch.step(3.5)")
    # 4. 結算（配樂關：結算配音＋評級音效）
    await tap("serve", 300)
    r = await rms("result_voice_sfx", 3.0); check(r["max"] > 0.01, "結算配音／音效沒聲音")
    data["result_grade"] = (await state()).get("result", {}).get("grade")

    # 結算短曲：只開配樂（關音效）
    await pg.evaluate("__ch.press('back')"); await pg.wait_for_timeout(300)
    await pg.evaluate("__ch.press('music'); __ch.press('mute')"); await pg.wait_for_timeout(300)
    for label, steps in [("result_success_jingle", [("heat4", 12), ("flip", 2.5), ("heat2", 0), ("butter", 3.5)]), ("result_fail_jingle", [("heat4", 2)])]:
        await pg.evaluate("__ch.press('dish3')"); await pg.wait_for_timeout(200)
        for act, sec in steps:
            await pg.evaluate("a => __ch.press(a)", act)
            if sec: await pg.evaluate("s => __ch.step(s)", sec)
        await pg.evaluate("__ch.press('serve')")
        await pg.wait_for_timeout(500)
        st = await state()
        data[label + "_grade"] = st.get("result", {}).get("grade")
        r = await rms(label, 2.5); check(r["mean"] > 0.005, label + " 沒聲音")
        await pg.evaluate("__ch.press('back')"); await pg.wait_for_timeout(1500)

    # 恢復音效；驗證音量「關」
    await pg.evaluate("__ch.press('mute')"); await pg.wait_for_timeout(1500)
    r = await rms("title_restored", 3); check(r["mean"] > 0.005, "恢復後 BGM 沒聲音")
    for _ in range(3):
        await tap("vol")
        if (await state())["volume"] <= 0: break
    await pg.wait_for_timeout(600)
    r = await rms("volume_off", 2); check(r["max"] < 0.0005, "音量關仍有聲音")
    await tap("vol"); await pg.wait_for_timeout(1000)
    r = await rms("volume_back", 3); check(r["mean"] > 0.003, "音量恢復後沒聲音")
    peak = await pg.evaluate("Math.max(...__probe.samples.map(s => s[2]))")
    data["peak_overall"] = round(max([peak] + [v["peak"] for v in data.values() if isinstance(v, dict) and "peak" in v]), 4)
    check(data["peak_overall"] <= 0.98, "峰值超過 0.98（破音）")
    data["ctx_end"] = await pg.evaluate("__probe.ctx.map(c => c.state)")
    data["sources_started"] = await pg.evaluate("__probe.starts.length")
    check(not errs, "console errors")
    await cx.close()
    return {"device": name, "fails": fails, "errors": errs[:10], "data": data}

async def main():
    out = []
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome", headless=True,
            ignore_default_args=["--autoplay-policy=no-user-gesture-required"],
            args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--autoplay-policy=document-user-activation-required"])
        only = os.environ.get("ONLY")
        for name, kw in DEVICES:
            if only and only not in name: continue
            r = await run(b, name, kw); out.append(r)
            print(json.dumps(r, ensure_ascii=False), flush=True)
        await b.close()
    if len(sys.argv) > 2: json.dump(out, open(sys.argv[2], "w"), ensure_ascii=False, indent=1)
    bad = [r["device"] for r in out if r["fails"]]
    print("AUDIO QA", "FAILED " + str(bad) if bad else "PASS")
    sys.exit(1 if bad else 0)
asyncio.run(main())
