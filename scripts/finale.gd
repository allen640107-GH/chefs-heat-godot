extends RefCounted
## 通關大結局：4 幕過場（大廚反差 → 十四道菜蒙太奇 → 金牌舞台煙火 → 隱藏料理揭曉）。

const Progress = preload("res://scripts/progress.gd")
const Menu = preload("res://scripts/menu.gd")
const DUR := [9.0, 9.0, 8.0, 8.0]

static func total() -> float:
	return DUR[0] + DUR[1] + DUR[2] + DUR[3]

static func act_start(i: int) -> float:
	var s := 0.0
	for k in range(i):
		s += DUR[k]
	return s

static func act_of(t: float) -> int:
	for i in range(4):
		if t < act_start(i) + DUR[i]:
			return i
	return 3

static func update(m, dt: float) -> void:
	var before: float = m.finale_t
	m.finale_t = minf(m.finale_t + dt, total())
	var t: float = m.finale_t
	var cue := func(at: float) -> bool: return before < at and t >= at
	if cue.call(0.3):
		m.finale_say("finale_1")
	if cue.call(4.4):
		m.finale_say("finale_2")
		m.play_sfx("applause", 1.0, -10.0)
	for k in range(10):
		if cue.call(act_start(1) + 0.2 + k * 0.82):
			m.play_sfx("whoosh", 1.0 + k * 0.03, -8.0)
	if cue.call(act_start(1) + 0.1):
		m.play_sfx("applause", 1.0, -6.0)
	if cue.call(act_start(2)):
		m.play_sfx("fanfare", 1.0, -2.0)
		m.finale_say("finale_3")
	for k in range(9):
		if cue.call(act_start(2) + 0.6 + k * 0.8):
			m.play_sfx("firework", randf_range(0.85, 1.2), -6.0)
	if cue.call(act_start(3) + 0.2):
		m.play_sfx("drumroll", 1.0, -4.0)
	if cue.call(act_start(3) + 3.0):
		m.play_sfx("fanfare", 1.12, -3.0)
		m.play_sfx("applause", 1.0, -5.0)
		m.finale_say("finale_4")

static func caption(m, zh: String, y: float, fs: int, col: Color, a: float) -> void:
	var W: float = m.VS.x
	var s: String = m.tr_(zh)
	var lines: Array = m.wrap_lines(s, fs, W - 48)
	while lines.size() > 3 and fs > 20:
		fs -= 1
		lines = m.wrap_lines(s, fs, W - 48)
	var h := lines.size() * fs * 1.25 + 14
	m.rr(Rect2(12, y - 7, W - 24, h), Color(0, 0, 0, 0.66 * a), 14, Color(1, 0.8, 0.3, 0.7 * a), 2)
	var yy := y + fs
	for ln in lines:
		m.txt(ln, Vector2(12, yy), fs, Color(col.r, col.g, col.b, a), W - 24, HORIZONTAL_ALIGNMENT_CENTER, 6)
		yy += fs * 1.25

static func sparks(m, t: float, n: int, seed_: int, col: Color) -> void:
	var W: float = m.VS.x
	var H: float = m.VS.y
	for i in range(n):
		var h := float(hash(i * 7919 + seed_) % 10000) / 10000.0
		var h2 := float(hash(i * 104729 + seed_) % 10000) / 10000.0
		var life := fposmod(t * (0.35 + h2 * 0.5) + h, 1.0)
		var p := Vector2(W * h2 + sin(t * 2.0 + i) * 18.0, H * (1.05 - life * 1.1))
		var a := sin(life * PI)
		m.draw_circle(p, 1.5 + 2.8 * h, Color(col.r, col.g, col.b, a * 0.9))
		m.draw_line(p, p + Vector2(0, 8.0 + 10.0 * h), Color(col.r, col.g, col.b, a * 0.35), 2.0)

static func fireworks(m, t: float) -> void:
	var W: float = m.VS.x
	var H: float = m.VS.y
	var cols := [Color("ffd23a"), Color("fff1a8"), Color("ff9c2a"), Color("ff5a3a"), Color("8affc8")]
	for k in range(14):
		var born := 0.2 + k * 0.55
		var age := t - born
		if age < 0.0 or age > 1.8:
			continue
		var h := float(hash(k * 331) % 1000) / 1000.0
		var h2 := float(hash(k * 977) % 1000) / 1000.0
		var c := Vector2(W * (0.1 + 0.8 * h), H * (0.08 + 0.35 * h2))
		var col: Color = cols[k % cols.size()]
		var R: float = minf(W, H) * 0.28 * (1.0 - exp(-age * 3.2))
		var a := clampf(1.0 - age / 1.8, 0.0, 1.0)
		for j in range(34):
			var ang := j * TAU / 34.0 + k
			var d := Vector2(cos(ang), sin(ang))
			var p := c + d * R * (0.82 + 0.18 * float((j * 37) % 7) / 7.0) + Vector2(0, age * age * 34.0)
			m.draw_line(p - d * 12.0 * a, p, Color(col.r, col.g, col.b, a * 0.6), 2.0)
			m.draw_circle(p, 2.6 * a + 0.6, Color(col.r, col.g, col.b, a))

static func confetti(m, t: float) -> void:
	var W: float = m.VS.x
	var H: float = m.VS.y
	for i in range(110):
		var h := float(hash(i * 61) % 1000) / 1000.0
		var h2 := float(hash(i * 131) % 1000) / 1000.0
		var y := fposmod(h2 * H + t * (60.0 + 90.0 * h), H + 40.0) - 20.0
		var x := W * h + sin(t * 1.7 + i) * 22.0
		var ang := t * (2.0 + h * 3.0) + i
		var u := Vector2(cos(ang), sin(ang)) * 6.0
		var v := Vector2(-sin(ang), cos(ang)) * 2.6 * maxf(0.18, absf(cos(t * 3.0 + i)))
		var col: Color = Color.from_hsv(0.08 + 0.12 * h2, 0.75, 1.0) if i % 4 != 0 else Color.from_hsv(h, 0.6, 1.0)
		m.draw_poly(PackedVector2Array([Vector2(x, y) + u + v, Vector2(x, y) - u + v, Vector2(x, y) - u - v, Vector2(x, y) + u - v]), PackedColorArray([col, col, col, col]))

static func draw(m) -> void:
	var W: float = m.VS.x
	var H: float = m.VS.y
	var port: bool = m.layout_kind == "port"
	var t: float = m.finale_t
	var act := act_of(t)
	var lt := t - act_start(act)
	var fade := clampf(lt / 0.6, 0.0, 1.0)
	m.draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.01, 0.0))
	if act > 0 and fade < 1.0:
		_act(m, act - 1, DUR[act - 1], 1.0)
	_act(m, act, lt, fade)
	m.buttons.clear()
	var bh := 58.0
	var done := t >= total() - 0.05
	if done:
		var bw := minf(W * 0.44, 300.0)
		m._btn("finale_done", Rect2(W * 0.5 - bw * 0.5, H - bh - 12, bw, bh), "回主選單", Color("2e8b3a"), 30)
	else:
		m._btn("finale_skip", Rect2(W - 150, H - bh - 10, 140, bh), "略過", Color("4a3a30"), 27)
		for i in range(4):
			m.draw_circle(Vector2(22 + i * 24, H - bh * 0.5 - 10), 7.0, Color("ffd23a") if i <= act else Color(1, 1, 1, 0.25))

static func _act(m, act: int, lt: float, a: float) -> void:
	var W: float = m.VS.x
	var H: float = m.VS.y
	var port: bool = m.layout_kind == "port"
	var full := Rect2(0, 0, W, H)
	var cap_y := H - (210.0 if port else 190.0)
	var cfs := 30 if port else 32
	var gentle: bool = str(m.save.get("persona", "toxic")) == "gentle"
	if act == 0:
		var imgs := ["finale_1a", "finale_1b", "finale_1c"]
		var seg := 0 if lt < 3.4 else (1 if lt < 4.6 else 2)
		var starts := [0.0, 3.4, 4.6]
		var u: float = lt - starts[seg]
		var z := 1.04 + 0.05 * u / 4.0
		var shake := Vector2.ZERO
		if seg == 1:
			shake = Vector2(sin(lt * 46.0), cos(lt * 39.0)) * 6.0 * clampf(1.0 - u, 0.0, 1.0)
		var r := full.grow(12)
		r.position += shake
		Menu.cover(m, m.tex[imgs[seg]], r, Color(1, 1, 1, a), 0.35, z)
		if seg > 0 and u < 0.4:
			Menu.cover(m, m.tex[imgs[seg - 1]], full.grow(12), Color(1, 1, 1, a * (1.0 - u / 0.4)), 0.35, 1.09)
		sparks(m, lt, 40, 3, Color("ffb02e"))
		var line := ""
		if lt < 4.4:
			line = "恭喜你走完這十四道菜，每一步都看得出你的用心。" if gentle else "哼，別以為過完這十四道菜就了不起了……"
		else:
			line = "你的火候已經溫柔又精準，師父真的以你為榮！" if gentle else "……算我服了你！這手火候，連我都挑不出半點毛病！"
		caption(m, line, cap_y, cfs, Color("fff3d0"), a)
	elif act == 1:
		var nk := Progress.MAIN.size()
		var per := 8.6 / float(nk)
		var k := int(clampf((lt - 0.2) / per, 0.0, float(nk - 1)))
		var u := (lt - 0.2) - k * per
		var id: String = Progress.MAIN[k]
		if k > 0:
			Menu.cover(m, m.tex["hero_" + Progress.MAIN[k - 1]], full, Color(1, 1, 1, a), 0.55, 1.12)
		var e := 1.0 - pow(1.0 - clampf(u / (per * 0.4), 0.0, 1.0), 3.0)
		var sk := W * 0.18
		var x := W * (1.0 - e) * (1.0 if k % 2 == 0 else -1.0)
		var r := Rect2(x, 0, W, H)
		Menu.cover(m, m.tex["hero_" + id], r, Color(1, 1, 1, a), 0.55, 1.02 + 0.10 * clampf(u / per, 0.0, 1.0))
		if e < 0.999:
			var edge := x if k % 2 == 0 else x + W
			m.draw_line(Vector2(edge + sk * 0.2, 0), Vector2(edge - sk * 0.2, H), Color(1, 0.85, 0.4, a), 10.0)
		sparks(m, lt, 55, 11, Color("ffd23a"))
		var idx: int = Menu.dish_index(m, id)
		m.rr(Rect2(12, 16, W - 24, 66), Color(0, 0, 0, 0.6 * a), 14, Color(1, 0.8, 0.3, a), 3)
		var nm: String = m.tr_(m.DISHES[idx].name)
		m.txt_center(nm, Rect2(20, 16, W - 40, 66), m._fit(nm, 38, W - 56, 24), Color(1, 0.95, 0.8, a), 8)
		m.txt_center("%d / %d" % [k + 1, nk], Rect2(0, H - 140, W, 50), 34, Color(1, 0.85, 0.35, a), 8)
	elif act == 2:
		m.draw_rect(full, Color(0.10, 0.03, 0.02, a))
		for i in range(2):
			var bx := W * (0.18 if i == 0 else 0.82)
			var sw := sin(lt * 0.9 + i * PI) * W * 0.14
			m.draw_poly(PackedVector2Array([Vector2(bx, -20), Vector2(W * 0.5 + sw - W * 0.20, H), Vector2(W * 0.5 + sw + W * 0.20, H)]),
				PackedColorArray([Color(1, 0.9, 0.5, 0.34 * a), Color(1, 0.9, 0.5, 0.0), Color(1, 0.9, 0.5, 0.0)]))
		var pop := clampf(lt / 0.9, 0.0, 1.0)
		var back: float = 1.0 + 2.7 * pow(pop - 1.0, 3.0) + 1.7 * pow(pop - 1.0, 2.0)
		var ms := minf(W * 0.92, H * 0.50) * maxf(back, 0.05)
		var mc := Vector2(W * 0.5, H * (0.38 if port else 0.47))
		var mr := Rect2(mc - Vector2(ms * 0.66, ms * 0.5), Vector2(ms * 1.32, ms))
		m._glow(mr.grow(ms * 0.35), Color("ffd23a"), a * (0.55 + 0.2 * sin(lt * 3.0)))
		Menu.cover(m, m.tex["finale_medal"], mr, Color(1, 1, 1, a), 0.5, 1.0 + 0.04 * sin(lt))
		m.rr(mr, Color(0, 0, 0, 0), 20, Color(1, 0.82, 0.3, a), 6)
		fireworks(m, lt)
		confetti(m, lt)
		var tfs: int = m._fit(m.tr_("火候大師"), 72 if port else 68, W - 40, 34)
		var ty := mr.position.y - tfs * 1.85
		ty = maxf(ty, 8.0)
		m.txt_center("火候大師", Rect2(0, ty, W, tfs * 1.2), tfs, Color(1, 0.86, 0.32, a), 14)
		var e_fs: int = m._fit("MASTER OF HEAT", int(tfs * 0.5), W - 40, 20)
		if m.lang != "en":
			m.txt_center("MASTER OF HEAT", Rect2(0, ty + tfs * 1.12, W, e_fs * 1.3), e_fs, Color(1, 0.96, 0.8, a), 8)
		var info: String = m.tr_("金星 %d / %d　主線 %d / %d 全通關") % [Progress.total_stars(m.save), Progress.max_stars(), Progress.main_cleared(m.save), Progress.MAIN.size()]
		caption(m, info, minf(mr.end.y + 18, H - 170), cfs, Color("ffe27a"), a)
	else:
		m.draw_rect(full, Color(0.02, 0.01, 0.02, a))
		var dim := clampf(lt / 1.2, 0.0, 1.0)
		var s := minf(W - 30, (H - 280) * 1.33)
		var r := Rect2(W * 0.5 - s * 0.5, H * 0.45 - s * 0.375, s, s * 0.75)
		var reveal := clampf((lt - 2.6) / 1.4, 0.0, 1.0)
		m.draw_poly(PackedVector2Array([Vector2(W * 0.5, -40), Vector2(r.position.x - 20, r.end.y + 30), Vector2(r.end.x + 20, r.end.y + 30)]),
			PackedColorArray([Color(1, 0.92, 0.6, 0.42 * dim * a), Color(1, 0.9, 0.5, 0.02), Color(1, 0.9, 0.5, 0.02)]))
		if reveal > 0.0:
			m._glow(r.grow(s * 0.3), Color("ffd23a"), reveal * a * 0.8)
		var v := 0.07 + 0.93 * reveal
		Menu.cover(m, m.tex["hero_pork_belly"], r, Color(v, v * (0.9 + 0.1 * reveal), v * (0.8 + 0.2 * reveal), a * dim), 0.55, 1.0 + 0.05 * clampf(lt / 8.0, 0.0, 1.0))
		m.rr(r, Color(0, 0, 0, 0), 14, Color(1, 0.82, 0.3, a * dim), 5)
		if reveal <= 0.05:
			m.txt_center("？？？", r, 90, Color(1, 0.85, 0.35, a * dim), 12)
		else:
			sparks(m, lt, 60, 23, Color("fff1a8"))
			confetti(m, lt)
		var tt := "隱藏料理解鎖！" if reveal > 0.3 else "還沒結束……"
		var fs: int = m._fit(m.tr_(tt), 52, W - 30, 28)
		m.txt_center(tt, Rect2(0, maxf(r.position.y - fs * 1.7, 14), W, fs * 1.3), fs, Color(1, 0.86, 0.32, a), 12)
		if reveal > 0.5:
			caption(m, "主廚秘製脆皮豬五花，等你來挑戰！", minf(r.end.y + 20, H - 165), cfs, Color("fff3d0"), a * clampf((reveal - 0.5) * 2.0, 0.0, 1.0))
