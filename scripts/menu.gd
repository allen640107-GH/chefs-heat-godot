extends RefCounted
## 主選單（章節分頁＋滿版料理卡）與鍋具面板。由 main.gd 在 _draw() 中呼叫。

const Progress = preload("res://scripts/progress.gd")
const Notice = preload("res://scripts/notice.gd")

static func cover(m, t: Texture2D, r: Rect2, mod := Color.WHITE, focus_y := 0.5, zoom := 1.0) -> void:
	var ts := t.get_size()
	var sc: float = maxf(r.size.x / ts.x, r.size.y / ts.y) * zoom
	var src := r.size / sc
	var p := Vector2((ts.x - src.x) * 0.5, clampf(ts.y * focus_y - src.y * 0.5, 0.0, ts.y - src.y))
	m.draw_texture_rect_region(t, r, Rect2(p, src), mod)

static func gold_star(m, c: Vector2, r: float, on := true) -> void:
	m.star(c + Vector2(0, 2), r + 2.0, Color(0, 0, 0, 0.55))
	m.star(c, r, Color("ffd23a") if on else Color(1, 1, 1, 0.22))
	if on:
		m.star(c - Vector2(0, r * 0.08), r * 0.55, Color("fff1a8"))

static func star_count(m, right: float, cy: float, fs: int, n: int, total: int) -> float:
	var s := "%d/%d" % [n, total]
	var w: float = m._tw(s, fs)
	m.txt(s, Vector2(right - w, cy + fs * 0.36), fs, Color("ffe27a"), -1, HORIZONTAL_ALIGNMENT_LEFT, 7)
	gold_star(m, Vector2(right - w - fs * 0.75, cy), fs * 0.55)
	return right - w - fs * 1.5

static func dish_index(m, id: String) -> int:
	for i in range(m.DISHES.size()):
		if m.DISHES[i].id == id:
			return i
	return 0

static func draw(m) -> void:
	var W: float = m.VS.x
	var H: float = m.VS.y
	var port: bool = m.layout_kind == "port"
	var save: Dictionary = m.save
	var total := Progress.total_stars(save)
	var pad := 8.0
	var y := pad
	var th := 56.0 if port else clampf(H * 0.095, 56.0, 72.0)
	# 標題列
	var title_r := Rect2(pad, y, W - pad * 2, th)
	if port:
		m._title_capsule("火候大師", Rect2(pad, y, W * 0.58, th), 34)
		star_count(m, W - 14, y + th * 0.5, 30, total, Progress.max_stars())
		y += th + 6
		m._controls_equal(pad, y, W - pad * 2, 60.0, 31)
		y += 56.0 + 8
	else:
		m._top_controls(W - pad, y, th, int(clampf(th * 0.4, 22, 28)))
		var left: float = m.ui.get("top_controls_left", W * 0.5)
		var cw: float = left - pad * 2 - 120.0
		m._title_capsule("火候大師", Rect2(pad, y, cw, th), int(clampf(th * 0.52, 28, 40)))
		star_count(m, left - 12, y + th * 0.5, 28, total, Progress.max_stars())
		y += th + 10
	# 明顯的語言雙選
	var lh := 60.0 if port else 54.0
	Notice.lang_switch(m, Rect2(pad + (0 if port else W * 0.2), y, (W - pad * 2) * (1.0 if port else 0.6), lh), 30 if port else 30)
	y += lh + 8
	ui_chapter_tabs(m, Rect2(pad, y, W - pad * 2, 76.0 if port else clampf(H * 0.11, 64.0, 82.0)))
	y += (76.0 if port else clampf(H * 0.11, 64.0, 82.0)) + 8
	# 模式＋鍋具
	var mh := 62.0 if port else clampf(H * 0.095, 56.0, 70.0)
	var modes := [["mode_tutorial", "教學", "tutorial", Color("2e8b3a")], ["mode_battle", "實戰", "battle", Color("c0392b")], ["mode_timeattack", "限時挑戰", "timeattack", Color("8a3fc0")]]
	if port:
		var bw := (W - pad * 2 - 16) / 3.0
		for i in range(3):
			var md: Array = modes[i]
			m._btn(md[0], Rect2(pad + i * (bw + 8), y, bw, mh), md[1], md[3] if m.mode == md[2] else Color("5a4a40"), 28, true, m.mode == md[2])
		y += mh + 8
		var replay: bool = bool(save.get("finale_seen", false)) or Progress.finale_ready(save)
		var util := [["pans", "鍋具", Color("b5761d")], ["notice_open", "公告", Color("8a3a1a")], ["save_open", "存檔", Color("2f5d8a")]]
		if replay:
			util.append(["finale_replay", "通關回顧", Color("8a6d1a")])
		var pw := (W - pad * 2 - 8 * (util.size() - 1)) / util.size()
		for i in range(util.size()):
			m._btn(util[i][0], Rect2(pad + i * (pw + 8), y, pw, 58), util[i][1], util[i][2], 27)
		if Notice.unseen(m):
			var nb: Rect2 = m.ui["btn_notice_open"]
			m.draw_circle(Vector2(nb.end.x - 12, nb.position.y + 10), 11, Color("ff2a1a"))
			m.draw_circle(Vector2(nb.end.x - 12, nb.position.y + 10), 11, Color("ffd23a"), false, 3)
		y += 58 + 8
	else:
		var replay2: bool = bool(save.get("finale_seen", false)) or Progress.finale_ready(save)
		var util2 := [["pans", "鍋具", Color("b5761d")], ["notice_open", "公告", Color("8a3a1a")], ["save_open", "存檔", Color("2f5d8a")]]
		if replay2:
			util2.append(["finale_replay", "通關回顧", Color("8a6d1a")])
		var nb2 := 3 + util2.size()
		var bw2 := (W - pad * 2 - 10 * (nb2 - 1)) / float(nb2)
		for i in range(3):
			var md2: Array = modes[i]
			m._btn(md2[0], Rect2(pad + i * (bw2 + 10), y, bw2, mh), md2[1], md2[3] if m.mode == md2[2] else Color("5a4a40"), 30, true, m.mode == md2[2])
		for i in range(util2.size()):
			m._btn(util2[i][0], Rect2(pad + (3 + i) * (bw2 + 10), y, bw2, mh), util2[i][1], util2[i][2], 28)
		if Notice.unseen(m):
			var nbb: Rect2 = m.ui["btn_notice_open"]
			m.draw_circle(Vector2(nbb.end.x - 14, nbb.position.y + 12), 12, Color("ff2a1a"))
		y += mh + 10
	cards(m, Rect2(pad, y, W - pad * 2, H - y - pad))
	if m.pan_panel:
		pan_panel(m)

static func ui_chapter_tabs(m, r: Rect2) -> void:
	var port: bool = m.layout_kind == "port"
	var gap := 6.0 if port else 10.0
	var bw := (r.size.x - gap * 3) / 4.0
	var cols := [Color("2e8b3a"), Color("c96a12"), Color("b0282a"), Color("6a2fa8")]
	for i in range(4):
		var ch: Dictionary = Progress.CHAPTERS[i]
		var br := Rect2(r.position.x + i * (bw + gap), r.position.y, bw, r.size.y)
		var on: bool = m.chapter == i
		m.buttons.append({"rect": br, "id": "tab%d" % i, "enabled": true})
		m.ui["btn_tab%d" % i] = br
		var lift: float = -3.0 if on else 0.0
		var rr_ := Rect2(br.position + Vector2(0, lift), br.size)
		if on:
			m._glow(rr_.grow(16), Color("ffd23a"), 0.55 + 0.15 * sin(m.t_anim * 3.0))
		m.rr(Rect2(rr_.position + Vector2(0, 5), rr_.size), Color(0, 0, 0, 0.5), 14)
		var c: Color = cols[i] if on else (cols[i] as Color).darkened(0.55)
		m.rr(rr_, c, 14, Color("ffe27a") if on else Color(1, 1, 1, 0.18), 4 if on else 2)
		m._press_ring("tab%d" % i, rr_, cols[i], 14.0)
		var ids: Array = ch.dishes
		var got := 0
		for id in ids:
			got += Progress.dish_stars(m.save, id)
		var name: String = m.tr_(ch.name)
		var parts := name.split(" ", true, 1)
		var fs := 27 if port else 30
		var top := parts[0]
		var bot := parts[1] if parts.size() > 1 else ""
		var f1: int = m._fit(top, fs, br.size.x - 10, 18)
		m.txt_center(top, Rect2(rr_.position.x, rr_.position.y + 2, rr_.size.x, rr_.size.y * 0.52), f1, Color.WHITE if on else Color(1, 1, 1, 0.8), 6)
		var sub: String = bot + ("  %d★" % got)
		if i == 3 and not Progress.hidden_unlocked(m.save):
			sub = bot + "  " if false else bot
		var f2: int = m._fit(sub, fs - 6, br.size.x - 10, 16)
		m.txt_center(sub, Rect2(rr_.position.x, rr_.position.y + rr_.size.y * 0.5, rr_.size.x, rr_.size.y * 0.46), f2, Color("fff0b0") if on else Color(1, 0.94, 0.7, 0.7), 5)

static func cards(m, area: Rect2) -> void:
	var port: bool = m.layout_kind == "port"
	var ch: Dictionary = Progress.CHAPTERS[m.chapter]
	var ids: Array = ch.dishes
	var n := ids.size()
	var rects := []
	var gap := 10.0
	var cols := 1
	var rows := n
	if port and n >= 5:
		cols = 2; rows = int(ceil(n / 2.0))
	elif not port:
		if m.layout_kind == "square" and n > 2:
			cols = 2; rows = int(ceil(n / 2.0))
		else:
			cols = n; rows = 1
	var cw := (area.size.x - gap * (cols - 1)) / cols
	var ch_h := (area.size.y - gap * (rows - 1)) / rows
	var x0 := area.position.x
	var y0 := area.position.y
	if n == 1:
		cw = area.size.x if port else minf(area.size.x, area.size.y * 1.9)
		ch_h = minf(area.size.y - 8.0, cw * 1.75) if port else area.size.y
		x0 = area.position.x + (area.size.x - cw) * 0.5
		y0 = area.position.y + (area.size.y - ch_h) * 0.5
	elif port and cols == 1:
		ch_h = minf(ch_h, cw * 0.62)
	for i in range(n):
		var grid: bool = cols > 1
		var cx: int = i % cols if grid else 0
		var cy: int = i / cols if grid else i
		var r := Rect2(x0 + cx * (cw + gap), y0 + cy * (ch_h + gap), cw, ch_h)
		var since: float = clampf((m.t_anim - m.tab_t - i * 0.05) / 0.35, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - since, 3.0)
		card(m, ids[i], Rect2(r.position + Vector2(0, (1.0 - e) * 26.0), r.size), r, e)

static func card(m, id: String, r: Rect2, hit: Rect2, a: float) -> void:
	var port: bool = m.layout_kind == "port"
	var idx := dish_index(m, id)
	var d: Dictionary = m.DISHES[idx]
	var locked: bool = id == Progress.HIDDEN and not Progress.hidden_unlocked(m.save)
	var bid := "dish%d" % idx
	m.buttons.append({"rect": hit, "id": bid, "enabled": not locked})
	m.ui["btn_" + bid] = hit
	var hov: bool = m.hover_id == bid
	var down: bool = m._is_down(bid)
	var rr_: Rect2 = r.grow(-3.0 if down else (2.0 if hov else 0.0))
	if hov or down:
		m._glow(rr_.grow(30), Color("ffd23a"), 0.6 * a)
	m.rr(Rect2(rr_.position + Vector2(0, 6), rr_.size), Color(0, 0, 0, 0.55 * a), 18)
	var inner := rr_.grow(-5)
	var t: Texture2D = m.tex["hero_" + id]
	var mod := Color(0.08, 0.05, 0.12, a) if locked else Color(1, 1, 1, a)
	cover(m, t, inner, mod, 0.55, 1.0 + (0.05 if hov else 0.0) + 0.012 * sin(m.t_anim * 0.8 + idx))
	if locked:
		var c := Vector2(inner.get_center().x, inner.position.y + inner.size.y * 0.30)
		var s := clampf(inner.size.y * 0.09, 18.0, 46.0)
		m.draw_arc(c + Vector2(0, -s * 0.35), s * 0.62, PI, TAU, 24, Color("ffd23a"), s * 0.28)
		m.rr(Rect2(c.x - s, c.y - s * 0.35, s * 2.0, s * 1.5), Color("ffd23a"), s * 0.25)
		m.draw_circle(c + Vector2(0, s * 0.28), s * 0.22, Color("3a2408"))
	m.rr(rr_, Color(0, 0, 0, 0), 18, Color(1.0, 0.8, 0.3, a) if (hov or id == Progress.HIDDEN) else Color(0.85, 0.65, 0.35, 0.9 * a), 5)
	# 底部資訊帶
	var fs := int(clampf(inner.size.y * 0.19, 26, 34)) if port else int(clampf(inner.size.x * 0.11, 24, 36))
	var name: String = m.tr_(d.name)
	var lines: Array = m.wrap_lines(name, fs, inner.size.x - 20)
	while (lines.size() > (1 if port else 2)) and fs > 20:
		fs -= 1
		lines = m.wrap_lines(name, fs, inner.size.x - 20)
	var stars := Progress.dish_stars(m.save, id)
	if locked:
		var info: String = m.tr_("需累積 20★（目前 %d/20）\n或主線 %d 道全通關" % [Progress.total_stars(m.save), Progress.MAIN.size()])
		var ifs := int(clampf(fs * 0.82, 20, 28))
		var il: Array = m.wrap_lines(info, ifs, inner.size.x - 20)
		while il.size() * ifs * 1.25 > inner.size.y * 0.55 and ifs > 17:
			ifs -= 1
			il = m.wrap_lines(info, ifs, inner.size.x - 20)
		var bh := il.size() * ifs * 1.25 + 10
		var yy := inner.end.y - bh + ifs
		m.draw_rect(Rect2(inner.position.x, inner.end.y - bh - 4, inner.size.x, bh + 4), Color(0, 0, 0, 0.55 * a))
		for ln in il:
			m.txt(ln, Vector2(inner.position.x, yy), ifs, Color(1, 0.92, 0.6, a), inner.size.x, HORIZONTAL_ALIGNMENT_CENTER, 5)
			yy += ifs * 1.25
		m.txt_center("神秘料理 ???", Rect2(inner.position.x, inner.position.y + inner.size.y * 0.42, inner.size.x, fs * 1.4), fs, Color(1, 1, 1, a), 7)
		return
	var sr := clampf(fs * 0.45, 9.0, 16.0)
	var band := lines.size() * fs * 1.18 + sr * 2 + 20
	var br := Rect2(inner.position.x, inner.end.y - band, inner.size.x, band)
	m.draw_poly(PackedVector2Array([Vector2(br.position.x, br.position.y - 30), Vector2(br.end.x, br.position.y - 30), br.end, Vector2(br.position.x, br.end.y)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.88 * a), Color(0, 0, 0, 0.88 * a)]))
	var ty := br.position.y + fs
	for ln in lines:
		m.txt(ln, Vector2(br.position.x, ty), fs, Color(1, 0.97, 0.9, a), br.size.x, HORIZONTAL_ALIGNMENT_CENTER, 7)
		ty += fs * 1.18
	var sy := br.end.y - sr - 8
	var dl: String = m.tr_("難度") + " " + "★".repeat(int(d.stars))
	var dfs := int(clampf(fs * 0.72, 20, 26))
	var dw: float = m._tw(dl, dfs)
	var medal_right := inner.end.x - 6.0
	var medal_cy := inner.position.y + clampf(inner.size.y * 0.13, 18.0, 30.0)
	var medal_d := clampf(inner.size.y * 0.2, 30.0, 48.0)
	var medal_left := medal_right
	var medal_bottom := medal_cy
	var tag_fs := 16
	if m.lang == "en":
		var dd := minf(medal_d, inner.size.y * 0.24)
		var mcx := medal_right - dd * 0.5
		tag_fs = int(clampf(dd * 0.34, 16.0, 21.0))
		var tw: float = m._tw(m.tr_("教學"), tag_fs) + tag_fs * 0.7
		medal_left = mcx - dd * 0.5 - 6.0 - tw
		medal_bottom = medal_cy - medal_d * 0.2 + dd * 1.25 + dd * 0.55
	else:
		var mcx := medal_right - medal_d * 3.05
		tag_fs = int(clampf(medal_d * 0.34, 16.0, 21.0))
		var tw: float = m._tw(m.tr_("教學"), tag_fs) + tag_fs * 0.7
		medal_left = minf(mcx - medal_d * 0.5, mcx - tw * 0.5)
		medal_bottom = medal_cy + medal_d * 0.22 + tag_fs * 1.25
	var drr := Rect2(inner.position.x + 6, inner.position.y + 6, dw + 18, dfs + 12)
	var star_cx := br.get_center().x
	var bottom_badge := false
	var narrow_port := port and inner.size.x < 250.0
	if narrow_port or drr.end.x + 8.0 > medal_left:
		var dropped_y := medal_bottom + 6.0
		# 卡片夠高時，難度放到獎牌下方；較短的卡片（手機雙欄）若再往下會蓋住菜名，改放左下角
		var star_top := sy - sr
		if not narrow_port and dropped_y + drr.size.y + 6.0 <= br.position.y and dropped_y + drr.size.y + 4.0 <= star_top:
			drr.position.y = dropped_y
		else:
			bottom_badge = true
			dfs = mini(dfs, 18)
			dw = m._tw(dl, dfs)
			drr.size = Vector2(dw + 14.0, dfs + 10.0)
			drr.position = Vector2(inner.position.x + 4.0, inner.end.y - drr.size.y - 5.0)
			star_cx = inner.end.x - 8.0 - sr - sr * 2.4
			if star_cx - sr * 2.4 - sr < drr.end.x + 4.0:
				star_cx = drr.end.x + 4.0 + sr * 2.4 + sr
	if drr.position.y < sy + sr and drr.end.y > sy - sr and drr.end.x + 4.0 > star_cx - sr * 2.4 - sr:
		star_cx = inner.end.x - 8.0 - sr - sr * 2.4
	for k in range(3):
		gold_star(m, Vector2(star_cx + (k - 1) * sr * 2.4, sy), sr, k < stars)
	m.rr(drr, Color(0.05, 0.02, 0.0, 0.82 * a), 10, Color(1, 0.82, 0.3, 0.9 * a), 2)
	m.txt_center(dl, drr, dfs, Color("ffe27a"), 4)
	m._medals(id, medal_right, medal_cy, medal_d, inner.size.y)
	if m.mode == "timeattack":
		var rec: Dictionary = m.save.get("ta", {}).get(id, {})
		if not rec.is_empty():
			var s2: String = m.tr_("最快 %d 秒・%d 分") % [int(rec.get("time", 0)), int(rec.get("score", 0))]
			var f3: int = m._fit(s2, 20, inner.size.x * 0.7, 15)
			var w3: float = m._tw(s2, f3)
			m.rr(Rect2(inner.position.x + 4, inner.position.y + 4, w3 + 16, f3 + 12), Color(0.2, 0.05, 0.3, 0.85 * a), 8)
			m.txt(s2, Vector2(inner.position.x + 12, inner.position.y + 8 + f3), f3, Color("ffd7ff"))

static func pan_panel(m) -> void:
	var W: float = m.VS.x
	var H: float = m.VS.y
	var port: bool = m.layout_kind == "port"
	var k: float = clampf((m.t_anim - m.panel_t) / 0.25, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	m.buttons.clear()
	m.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.78 * e))
	var pr := Rect2(8, 8 + (1.0 - e) * 40.0, W - 16, H - 16)
	m._steel(pr, 0.55)
	m.ui["pan_panel"] = pr
	m._title_capsule("鍋具", Rect2(pr.position.x + 10, pr.position.y + 10, pr.size.x - 150, 58), 32)
	m._btn("pan_close", Rect2(pr.end.x - 130, pr.position.y + 10, 120, 58), "關閉", Color("8a2f2f"), 28)
	var area := Rect2(pr.position.x + 10, pr.position.y + 78, pr.size.x - 20, pr.size.y - 88)
	var n := Progress.PANS.size()
	var gap := 8.0
	for i in range(n):
		var p: Dictionary = Progress.PANS[i]
		var r: Rect2
		if port:
			var h := (area.size.y - gap * (n - 1)) / n
			r = Rect2(area.position.x, area.position.y + i * (h + gap), area.size.x, h)
		else:
			var w := (area.size.x - gap * (n - 1)) / n
			r = Rect2(area.position.x + i * (w + gap), area.position.y, w, area.size.y)
		pan_item(m, p, r)

static func pan_item(m, p: Dictionary, r: Rect2) -> void:
	var port: bool = m.layout_kind == "port"
	var save: Dictionary = m.save
	var id: String = p.id
	var open := Progress.pan_unlocked(save, id)
	var eq := Progress.equipped(save) == id
	var bid := "pan_" + id
	m.buttons.append({"rect": r, "id": bid, "enabled": open})
	m.ui["btn_" + bid] = r
	var rr_ := r.grow(-3.0 if m._is_down(bid) else 0.0)
	if eq:
		m._glow(rr_.grow(14), Color("ffd23a"), 0.7)
	m.rr(rr_, Color(0.20, 0.12, 0.07, 0.96) if open else Color(0.09, 0.08, 0.08, 0.96), 16, Color("ffd23a") if eq else Color(0.75, 0.6, 0.4, 0.6), 5 if eq else 2)
	var th: Texture2D = m.tex[Progress.pan_thumb(save, id)]
	var img: Rect2
	var tx: Rect2
	if port:
		var s := minf(rr_.size.y - 10, rr_.size.x * 0.34)
		img = Rect2(rr_.position.x + 6, rr_.get_center().y - s * 0.5, s, s)
		tx = Rect2(img.end.x + 8, rr_.position.y + 4, rr_.end.x - img.end.x - 16, rr_.size.y - 8)
	else:
		var s2 := minf(rr_.size.x - 14, rr_.size.y * 0.46)
		img = Rect2(rr_.get_center().x - s2 * 0.5, rr_.position.y + 10, s2, s2)
		tx = Rect2(rr_.position.x + 6, img.end.y + 6, rr_.size.x - 12, rr_.end.y - img.end.y - 12)
	m.draw_tex_fit(th, img, Color.WHITE if open else Color(0.16, 0.14, 0.18))
	var name: String = m.tr_(Progress.pan_name(save, id))
	var status := ""
	if eq:
		status = "● 裝備中"
	elif open:
		status = "點一下裝備"
	elif id == "gold":
		status = "累積 24★ 或主線全破解鎖\n（目前 %d★）" % Progress.total_stars(save)
	else:
		status = "累積 %d★ 解鎖\n（目前 %d★）" % [int(p.stars), Progress.total_stars(save)]
	var extra := ""
	if id == "iron_wok" and open:
		var st := Progress.wok_stage(save)
		extra = m.tr_(Progress.WOK_STAGES[st]) + "｜" + m.tr_(Progress.wok_progress_text(save))
	var blocks := [[name, 27 if port else 26, Color.WHITE], [m.tr_(status), 22, Color("7dff9a") if eq else Color("ffe27a")]]
	if extra != "":
		blocks.append([extra, 20, Color("9fd8ff")])
	var scale := 1.0
	var laid := []
	var total := 0.0
	while true:
		laid = []
		total = 0.0
		for b in blocks:
			var fs := int(maxf(14.0, b[1] * scale))
			var ls: Array = m.wrap_lines(str(b[0]).replace("｜", "\n"), fs, tx.size.x - 4)
			laid.append([ls, fs, b[2]])
			total += ls.size() * fs * 1.22 + 4
		if total <= tx.size.y or scale < 0.6:
			break
		scale -= 0.05
	var y := tx.position.y + maxf(0.0, (tx.size.y - total) * (0.5 if port else 0.1))
	for b2 in laid:
		for ln in b2[0]:
			y += b2[1] * 1.22
			m.txt(ln, Vector2(tx.position.x, y - b2[1] * 0.28), b2[1], b2[2], tx.size.x, HORIZONTAL_ALIGNMENT_LEFT if port else HORIZONTAL_ALIGNMENT_CENTER, 4)
		y += 4
	if id == "iron_wok" and open and Progress.wok_stage(save) >= 2:
		gold_star(m, Vector2(img.end.x - 14, img.position.y + 14), 14)
