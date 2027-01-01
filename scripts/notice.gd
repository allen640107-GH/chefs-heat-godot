extends RefCounted
## 公告欄（木框黑板）、暫停畫面、離開確認、存檔面板。由 main.gd 在 _draw() 最後呼叫。

static func data(m) -> Dictionary:
	return m.notice_data

static func version(m) -> String:
	if m.qa_notice_version != "":
		return m.qa_notice_version
	return str(data(m).get("version", ""))

static func _ymd_days(s: String) -> int:
	var parts := s.split("-")
	if parts.size() != 3:
		return -1
	var y := int(parts[0])
	var mo := int(parts[1])
	var d := int(parts[2])
	if y < 2000 or mo < 1 or mo > 12 or d < 1 or d > 31:
		return -1
	return int(Time.get_unix_time_from_datetime_dict({"year": y, "month": mo, "day": d, "hour": 0, "minute": 0, "second": 0}) / 86400)

static func today_days(m) -> int:
	if m.qa_now_date != "":
		var qd := _ymd_days(m.qa_now_date)
		if qd >= 0:
			return qd
	var dt := Time.get_date_dict_from_system()
	return int(Time.get_unix_time_from_datetime_dict({"year": int(dt.year), "month": int(dt.month), "day": int(dt.day), "hour": 0, "minute": 0, "second": 0}) / 86400)

static func items(m, cat: String) -> Array:
	var out := []
	var today := today_days(m)
	for n in data(m).get("notices", []):
		if str(n.get("category", "update")) != cat:
			continue
		if cat == "update":
			var d := _ymd_days(str(n.get("date", "")))
			if d < 0 or today - d > 7:
				continue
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



static func qa_center(m, s: String, rect: Rect2, size: int, outline: int) -> Array:
	var t: String = m.I18n.t(s)
	var w: float = m.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var asc: float = m.font.get_ascent(size)
	var desc: float = m.font.get_descent(size)
	var baseline := rect.position.y + rect.size.y * 0.5 + (asc - desc) * 0.5
	var x := rect.position.x + (rect.size.x - w) * 0.5
	return qa_box(m, s, x, baseline, size, outline)

# QA：記錄文字實際佔用範圍（含描邊）
static func qa_box(m, s: String, x: float, baseline: float, size: int, outline: int) -> Array:
	var t: String = m.I18n.t(s)
	var w: float = m.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var o := float(outline)
	# 實際墨水範圍：中文字約在基線上方 0.88 字級、下方 0.06；有下伸筆畫的拉丁字母再往下
	var desc := 0.06
	for ch in t:
		if "gjpqyQ,;_".contains(ch):
			desc = 0.26
			break
	var top := baseline - float(size) * 0.82
	var bot := baseline + float(size) * desc
	return [x - o, top, w + o * 2.0, bot - top, t]


static func board_inner(br: Rect2, port: bool) -> Array:
	# 黑板內緣（貼圖比例）。直式中段垂直拉伸。
	if not port:
		return [br.position.x + br.size.x * 0.09, br.position.y + br.size.y * 0.20, br.size.x * 0.82, br.size.y * 0.66]
	var k := br.size.x / 793.0
	var top_h := 1005.0 * 0.24 * k
	var bot_h := 1005.0 * 0.12 * k
	var mid_dst := br.size.y - top_h - bot_h
	var mid_src := 1005.0 * 0.64
	var y_top := br.position.y + 0.13 * 1005.0 * k
	var y_bot := br.position.y + top_h + (0.86 - 0.24) * 1005.0 * (mid_dst / mid_src)
	return [br.position.x + br.size.x * 0.105, y_top, br.size.x * 0.755, y_bot - y_top]

static func decor_rect(br: Rect2, port: bool) -> Rect2:
	# 右上角紅色蝴蝶結，貼圖座標比例
	var x0 := 0.80
	var y0 := 0.06
	var y1 := 0.26
	var sx0 := br.position.x + br.size.x * x0
	if not port:
		return Rect2(sx0, br.position.y + br.size.y * y0, br.end.x - sx0, br.size.y * (y1 - y0))
	var k := br.size.x / 793.0
	var top_h := 1005.0 * 0.24 * k
	var bot_h := 1005.0 * 0.12 * k
	var mid_dst := br.size.y - top_h - bot_h
	var mid_src := 1005.0 * (1.0 - 0.24 - 0.12)
	var ya := br.position.y + y0 * 1005.0 * k
	var yb := br.position.y + top_h + (y1 - 0.24) * 1005.0 * (mid_dst / mid_src)
	return Rect2(sx0, ya, br.end.x - sx0, yb - ya)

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
		ins = Rect2(br.position.x + br.size.x * 0.125, br.position.y + top_h * 0.80, br.size.x * 0.715, br.size.y - top_h * 0.80 - bot_h * 0.95)
	else:
		m.draw_texture_rect(tex, br, false, Color(1, 1, 1, e))
		ins = Rect2(br.position + br.size * Vector2(0.105, 0.25), br.size * Vector2(0.79, 0.60))
	var pad := 6.0
	var x := ins.position.x + pad
	var w := ins.size.x - pad * 2
	var y := ins.position.y
	var tfs := 42 if port else 44
	m.txt_center(m.tr_("公告欄"), Rect2(x, y, w, tfs * 1.3), tfs, Color("ffe08a"), 6)
	var qa_texts := []
	qa_texts.append(["title"] + qa_center(m, m.tr_("公告欄"), Rect2(x, y, w, tfs * 1.3), tfs, 6))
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
	var vis := items(m, m.notice_tab)
	var vis_ids := []
	for vn in vis:
		vis_ids.append(str(vn.get("id", "")))
	var pages := paginate(m, vis, w, port)
	var np := pages.size()
	var nav_h := 62.0 if np > 1 else 0.0
	var body := Rect2(x, y, w, close_r.position.y - 8 - nav_h - y)
	var pg: int = clampi(m.notice_page, 0, maxi(np - 1, 0))
	if np > 0:
		draw_page(m, pages[pg], body, port, qa_texts)
	else:
		var empty_msg := "近 7 天沒有新的更新內容" if m.notice_tab == "update" else "目前沒有公告"
		var elines: Array = m.wrap_lines(m.tr_(empty_msg), 30, w - (22.0 if port else 12.0), m.lang != "en")
		var ey := body.position.y + (body.size.y - float(elines.size()) * 40.0) * 0.5
		for el in elines:
			var er := Rect2(body.position.x, ey, body.size.x, 40.0)
			m.txt_center(el, er, 30, Color(1, 1, 1, 0.85), 4)
			qa_texts.append(["empty"] + qa_center(m, el, er, 30, 4))
			ey += 40.0
	if np > 1:
		var ny := close_r.position.y - 6 - nav_h + 4
		var bw := w * 0.26
		m._btn("notice_prev", Rect2(x, ny, bw, nav_h - 8), "上一頁", Color("5a4a40"), 28, pg > 0)
		m._btn("notice_next", Rect2(x + w - bw, ny, bw, nav_h - 8), "下一頁", Color("5a4a40"), 28, pg < np - 1)
		m.txt_center("%d / %d" % [pg + 1, np], Rect2(x + bw, ny, w - bw * 2, nav_h - 8), 30, Color("ffe08a"), 5)
		qa_texts.append(["pager"] + qa_center(m, "%d / %d" % [pg + 1, np], Rect2(x + bw, ny, w - bw * 2, nav_h - 8), 30, 5))
	m._btn("notice_close", close_r, "關閉", Color("c0392b"), 40 if port else 38)
	m.ui["notice_close"] = close_r
	var qa_btns := []
	for b in m.buttons:
		if str(b["id"]) != "notice_block":
			var rr: Rect2 = b["rect"]
			qa_btns.append([str(b["id"]), rr.position.x, rr.position.y, rr.size.x, rr.size.y])
	var decor := decor_rect(br, port)
	m.notice_qa = {
		"page": (pg + 1) if np > 0 else 0,
		"pages": np,
		"item_ids": vis_ids,
		"tab": m.notice_tab,
		"board": board_inner(br, port),
		"decor": [decor.position.x, decor.position.y, decor.size.x, decor.size.y],
		"texts": qa_texts,
		"buttons": qa_btns,
	}

# 公告內容的固定行高。分頁與繪製共用，避免最後一行掉進翻頁按鈕。
const HEAD_STEP := 1.15
const DATE_STEP := 1.15
const LINE_STEP := 1.30
const INK_BELOW := 1.20   # 基線下方含下伸筆畫與描邊，相對字級

static func head_block_h(heads: Array, tfs: int, bfs: int, port: bool, show_date: bool) -> float:
	var h := float(heads.size()) * float(tfs) * HEAD_STEP + 4.0
	if port and show_date:
		h += float(bfs) * DATE_STEP
	return h

static func lines_fit(body_h: float, head_h: float, bfs: int) -> int:
	# 第 n 行的字底 = 內容起點 + head + (n-1)*行高 + 字級*INK_BELOW，必須留在內容區內
	var line_h := float(bfs) * LINE_STEP
	var limit := body_h - head_h - float(bfs) * INK_BELOW + 2.0
	if limit < 0.0:
		return 1
	return maxi(1, int(floor(limit / line_h)) + 1)

# 把該分頁的公告排成頁：字級固定大字，放不下就換頁
static func paginate(m, list: Array, w: float, port: bool) -> Array:
	var tfs := 36 if port else 32
	var bfs := 31 if port else 25
	var br := board_rect(m)
	var ins_h: float = br.size.y * 0.60
	if port:
		var kk := br.size.x / 793.0
		ins_h = br.size.y - 1005.0 * 0.24 * kk * 0.80 - 1005.0 * 0.12 * kk * 0.95
	var tfs_title := 42 if port else 44
	var th := 60.0 if port else 56.0
	var ch := 76.0 if port else 68.0
	# 與 draw_board 的 body 高度相同：內容區扣掉標題、分頁、關閉鈕與間距
	var body_h := ins_h - tfs_title * 1.35 - th - 12.0 - 8.0 - ch
	var built := []
	for n in list:
		var L := loc(m, n)
		var lines := []
		for ln in L.get("lines", []):
			var wl: Array = m.wrap_lines("• " + str(ln), bfs, w - (22.0 if port else 8.0), m.lang != "en")
			for i in range(wl.size()):
				lines.append([wl[i], i == 0])
		var head := str(L.get("title", ""))
		var date := str(n.get("date", ""))
		var head_w := w - 8.0
		if port:
			head_w = w - 18.0
		elif date != "":
			head_w = w - m._tw(date, bfs - 5) - 28.0
		var heads: Array = m.wrap_lines(head, tfs, head_w, m.lang != "en")
		if heads.is_empty():
			heads = [head]
		built.append({"head": head, "heads": heads, "date": date, "lines": lines})
	var out := paginate_fit(m, built, body_h, 62.0, port, bfs, tfs)
	if out.size() <= 1:
		out = paginate_fit(m, built, body_h, 0.0, port, bfs, tfs)
	return out

static func paginate_fit(m, built: Array, body_h: float, nav_h: float, port: bool, bfs: int, tfs: int) -> Array:
	var out := []
	for p in built:
		var lines: Array = p["lines"]
		var heads: Array = p["heads"]
		var i := 0
		var part := 0
		while i < lines.size() or part == 0:
			var hs: Array = heads.duplicate()
			if part > 0:
				var suffix := "（續）" if m.lang != "en" else " (cont.)"
				hs[hs.size() - 1] = str(hs[hs.size() - 1]) + suffix
			var show_date: bool = part == 0 and str(p["date"]) != ""
			var hh := head_block_h(hs, tfs, bfs, port, show_date)
			var fit_p := lines_fit(body_h - nav_h, hh, bfs)
			out.append({"head": p["head"], "heads": hs, "date": p["date"], "lines": lines.slice(i, i + fit_p), "cont": part > 0, "tfs": tfs, "bfs": bfs})
			i += fit_p
			part += 1
	return out

static func draw_page(m, p: Dictionary, body: Rect2, port: bool, qa_texts: Array = []) -> void:
	var tfs: int = p["tfs"]
	var bfs: int = p["bfs"]
	var y := body.position.y
	var heads: Array = p.get("heads", [str(p["head"])])
	var date: String = "" if p["cont"] else str(p["date"])
	var dw: float = m._tw(date, bfs - 5) if date != "" else 0.0
	for hi in range(heads.size()):
		var head: String = str(heads[hi])
		var limit: float = body.size.x - 8.0
		if not port and hi == 0 and date != "":
			limit = body.size.x - dw - 28.0
		var hf: int = m._fit(head, tfs, limit, 22)
		m.txt(head, Vector2(body.position.x + 2, y + tfs), hf, Color("ffd75a"), -1, HORIZONTAL_ALIGNMENT_LEFT, 5)
		qa_texts.append(["head"] + qa_box(m, head, body.position.x + 2, y + tfs, hf, 5))
		if hi == 0 and date != "" and not port:
			m.txt(date, Vector2(body.end.x - dw - 2, y + tfs * 0.95), bfs - 5, Color(1, 0.95, 0.8, 0.85), -1, HORIZONTAL_ALIGNMENT_LEFT, 4)
			qa_texts.append(["date"] + qa_box(m, date, body.end.x - dw - 2, y + tfs * 0.95, bfs - 5, 4))
		y += float(tfs) * HEAD_STEP
	y += 4.0
	if port and date != "":
		# 直式：日期固定在標題下方獨立一行，避開右上角蝴蝶結
		m.txt(date, Vector2(body.position.x + 2, y + bfs * 0.8), bfs - 5, Color(1, 0.95, 0.8, 0.85), -1, HORIZONTAL_ALIGNMENT_LEFT, 4)
		qa_texts.append(["date"] + qa_box(m, date, body.position.x + 2, y + bfs * 0.8, bfs - 5, 4))
		y += float(bfs) * DATE_STEP
	for ln in p["lines"]:
		var t: String = ln[0]
		if not ln[1]:
			t = "   " + t
		m.txt(t, Vector2(body.position.x + 4, y + bfs), bfs, Color("fffaf0"), -1, HORIZONTAL_ALIGNMENT_LEFT, 4)
		qa_texts.append(["line"] + qa_box(m, t, body.position.x + 4, y + bfs, bfs, 4))
		y += float(bfs) * LINE_STEP
	m.ui["notice_body"] = body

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
