extends RefCounted
## 公告欄（木框黑板）、暫停畫面、離開確認、存檔面板。由 main.gd 在 _draw() 最後呼叫。

static func data(m) -> Dictionary:
	return m.notice_data

static func version(m) -> String:
	if m.qa_notice_version != "":
		return m.qa_notice_version
	return str(data(m).get("version", ""))

static func items(m, cat: String) -> Array:
	var out := []
	for n in data(m).get("notices", []):
		if str(n.get("category", "update")) == cat:
			out.append(n)
	return out

static func loc(m, n: Dictionary) -> Dictionary:
	return n.get("en" if m.lang == "en" else "zh", n.get("zh", {}))

# ---------- 語言雙選 ----------
static func lang_switch(m, r: Rect2, fs: int) -> void:
	m.rr(Rect2(r.position + Vector2(0, 4), r.size), Color(0, 0, 0, 0.5), r.size.y * 0.4)
	m.rr(r, Color(0.08, 0.05, 0.03, 0.95), r.size.y * 0.4, Color("d9a441"), 3)
	var half := r.size.x * 0.5
	var opts := [["lang_zh", "繁體中文", "zh"], ["lang_en", "English", "en"]]
	for i in range(2):
		var br := Rect2(r.position.x + i * half, r.position.y, half, r.size.y)
		var on: bool = m.lang == opts[i][2]
		m.buttons.append({"rect": br, "id": opts[i][0], "enabled": true})
		m.ui["btn_" + opts[i][0]] = br
		var inner := br.grow(-5)
		if on:
			m._glow(inner.grow(8), Color("ffd23a"), 0.45)
			m.rr(inner, Color("e0a020"), inner.size.y * 0.4, Color("fff1b0"), 3)
		var label: String = ("● " if on else "") + opts[i][1]
		var f: int = m._fit(label, fs, inner.size.x - 12, 18)
		m.txt_center(label, inner, f, Color("2a1400") if on else Color(1, 1, 1, 0.82), 0 if on else 4)

# ---------- 公告欄 ----------
static func board_rect(m) -> Rect2:
	var W: float = m.VS.x
	var H: float = m.VS.y
	var port: bool = m.layout_kind == "port"
	if port:
		# 直向：寬度撐滿，高度盡量拉長（中段黑板拉伸），讓大字一頁放更多內容
		var w := W - 8.0
		var h := minf(H - 12.0, w * 2.05)
		return Rect2((W - w) * 0.5, (H - h) * 0.5, w, h)
	var aspect := 1025.0 / 752.0
	var h := H - 16.0
	var w := h * aspect
	if w > W - 12.0:
		w = W - 12.0
		h = w / aspect
	return Rect2((W - w) * 0.5, (H - h) * 0.5, w, h)

# 直向黑板：上段（含廚師帽）與下段保持原比例，中段垂直拉伸
static func draw_tall(m, tex: Texture2D, br: Rect2, alpha: float) -> void:
	var ts := tex.get_size()
	var top_f := 0.24
	var bot_f := 0.12
	var k := br.size.x / ts.x
	var top_h := ts.y * top_f * k
	var bot_h := ts.y * bot_f * k
	if top_h + bot_h >= br.size.y:
		m.draw_texture_rect(tex, br, false, Color(1, 1, 1, alpha))
		return
	var col := Color(1, 1, 1, alpha)
	m.draw_texture_rect_region(tex, Rect2(br.position, Vector2(br.size.x, top_h)), Rect2(0, 0, ts.x, ts.y * top_f), col)
	m.draw_texture_rect_region(tex, Rect2(br.position + Vector2(0, top_h), Vector2(br.size.x, br.size.y - top_h - bot_h)), Rect2(0, ts.y * top_f, ts.x, ts.y * (1.0 - top_f - bot_f)), col)
	m.draw_texture_rect_region(tex, Rect2(br.position + Vector2(0, br.size.y - bot_h), Vector2(br.size.x, bot_h)), Rect2(0, ts.y * (1.0 - bot_f), ts.x, ts.y * bot_f), col)

static func draw_board(m) -> void:
	var W: float = m.VS.x
	var H: float = m.VS.y
	var port: bool = m.layout_kind == "port"
	m.buttons.clear()
	m.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.8))
	m.buttons.append({"rect": Rect2(0, 0, W, H), "id": "notice_block", "enabled": true})
	var k: float = clampf((m.t_anim - m.notice_t) / 0.28, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var br := board_rect(m)
	br.position.y += (1.0 - e) * 50.0
	var tex: Texture2D = m.tex["notice_board_tall" if port else "notice_board_wide"]
	var ins: Rect2
	if port:
		draw_tall(m, tex, br, e)
		var kk := br.size.x / 793.0
		var top_h := 1005.0 * 0.24 * kk
		var bot_h := 1005.0 * 0.12 * kk
		ins = Rect2(br.position.x + br.size.x * 0.135, br.position.y + top_h * 0.80, br.size.x * 0.73, br.size.y - top_h * 0.80 - bot_h * 0.95)
	else:
		m.draw_texture_rect(tex, br, false, Color(1, 1, 1, e))
		ins = Rect2(br.position + br.size * Vector2(0.105, 0.25), br.size * Vector2(0.79, 0.60))
	var pad := 6.0
	var x := ins.position.x + pad
	var w := ins.size.x - pad * 2
	var y := ins.position.y
	var tfs := 42 if port else 44
	m.txt_center(m.tr_("公告欄"), Rect2(x, y, w, tfs * 1.3), tfs, Color("ffe08a"), 6)
	y += tfs * 1.35
	var th := 60.0 if port else 56.0
	var tabs := [["notice_tab_update", "更新內容", "update"], ["notice_tab_notice", "公告", "notice"]]
	var tw := (w - 10) * 0.5
	for i in range(2):
		var tr_ := Rect2(x + i * (tw + 10), y, tw, th)
		var on: bool = m.notice_tab == tabs[i][2]
		m.buttons.append({"rect": tr_, "id": tabs[i][0], "enabled": true})
		m.rr(tr_, Color("b5761d") if on else Color(0.16, 0.14, 0.12, 0.9), 12, Color("ffe08a") if on else Color(1, 1, 1, 0.3), 3)
		var lab: String = m.tr_(tabs[i][1])
		m.txt_center(lab, tr_, m._fit(lab, 32, tw - 12, 22), Color.WHITE, 5)
	y += th + 12
	var ch := 76.0 if port else 68.0
	var close_r := Rect2(x + w * 0.12, ins.end.y - ch, w * 0.76, ch)
	var pages := paginate(m, items(m, m.notice_tab), w, port)
	var np := pages.size()
	var nav_h := 62.0 if np > 1 else 0.0
	var body := Rect2(x, y, w, close_r.position.y - 8 - nav_h - y)
	var pg: int = clampi(m.notice_page, 0, maxi(np - 1, 0))
	if np > 0:
		draw_page(m, pages[pg], body, port)
	else:
		m.txt_center(m.tr_("目前沒有公告"), body, 30, Color(1, 1, 1, 0.8), 4)
	if np > 1:
		var ny := close_r.position.y - 6 - nav_h + 4
		var bw := w * 0.26
		m._btn("notice_prev", Rect2(x, ny, bw, nav_h - 8), "上一頁", Color("5a4a40"), 28, pg > 0)
		m._btn("notice_next", Rect2(x + w - bw, ny, bw, nav_h - 8), "下一頁", Color("5a4a40"), 28, pg < np - 1)
		m.txt_center("%d / %d" % [pg + 1, np], Rect2(x + bw, ny, w - bw * 2, nav_h - 8), 30, Color("ffe08a"), 5)
	m._btn("notice_close", close_r, "關閉", Color("c0392b"), 40 if port else 38)
	m.ui["notice_close"] = close_r
	m.ui["notice_pages"] = np

# 把該分頁的公告排成頁：字級固定大字，放不下就換頁
static func paginate(m, list: Array, w: float, port: bool) -> Array:
	var tfs := 36
	var bfs := 31 if port else 30
	var br := board_rect(m)
	var ins_h: float = br.size.y * 0.60
	if port:
		var kk := br.size.x / 793.0
		ins_h = br.size.y - 1005.0 * 0.24 * kk * 0.80 - 1005.0 * 0.12 * kk * 0.95
	var tfs_title := 42 if port else 44
	var th := 60.0 if port else 56.0
	var ch := 76.0 if port else 68.0
	var avail_all := ins_h - tfs_title * 1.35 - th - 12 - 8 - ch
	var head_h := tfs * 1.25 + 4
	var built := []
	var total := 0
	for n in list:
		var L := loc(m, n)
		var lines := []
		for ln in L.get("lines", []):
			var wl: Array = m.wrap_lines("• " + str(ln), bfs, w - 8)
			for i in range(wl.size()):
				lines.append([wl[i], i == 0])
				total += 1
		built.append({"head": str(L.get("title", "")), "date": str(n.get("date", "")), "lines": lines})
	var multi: bool = built.size() > 1 or total * bfs * 1.3 + head_h * built.size() > avail_all
	var avail := avail_all - (62.0 if multi else 0.0) - head_h
	var fit := maxi(1, int(avail / (bfs * 1.3)))
	var out := []
	for p in built:
		var lines: Array = p["lines"]
		var i := 0
		var part := 0
		while i < lines.size() or part == 0:
			out.append({"head": p["head"], "date": p["date"], "lines": lines.slice(i, i + fit), "cont": part > 0, "tfs": tfs, "bfs": bfs})
			i += fit
			part += 1
	return out

static func draw_page(m, p: Dictionary, body: Rect2, port: bool) -> void:
	var tfs: int = p["tfs"]
	var bfs: int = p["bfs"]
	var y := body.position.y
	var head: String = str(p["head"]) + ("（續）" if p["cont"] and m.lang != "en" else (" (cont.)" if p["cont"] else ""))
	var date: String = "" if p["cont"] else str(p["date"])
	var dw: float = m._tw(date, bfs - 5) if date != "" else 0.0
	var hf: int = m._fit(head, tfs, body.size.x - dw - 20, 24)
	m.txt(head, Vector2(body.position.x + 2, y + tfs), hf, Color("ffd75a"), -1, HORIZONTAL_ALIGNMENT_LEFT, 5)
	if date != "":
		m.txt(date, Vector2(body.end.x - dw - 2, y + tfs * 0.95), bfs - 5, Color(1, 0.95, 0.8, 0.85), -1, HORIZONTAL_ALIGNMENT_LEFT, 4)
	y += tfs * 1.25 + 4
	for ln in p["lines"]:
		var t: String = ln[0]
		if not ln[1]:
			t = "   " + t
		m.txt(t, Vector2(body.position.x + 4, y + bfs), bfs, Color("fffaf0"), -1, HORIZONTAL_ALIGNMENT_LEFT, 4)
		y += bfs * 1.3
	m.ui["notice_body"] = body
	m.ui["notice_font"] = bfs
	m.ui["notice_bottom"] = y

# ---------- 對話框底板 ----------
static func panel(m, w: float, h: float) -> Rect2:
	var W: float = m.VS.x
	var H: float = m.VS.y
	m.buttons.clear()
	m.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.76))
	m.buttons.append({"rect": Rect2(0, 0, W, H), "id": "modal_block", "enabled": true})
	w = minf(w, W - 20)
	h = minf(h, H - 20)
	var r := Rect2((W - w) * 0.5, (H - h) * 0.5, w, h)
	m.rr(Rect2(r.position + Vector2(0, 8), r.size), Color(0, 0, 0, 0.55), 26)
	m._steel(r, 0.9)
	m.rr(r.grow(-8), Color(0.10, 0.06, 0.04, 0.92), 20, Color("ffd66e"), 4)
	return r

static func draw_pause(m) -> void:
	var port: bool = m.layout_kind == "port"
	var r := panel(m, 520 if port else 760, 560 if port else 440)
	var x := r.position.x + 22
	var w := r.size.x - 44
	var y := r.position.y + 20
	m.txt_center(m.tr_("暫停中"), Rect2(x, y, w, 70), 48, Color("ffe08a"), 8)
	y += 84
	m.txt_center(m.tr_("語言"), Rect2(x, y, w, 40), 28, Color.WHITE, 5)
	y += 44
	lang_switch(m, Rect2(x + w * 0.04, y, w * 0.92, 70), 32)
	y += 92
	var bh := 78.0
	if port:
		m._btn("pause_resume", Rect2(x, y, w, bh), "繼續遊戲", Color("2e8b3a"), 36)
		m._btn("pause_quit", Rect2(x, y + bh + 16, w, bh), "離開這一局", Color("8a2f2f"), 34)
	else:
		var hw := (w - 16) * 0.5
		m._btn("pause_resume", Rect2(x, y, hw, bh), "繼續遊戲", Color("2e8b3a"), 36)
		m._btn("pause_quit", Rect2(x + hw + 16, y, hw, bh), "離開這一局", Color("8a2f2f"), 34)

static func draw_confirm(m, title: String, yes_id: String, yes: String, no_id: String, no: String) -> void:
	var port: bool = m.layout_kind == "port"
	var r := panel(m, 520 if port else 760, 400 if port else 320)
	var x := r.position.x + 22
	var w := r.size.x - 44
	var y := r.position.y + 26
	var lines: Array = m.wrap_lines(m.tr_(title), 38, w)
	for ln in lines:
		m.txt_center(ln, Rect2(x, y, w, 52), 38, Color("ffe08a"), 7)
		y += 52
	var bh := 78.0
	var by := r.end.y - bh - 26
	if port:
		m._btn(no_id, Rect2(x, by - bh - 14, w, bh), no, Color("2e8b3a"), 34)
		m._btn(yes_id, Rect2(x, by, w, bh), yes, Color("8a2f2f"), 34)
	else:
		var hw := (w - 16) * 0.5
		m._btn(no_id, Rect2(x, by, hw, bh), no, Color("2e8b3a"), 34)
		m._btn(yes_id, Rect2(x + hw + 16, by, hw, bh), yes, Color("8a2f2f"), 34)

static func draw_save(m) -> void:
	var port: bool = m.layout_kind == "port"
	var r := panel(m, 520 if port else 820, 600 if port else 440)
	var x := r.position.x + 22
	var w := r.size.x - 44
	var y := r.position.y + 18
	m.txt_center(m.tr_("存檔轉移"), Rect2(x, y, w, 64), 44, Color("ffe08a"), 8)
	y += 74
	var msg: String = m.save_msg
	var lines: Array = m.wrap_lines(m.tr_(msg if msg != "" else "匯出存檔可備份進度，或轉到其他裝置匯入。"), 27, w)
	for ln in lines:
		m.txt_center(ln, Rect2(x, y, w, 36), 27, Color.WHITE, 4)
		y += 36
	var bh := 76.0
	var by := r.end.y - 22 - bh
	if port:
		m._btn("save_close", Rect2(x, by, w, 66), "關閉", Color("4a3a30"), 32)
		m._btn("save_import", Rect2(x, by - bh - 14, w, bh), "匯入存檔", Color("2f5d8a"), 34)
		m._btn("save_export", Rect2(x, by - bh * 2 - 28, w, bh), "匯出存檔", Color("b5761d"), 34)
	else:
		var bw := (w - 32) / 3.0
		m._btn("save_export", Rect2(x, by, bw, bh), "匯出存檔", Color("b5761d"), 32)
		m._btn("save_import", Rect2(x + bw + 16, by, bw, bh), "匯入存檔", Color("2f5d8a"), 32)
		m._btn("save_close", Rect2(x + (bw + 16) * 2, by, bw, 66), "關閉", Color("4a3a30"), 32)

static func unseen(m) -> bool:
	var v := version(m)
	return v != "" and str(m.save.get("notice_seen", "")) != v

static func draw_extra_wait(m) -> void:
	var port: bool = m.layout_kind == "port"
	var r := panel(m, 520 if port else 760, 420 if port else 340)
	var x := r.position.x + 22
	var w := r.size.x - 44
	var y := r.position.y + 30
	var gave: bool = m.extra_state == "gaveup"
	var title: String = m.tr_("載入失敗" if gave else "載入中…")
	m.txt_center(title, Rect2(x, y, w, 60), 44, Color("ffe08a"), 7)
	y += 76
	var msg: String = m.tr_("其他菜色還沒載入完成，請檢查網路後按「重試」。" if gave else "正在載入其他菜色，請稍候。")
	for ln in m.wrap_lines(msg, 30, w):
		m.txt_center(ln, Rect2(x, y, w, 42), 30, Color.WHITE, 5)
		y += 42
	var bh := 78.0
	var by := r.end.y - bh - 26
	if gave:
		var hw := (w - 16) * 0.5
		m._btn("extra_cancel", Rect2(x, by, hw, bh), "返回", Color("5a4a40"), 34)
		m._btn("extra_retry", Rect2(x + hw + 16, by, hw, bh), "重試", Color("2e8b3a"), 34)
	else:
		m._btn("extra_cancel", Rect2(x + w * 0.15, by, w * 0.7, bh), "返回", Color("5a4a40"), 34)
