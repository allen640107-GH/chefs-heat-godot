extends RefCounted
## v2.3：寫實火候畫面、手勢操作與震動、火候音效。
## 由 main.gd 呼叫；所有狀態放在 main 的 v23 字典。

const DishesNew = preload("res://scripts/dishes_new.gd")
const DishesPlus = preload("res://scripts/dishes_plus.gd")

const TEX := ["fx23_steam", "fx23_smoke_black", "fx23_bubbles", "fx23_sear", "fx23_char"]
const MASK_GROUPS := ["bl", "cb", "chicken", "egg", "egg_f", "greens", "greens_f", "gyoza", "gyoza_f", "pb", "pb_f", "rb",
	"salmon", "salmon_f", "sb", "sb_f", "scramble", "scramble_f", "sh", "sh_f", "steak", "steak_f", "tf", "tk", "tk_f"]
const DISH_GROUP := {"egg": "egg", "greens": "greens", "scramble": "scramble", "steak": "steak", "salmon": "salmon", "gyoza": "gyoza",
	"chicken": "chicken", "shrimp": "sh", "teriyaki": "tk", "sanbei": "sb", "pork_belly": "pb", "tofu": "tf", "scallion": "cb",
	"ribs": "rb", "brulee": "bl"}
# 淺色或湯汁料理的上色疊圖強度較柔和，保留原本食材色澤
const LIGHT_DISHES := ["egg", "scramble", "greens", "brulee"]

# 每道菜的手勢 → 動作鍵（依真實烹飪動作；沒有列出的手勢不會觸發任何動作）
# flip 往上滑翻面／翻動、circle 畫圈翻炒、tilt 傾斜鍋子淋油（奶油）、hold 按住壓煎／按壓
const GESTURES := {
	"egg": {},
	"greens": {"circle": ["stir"]},
	"scramble": {"circle": ["stir"]},
	"tofu": {"hold": ["pat"], "flip": ["flip"]},
	"shrimp": {"circle": ["butter_toss"]},
	"scallion": {"hold": ["press"], "flip": ["flip"]},
	"salmon": {"flip": ["flip"], "tilt": ["baste"]},
	"gyoza": {},
	"teriyaki": {"flip": ["flip"]},
	"steak": {"flip": ["flip"], "tilt": ["butter"]},
	"chicken": {"circle": ["turn"]},
	"ribs": {"circle": ["turn", "coat"]},
	"sanbei": {},
	"brulee": {"hold": ["torch"]},
	"pork_belly": {"flip": ["flip"]},
}
const GESTURE_LABEL := {"flip": "往上滑：翻面", "circle": "畫圈：翻炒", "tilt": "左右傾斜：淋油", "hold": "按住：壓煎"}

static func load_textures(m) -> void:
	for n in TEX:
		m.tex[n] = m._lt(m.IMG + n + ".png")
	for g in MASK_GROUPS:
		m.tex["mask23_" + g] = m._lt(m.IMG + "mask23_%s.png" % g)

static func init(m) -> void:
	m.v23 = {"brown": 0.0, "crisp": 0.0, "burn": 0.0, "steam": 0.0, "bubbles": 0.0, "smoke": 0.0,
		"cam": 0.0, "cam_t": 0.0, "serve_zoom": 0.0, "gest_down": false, "gest_pts": [], "gest_t": 0.0,
		"gest_hold_done": false, "gest_last": "", "gest_count": 0, "gest_from_button": false,
		"vib_supported": false, "vib_calls": 0, "vib_last": "", "burn_mix": 0.0, "tilt_base": 0.0, "tilt_seen": false,
		"bub_phase": 0.0, "fx_center": Vector2.ZERO, "fx_psz": Vector2.ZERO, "fx_ceil": 0.0, "fx_active": false}
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
		(function(){
		  if (window.__chGest) return;
		  window.__chGest = {tilt: 0, vib: [], vibOK: false};
		  try {
		    var G = window.__chGest;
		    G.queue = []; G.current = null; G.active = null;
		    function point(e) {
		      var c = document.querySelector('canvas');
		      var r = c ? c.getBoundingClientRect() : {left:0, top:0, width:innerWidth, height:innerHeight};
		      return [(e.clientX-r.left)/Math.max(r.width,1), (e.clientY-r.top)/Math.max(r.height,1), e.timeStamp/1000, performance.now()/1000];
		    }
		    window.addEventListener('pointerdown', function(e) {
		      if (!e.isPrimary || (e.pointerType === 'mouse' && e.button !== 0)) return;
		      G.current = {id:e.pointerId, pts:[point(e)], done:false};
		      G.queue.push(G.current);
		      if (G.queue.length > 20) G.queue.shift();
		    }, true);
		    window.addEventListener('pointermove', function(e) {
		      if (G.current && !G.current.done && e.pointerId === G.current.id) {
		        G.current.pts.push(point(e));
		        if (G.current.pts.length > 200) G.current.pts.splice(1,1);
		      }
		    }, true);
		    function end(e) {
		      if (G.current && !G.current.done && e.pointerId === G.current.id) {
		        G.current.pts.push(point(e)); G.current.done = true;
		      }
		    }
		    window.addEventListener('pointerup', end, true);
		    window.addEventListener('pointercancel', end, true);
		  } catch(e) {}
		  try { window.__chGest.vibOK = (typeof navigator !== 'undefined') && (typeof navigator.vibrate === 'function'); } catch(e) {}
		  try {
		    window.addEventListener('deviceorientation', function(e){
		      if (e && typeof e.gamma === 'number') window.__chGest.tilt = e.gamma;
		    }, true);
		  } catch(e) {}
		})();
		""", true)
		m.v23.vib_supported = bool(JavaScriptBridge.eval("!!(window.__chGest && window.__chGest.vibOK)", true))

static func vibrate(m, pattern, tag: String) -> void:
	# Android 支援時震動；不支援（iOS、電腦）或被瀏覽器拒絕時安靜略過，不可產生錯誤
	m.v23.vib_calls = int(m.v23.vib_calls) + 1
	m.v23.vib_last = tag
	if not OS.has_feature("web"):
		return
	var arg := str(pattern) if typeof(pattern) == TYPE_INT else JSON.stringify(pattern)
	JavaScriptBridge.eval("try{if(navigator&&typeof navigator.vibrate==='function'){navigator.vibrate(%s);}}catch(e){}" % arg, true)

# ------------------------------------------------------------------
# 熟度指標：回傳 [上色 0..1, 焦脆 0..1, 接近燒焦 0..1]
# ------------------------------------------------------------------
static func _c(x: float, a: float, b: float) -> float:
	return clampf((x - a) / (b - a), 0.0, 1.0)

static func levels(S: Dictionary) -> Array:
	var d: String = S.dish
	var brown := 0.0
	var burn := 0.0
	var food: bool = S.get("food", false)
	match d:
		"egg":
			if food:
				brown = _c(float(S.white), 0.2, 1.0) * 0.65 + _c(float(S.bottom), 0.0, 0.6) * 0.35
				burn = maxf(_c(float(S.bottom), 0.35, 1.0), 0.65 if S.broken else 0.0)
		"steak":
			var up: float = S.side_b if int(S.face) == 0 else S.side_a
			brown = _c(up, 0.05, 0.9) if int(S.flips) > 0 else _c(float(S.side_a), 0.1, 0.8) * 0.5
			burn = _c(maxf(S.side_a, S.side_b), 0.95, 1.32)
		"scramble":
			if food:
				brown = _c(float(S.set), 0.3, 1.0) * 0.55
				burn = maxf(_c(float(S.bottom), 0.3, 0.85), _c(float(S.dry), 0.25, 0.65))
		"greens":
			if S.get("greens", false):
				brown = _c(float(S.green), 0.55, 1.1) * 0.45
				burn = _c(float(S.burn), 0.15, 0.65)
		"chicken":
			if food:
				brown = _c(float(S.surf), 0.1, 0.9)
				burn = _c(float(S.surf), 0.95, 1.35)
		"salmon":
			if food:
				if int(S.face) == 0:
					brown = _c(float(S.skin), 0.1, 0.85) * 0.5
				else:
					brown = _c(float(S.skin), 0.3, 1.0)
				burn = maxf(_c(float(S.skin), 1.05, 1.4), _c(float(S.flesh), 0.85, 1.2))
		"gyoza":
			if food and not S.covered:
				brown = maxf(_c(float(S.bottom), 0.1, 0.6), _c(float(S.crust), 0.1, 0.85))
				burn = maxf(_c(float(S.crust), 1.1, 1.45), _c(float(S.bottom), 1.3, 1.7))
		"tofu":
			if food:
				brown = _c(DishesPlus._side(S), 0.1, 0.9)
				burn = _c(float(S.burn), 0.1, 0.8)
		"scallion":
			if food:
				var v := (float(S.side_a) + float(S.side_b)) * 0.5 if int(S.flips) > 0 else float(S.side_a) * 0.6
				brown = _c(v, 0.1, 0.9)
				burn = _c(float(S.burn), 0.1, 0.8)
		"ribs":
			if food:
				brown = maxf(_c(float(S.fried), 0.1, 0.95), 0.65 + _c(float(S.sauce), 0.0, 0.9) * 0.35 if S.get("sauced", false) else 0.0)
				burn = _c(float(S.burn), 0.1, 0.8)
		"brulee":
			var st := int(S.stage)
			food = st >= 1
			if st == 2:
				brown = _c(float(S.set), 0.1, 1.0) * 0.25
			elif st >= 6:
				brown = 0.25 + _c(float(S.caramel), 0.0, 0.95) * 0.75
			if st == 7:
				burn = _c(float(S.caramel), 1.15, 1.7)
			burn = maxf(burn, _c(float(S.curdle), 0.3, 1.0))
		_:
			if DishesNew.has(d) and int(S.step) > 0:
				food = true
				var n_ph := maxi(DishesNew.phases(S).size(), 1)
				var base_b: float = float(maxi(int(S.step) - 1, 0)) / float(n_ph) * 0.6
				brown = clampf(base_b + _c(float(S.prog), 0.08, 1.1) * 0.45, 0.0, 1.0)
				if d == "shrimp" and int(S.step) >= 3:
					brown = maxf(brown, 0.75)
				burn = _c(float(S.burn), 0.1, 0.8)
	var crisp := clampf(brown * 0.85 + burn * 0.3, 0.0, 1.0)
	if not food:
		return [0.0, 0.0, burn]
	return [clampf(brown, 0.0, 1.0), crisp, clampf(burn, 0.0, 1.0)]

static func mask_for(m, img_name: String) -> Texture2D:
	var g: String = DISH_GROUP.get(m.S.dish, "egg")
	if img_name.ends_with("_f") and m.tex.has("mask23_" + g + "_f"):
		g += "_f"
	return m.tex.get("mask23_" + g)

static func update(m, dt: float) -> void:
	var v: Dictionary = m.v23
	v.cam_t = float(v.cam_t) + dt
	v.cam = maxf(0.0, float(v.cam) - dt * 2.4)
	if m.screen == "result":
		v.serve_zoom = minf(1.0, float(v.serve_zoom) + dt / 1.6)
	if m.screen != "play" or m.S.is_empty():
		hide_overlays(m)
		v.steam = move_toward(float(v.steam), 0.0, dt)
		v.smoke = move_toward(float(v.smoke), 0.0, dt)
		v.bubbles = move_toward(float(v.bubbles), 0.0, dt)
		return
	var lv := levels(m.S)
	v.brown = lv[0]; v.crisp = lv[1]; v.burn = lv[2]
	var pan: float = m.S.pan
	var food: bool = m.S.get("food", false) or (m.S.dish == "brulee" and int(m.S.stage) >= 1)
	var steam_t := 0.0
	var bub_t := 0.0
	if food and pan > 95.0 and not m.S.get("done", false):
		steam_t = clampf((pan - 95.0) / 90.0, 0.0, 1.0) * (1.0 - float(lv[2]) * 0.6)
		if m.S.dish != "chicken" and (m.S.get("oil", false) or m.S.dish in ["steak", "pork_belly", "ribs"] or DishesNew.has(m.S.dish)):
			bub_t = clampf((pan - 110.0) / 90.0, 0.0, 1.0)
		elif m.S.dish == "chicken":
			bub_t = clampf((pan - 110.0) / 80.0, 0.0, 1.0)
	if m.S.dish == "gyoza" and float(m.S.get("water", 0.0)) > 0.03:
		steam_t = maxf(steam_t, 0.9)
	if m.S.dish == "brulee" and int(m.S.stage) == 2:
		steam_t = maxf(steam_t, 0.55)
		bub_t = maxf(bub_t, 0.35)
	var smoke_t := float(lv[2])
	if food and pan > 215.0:
		smoke_t = maxf(smoke_t, clampf((pan - 215.0) / 25.0, 0.0, 0.6))
	v.steam = move_toward(float(v.steam), steam_t, dt * 1.5)
	v.bubbles = move_toward(float(v.bubbles), bub_t, dt * 1.5)
	v.smoke = move_toward(float(v.smoke), smoke_t, dt * 1.2)
	v.bub_phase = float(v.bub_phase) + dt
	_hold_check(m)
	_tilt_check(m)

# ------------------------------------------------------------------
# 繪製
# ------------------------------------------------------------------
static func _sprite(node: CanvasItem, key: String) -> Sprite2D:
	var s: Sprite2D = node.get_node_or_null(key)
	if s == null:
		s = Sprite2D.new()
		s.name = key
		s.centered = true
		node.add_child(s)
	return s

static func _fx_node(m) -> Node2D:
	var n: Node2D = m.get_node_or_null("v23_fx")
	if n == null:
		n = Node2D.new()
		n.name = "v23_fx"
		n.z_index = 1
		m.add_child(n)
		n.draw.connect(func(): _draw_fx_on(m, n))
	return n

static func _place(s: Sprite2D, tex: Texture2D, r: Rect2, rot: float, pivot: Vector2, cam: Vector2) -> void:
	s.texture = tex
	s.centered = true
	var ts := tex.get_size()
	s.scale = Vector2(r.size.x / ts.x, r.size.y / ts.y)
	s.position = pivot + (r.get_center() - pivot).rotated(rot) + cam
	s.rotation = rot

static func hide_overlays(m) -> void:
	for k in ["v23_sear", "v23_char", "v23_fx"]:
		var s = m.get_node_or_null(k)
		if s:
			s.visible = false
	if m.v23 is Dictionary:
		m.v23["fx_active"] = false

static func draw_food_overlay(m, imgs: Array, r: Rect2, rot: float) -> void:
	# 在食物圖層之後疊上：逐步變深＋金黃焦脆紋理＋接近燒焦的焦黑紋理
	if m.screen != "play" or m.paused or m.confirm_quit:
		hide_overlays(m)
		return
	var v: Dictionary = m.v23
	var top = imgs
	while top[0] is Array:
		top = top[1] if float(top[2]) > 0.5 else top[0]
	var nm := str(top[0]) if float(top[2]) <= 0.5 or str(top[1]) == "" else str(top[1])
	if m._skin_pan() != "" and m.tex.has(nm + "_f") and m.tex[nm + "_f"] != null:
		nm += "_f"
	var mask: Texture2D = mask_for(m, nm)
	if mask == null or r.size.x <= 1.0 or r.size.y <= 1.0:
		hide_overlays(m)
		return
	var cam := camera_offset(m)
	var pivot: Vector2 = r.get_center()
	var brown: float = v.brown
	var crisp: float = v.crisp
	var burn: float = v.burn
	var sear_cap := 0.22 if (m.S.dish in LIGHT_DISHES) else 0.38
	var sear: Sprite2D = _sprite(m, "v23_sear")
	var ch: Sprite2D = _sprite(m, "v23_char")
	var mat: ShaderMaterial = sear.material
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = load("res://assets/shaders/v23_overlay.gdshader")
		sear.material = mat
		var mat2 := ShaderMaterial.new()
		mat2.shader = mat.shader
		ch.material = mat2
	sear.visible = crisp > 0.02
	_place(sear, m.tex["fx23_sear"], r, rot, pivot, cam)
	mat.set_shader_parameter("mask_tex", mask)
	mat.set_shader_parameter("amount", clampf(crisp * sear_cap, 0.0, sear_cap))
	mat.set_shader_parameter("darken", clampf(brown, 0.0, 1.0))
	var matc: ShaderMaterial = ch.material
	ch.visible = burn > 0.03
	_place(ch, m.tex["fx23_char"], r, rot, pivot, cam)
	matc.set_shader_parameter("mask_tex", mask)
	matc.set_shader_parameter("amount", clampf(pow(burn, 1.15) * 0.54, 0.0, 0.54))
	matc.set_shader_parameter("darken", 0.0)

static func draw_fx(m, center: Vector2, psz: Vector2, ceil_y: float) -> void:
	# 把蒸氣、油泡、黑煙交給最上層 v23_fx 節點繪製，確保浮在食物焦脆層之上
	var v: Dictionary = m.v23
	if m.screen != "play" or m.paused or m.confirm_quit:
		hide_overlays(m)
		return
	var cam := camera_offset(m)
	v.fx_center = center + cam
	v.fx_psz = psz
	v.fx_ceil = ceil_y
	v.fx_active = true
	var n := _fx_node(m)
	n.visible = true
	n.queue_redraw()

static func _draw_fx_on(m, ci: CanvasItem) -> void:
	var v: Dictionary = m.v23
	if not bool(v.get("fx_active", false)) or m.screen != "play" or m.paused or m.confirm_quit:
		return
	var center: Vector2 = v.fx_center
	var psz: Vector2 = v.fx_psz
	var ceil_y: float = v.fx_ceil
	var steam: float = v.steam
	var bub: float = v.bubbles
	var smoke: float = v.smoke
	var t: float = m.t_anim
	if bub > 0.02:
		var bt: Texture2D = m.tex["fx23_bubbles"]
		# 4 處油泡分布在食物外緣油面，不擋住食物中心
		var offs := [Vector2(-0.26, 0.14), Vector2(0.25, 0.13), Vector2(-0.20, -0.07), Vector2(0.22, -0.05)]
		for i in range(4):
			var ph := fmod(t * (0.55 + 0.18 * i) + i * 0.27, 1.0)
			var sz := psz.x * (0.13 + 0.025 * (i % 2)) * (0.88 + 0.14 * sin(ph * TAU))
			var o: Vector2 = offs[i]
			var p := center + Vector2(psz.x * o.x, psz.y * (o.y + 0.015 * sin(t * 2.4 + i)))
			var a := bub * (0.28 + 0.36 * sin(ph * PI))
			ci.draw_set_transform(p, sin(t * 0.7 + i) * 0.45, Vector2.ONE)
			ci.draw_texture_rect(bt, Rect2(-sz * 0.5, -sz * 0.3, sz, sz * 0.6), false, Color(1, 1, 1, a))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if steam > 0.02:
		var stt: Texture2D = m.tex["fx23_steam"]
		for i in range(3):
			var ph := fmod(t * 0.28 + i * 0.333, 1.0)
			var h := psz.y * (0.42 + 0.25 * ph)
			var w := h * stt.get_width() / stt.get_height()
			var p := center + Vector2(psz.x * (-0.16 + 0.16 * i) + sin(t * 1.3 + i * 2.0) * psz.x * 0.03, -psz.y * (0.12 + 0.42 * ph))
			var head := clampf((p.y - h * 0.5 - ceil_y) / (psz.y * 0.2), 0.0, 1.0)
			var a := steam * 0.55 * sin(ph * PI) * head
			if a <= 0.01:
				continue
			ci.draw_texture_rect(stt, Rect2(p.x - w * 0.5, p.y - h * 0.5, w, h), false, Color(1, 1, 1, a))
	if smoke > 0.02:
		var sk: Texture2D = m.tex["fx23_smoke_black"]
		for i in range(3):
			var ph := fmod(t * 0.22 + i * 0.333, 1.0)
			var h := psz.y * (0.55 + 0.35 * ph)
			var w := h * sk.get_width() / sk.get_height()
			var p := center + Vector2(psz.x * (-0.12 + 0.12 * i) + sin(t * 0.9 + i) * psz.x * 0.05, -psz.y * (0.15 + 0.5 * ph))
			var head := clampf((p.y - h * 0.5 - ceil_y) / (psz.y * 0.2), 0.0, 1.0)
			var a := smoke * 0.74 * sin(ph * PI) * head
			if a <= 0.01:
				continue
			ci.draw_texture_rect(sk, Rect2(p.x - w * 0.5, p.y - h * 0.5, w, h), false, Color(1, 1, 1, a))

static func camera_offset(m) -> Vector2:
	var v: Dictionary = m.v23
	var c: float = v.cam
	if c <= 0.0:
		return Vector2.ZERO
	var t: float = v.cam_t
	return Vector2(sin(t * 70.0), cos(t * 53.0)) * 9.0 * c

# ------------------------------------------------------------------
# 手勢
# ------------------------------------------------------------------
static func _canvas_pos(m, pos: Vector2) -> Vector2:
	return m.get_viewport().get_canvas_transform().affine_inverse() * pos

static func begin_dom(m) -> void:
	if not OS.has_feature("web"):
		return
	var raw = JavaScriptBridge.eval("(function(){var g=window.__chGest;if(!g||!g.queue)return '';g.active=g.queue.length?g.queue.shift():null;return g.active?'1':'';})()", true)
	m.v23["gest_dom"] = str(raw) == "1"

static func _sync_dom(m) -> void:
	var v: Dictionary = m.v23
	if not v.get("gest_dom", false) or not OS.has_feature("web"):
		return
	var raw = JavaScriptBridge.eval("(function(){var g=window.__chGest;if(!g||!g.active)return '';return JSON.stringify({pts:g.active.pts,now:performance.now()/1000,done:g.active.done});})()", true)
	if raw == null or str(raw) == "":
		return
	var data = JSON.parse_string(str(raw))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var src: Array = data.get("pts", [])
	if src.is_empty():
		return
	var size: Vector2 = m.get_viewport_rect().size
	var origin: Vector2 = v.get("gest_origin", Vector2.ZERO)
	var first: Array = src[0]
	var pts := []
	var ts := []
	for q in src:
		pts.append(origin + Vector2((float(q[0]) - float(first[0])) * size.x, (float(q[1]) - float(first[1])) * size.y))
		ts.append(float(q[2]))
	v.gest_pts = pts
	v.gest_ts = ts
	v.gest_dom_now = float(data.get("now", ts[-1]))
	v.gest_t0 = float(ts[0])

static func pointer_down(m, pos: Vector2) -> void:
	var v: Dictionary = m.v23
	v.gest_down = false
	if m.screen != "play" or m.paused or m.confirm_quit or m.S.is_empty() or m.S.get("done", false):
		return
	var p := _canvas_pos(m, pos)
	if m._button_at(pos) != "":
		return
	var stage: Rect2 = m.ui.get("stage", Rect2())
	if not stage.has_point(p):
		return
	v.gest_down = true
	v.gest_origin = p
	v.gest_pts = [p]
	v.gest_ts = [_now()]
	v.gest_t0 = _now()
	v.gest_t = 0.0
	v.gest_hold_done = false
	_sync_dom(m)

static func pointer_move(m, pos: Vector2) -> void:
	var v: Dictionary = m.v23
	if not v.gest_down:
		return
	if v.get("gest_dom", false):
		_sync_dom(m)
		return
	var p := _canvas_pos(m, pos)
	var pts: Array = v.gest_pts
	if pts.is_empty() or (p - (pts[-1] as Vector2)).length() > 4.0:
		pts.append(p)
		var ts: Array = v.get("gest_ts", [])
		ts.append(_now())
		if pts.size() > 160:
			pts.pop_front()
			if ts.size() > 1:
				ts.pop_front()
		v.gest_ts = ts

static func pointer_up(m, pos: Vector2) -> void:
	var v: Dictionary = m.v23
	if not v.gest_down:
		return
	v.gest_down = false
	pointer_move(m, pos)
	var pts: Array = v.gest_pts
	# 即使先前已判定為長按，放手時仍依整段路徑判斷滑動／畫圈：
	# A swipe up after a pause still flips (a hold action already triggered is not undone)
	if pts.size() < 2:
		return
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[-1]
	var stage: Rect2 = m.ui.get("stage", Rect2())
	var unit: float = maxf(minf(stage.size.x, stage.size.y), 100.0)
	var d := b - a
	# Use event timestamps for the time since movement began, so the pause is not counted and low FPS does not matter
	var move_t := _move_duration(v, pts, unit)
	if move_t < 2.5 and d.y < -unit * 0.16 and absf(d.y) > absf(d.x) * 1.3:
		trigger(m, "flip")
		return
	if absf(d.x) > unit * 0.22 and absf(d.x) > absf(d.y) * 1.6 and move_t < 3.0:
		trigger(m, "tilt")
		return
	if _is_circle(pts, unit):
		trigger(m, "circle")

static func _is_circle(pts: Array, unit: float) -> bool:
	if pts.size() < 8:
		return false
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var total := 0.0
	var prev: float = (pts[0] - c).angle()
	var radius := 0.0
	for p in pts:
		radius += (p - c).length()
	radius /= pts.size()
	if radius < unit * 0.06:
		return false
	for i in range(1, pts.size()):
		var an: float = (pts[i] - c).angle()
		total += wrapf(an - prev, -PI, PI)
		prev = an
	var close: float = ((pts[-1] as Vector2) - (pts[0] as Vector2)).length()
	return absf(total) > TAU * 0.7 and close < radius * 1.6

static func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0

static func _move_duration(v: Dictionary, pts: Array, unit: float) -> float:
	var ts: Array = v.get("gest_ts", [])
	if ts.size() != pts.size() or ts.is_empty():
		return 0.0
	var start := 0
	for i in range(pts.size()):
		if ((pts[i] as Vector2) - (pts[0] as Vector2)).length() > unit * 0.03:
			start = maxi(i - 1, 0)
			break
	return maxf(float(ts[-1]) - float(ts[start]), 0.0)

static func _hold_check(m) -> void:
	var v: Dictionary = m.v23
	if not v.gest_down or v.gest_hold_done:
		return
	_sync_dom(m)
	# 這道菜沒有長按動作：不把觸控判定為長按，之後的滑動一律有效
	var mp: Dictionary = GESTURES.get(m.S.get("dish", ""), {}) if not m.S.is_empty() else {}
	if not mp.has("hold"):
		return
	# 用按下事件的時間戳計算按住時間，不用每幀累加
	var held: float = _now() - float(v.get("gest_t0", _now()))
	if v.get("gest_dom", false):
		held = float(v.get("gest_dom_now", 0.0)) - float(v.get("gest_t0", 0.0))
		var dom_ts: Array = v.get("gest_ts", [])
		var raw_done = JavaScriptBridge.eval("!!(window.__chGest && window.__chGest.active && window.__chGest.active.done)", true)
		if bool(raw_done) and not dom_ts.is_empty():
			held = float(dom_ts[-1]) - float(v.get("gest_t0", 0.0))
	if float(v.gest_t) > 0.0:
		held = maxf(held, float(v.gest_t))   # 測試指令指定的按住秒數
	if held < 0.55:
		return
	var pts: Array = v.gest_pts
	var moved := 0.0
	for p in pts:
		moved = maxf(moved, ((p as Vector2) - (pts[0] as Vector2)).length())
	var stage: Rect2 = m.ui.get("stage", Rect2())
	if moved < maxf(minf(stage.size.x, stage.size.y), 100.0) * 0.06:
		v.gest_hold_done = true
		trigger(m, "hold")

static func _tilt_check(m) -> void:
	# 手機傾斜：左右傾角變化超過 22 度視為「傾斜鍋子」
	if not OS.has_feature("web") or m.screen != "play":
		return
	var v: Dictionary = m.v23
	var g := float(JavaScriptBridge.eval("(window.__chGest ? window.__chGest.tilt : 0)", true))
	if not v.tilt_seen:
		v.tilt_seen = true
		v.tilt_base = g
		return
	if absf(g - float(v.tilt_base)) > 22.0:
		v.tilt_base = g
		trigger(m, "tilt")
	else:
		v.tilt_base = lerpf(float(v.tilt_base), g, 0.01)

static func enabled_action(m, id: String) -> bool:
	for a in m._action_buttons():
		if a[0] == id:
			return bool(a[3])
	return false

static func trigger(m, g: String) -> bool:
	var v: Dictionary = m.v23
	if m.screen != "play" or m.S.is_empty() or m.paused:
		return false
	var mp: Dictionary = GESTURES.get(m.S.dish, {})
	if not mp.has(g):
		v.gest_last = g + ":none"
		return false
	for id in mp[g]:
		if enabled_action(m, id):
			v.gest_last = g + ":" + id
			v.gest_count = int(v.gest_count) + 1
			m.act(id)
			vibrate(m, 35 if g != "hold" else [20, 30, 40], g)
			return true
	v.gest_last = g + ":disabled"
	return false

static func on_action(m, id: String) -> void:
	# 按鈕或手勢完成動作後的震動與鏡頭晃動
	var v: Dictionary = m.v23
	if id == "flip":
		v.cam = 1.0
		vibrate(m, 30, "flip")
	elif id in ["serve"]:
		vibrate(m, [25, 40, 25], "serve")
	elif id in ["press", "pat", "torch"]:
		vibrate(m, 18, id)

static func result_zoom(m) -> float:
	# 擺盤特寫：先拉近，再慢慢回到完整畫面
	var t: float = m.v23.serve_zoom
	if t >= 1.0:
		return 1.0
	return 1.0 + 0.32 * sin(clampf(t, 0.0, 1.0) * PI) * (1.0 - t * 0.3)
