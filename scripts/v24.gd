extends RefCounted
## v2.4：大廚表情反應、擺盤動畫、分享結果圖、客人點單與小費、廚房突發狀況（油爆／起火）。
## 由 main.gd 在少數掛鉤呼叫；狀態放在 m.v24。

const Progress = preload("res://scripts/progress.gd")
const V23 = preload("res://scripts/v23.gd")

const TEX := {
	"chef24_frown": "png", "chef24_shake": "png", "chef24_clap": "png",
	"customer24_a": "png", "customer24_b": "png", "customer24_c": "png",
	"lid24": "png", "flare24": "png", "splatter24": "png", "plate24": "png", "sharecard24": "webp",
}
const LATE := ["steak", "chicken", "ribs", "sanbei", "brulee", "pork_belly"]
## 各道菜的突發狀況種類（讓處理方式不完全相同）
const INCIDENT_KIND := {"steak": "flare", "chicken": "splatter", "ribs": "flare", "sanbei": "splatter", "brulee": "flare", "pork_belly": "splatter"}
const INCIDENT_LIMIT := 7.0     # 幾秒內沒處理就算放任
const LID_TIME := 2.6

const CUSTOMERS := ["customer24_a", "customer24_b", "customer24_c"]

## 點單：kind = doneness（熟度）／texture（口感）／time（時間）
const ORDERS := {
	"egg": {"kind": "doneness", "text": "蛋白要凝固、蛋黃保持半熟", "hint": "中小火慢煎，蛋白凝固就起鍋"},
	"greens": {"kind": "texture", "text": "青菜要翠綠爽脆", "hint": "大火快炒，收汁剛好就起鍋"},
	"scramble": {"kind": "doneness", "text": "炒蛋要柔滑、剛剛凝固", "hint": "邊炒邊看，蛋液凝固就起鍋"},
	"tofu": {"kind": "texture", "text": "豆腐要金黃、外酥內嫩", "hint": "擦乾水分再下鍋，結皮後只翻一次"},
	"shrimp": {"kind": "doneness", "text": "蝦子要剛好熟、不要過老", "hint": "蝦子變紅捲曲就起鍋"},
	"scallion": {"kind": "texture", "text": "蔥油餅要金黃酥脆", "hint": "兩面壓平，煎到金黃再起鍋"},
	"salmon": {"kind": "texture", "text": "魚皮要煎得酥脆", "hint": "魚皮朝下煎到酥脆再翻面"},
	"gyoza": {"kind": "texture", "text": "鍋貼底部要有金黃冰花", "hint": "粉水悶蒸後開蓋，收乾水分煎出冰花"},
	"teriyaki": {"kind": "doneness", "text": "雞腿排要熟透、照燒收汁", "hint": "雞皮煎脆後倒照燒醬收汁"},
	"steak": {"kind": "doneness", "text": "牛排要五分熟", "hint": "大火封邊，中心約 57～62 度起鍋"},
	"chicken": {"kind": "texture", "text": "炸雞腿要金黃酥脆", "hint": "油溫夠熱再下鍋，炸到金黃酥脆"},
	"ribs": {"kind": "doneness", "text": "排骨要酸甜入味、收汁剛好", "hint": "煎上色後倒糖醋醬，收汁就起鍋"},
	"sanbei": {"kind": "doneness", "text": "三杯雞要收汁入味", "hint": "醬汁收乾、九層塔最後下"},
	"brulee": {"kind": "texture", "text": "烤布蕾要有喀滋焦糖脆殼", "hint": "冷藏定型後撒糖，炙燒出焦糖脆殼"},
	"pork_belly": {"kind": "texture", "text": "豬五花要脆皮", "hint": "肉皮朝下慢慢逼油，煎到酥脆"},
}
const TIME_ORDER := {"kind": "time", "text": "客人趕時間，請在 %d 秒內上菜", "hint": "動作俐落，火候到位就起鍋"}
const TIME_LIMIT := {"egg": 75, "greens": 60, "scramble": 60, "tofu": 90, "shrimp": 80, "scallion": 100, "salmon": 80,
	"gyoza": 110, "teriyaki": 100, "steak": 80, "chicken": 110, "ribs": 120, "sanbei": 120, "brulee": 150, "pork_belly": 110}
const TIP := 50

static func load_textures(m) -> void:
	for k in TEX.keys():
		var p: String = m.IMG + k + "." + TEX[k]
		m.tex[k] = m._lt(p)

static func init(m) -> void:
	m.v24 = {
		"react": "", "react_t": 0.0, "react_log": [], "prev_flip": 0.0, "prev_land": 0.0,
		"burn_seen": false, "miss_seen": false, "flip_checked": 0,
		"order": {}, "order_met": false, "tip": 0,
		"inc_state": "none", "inc_kind": "", "inc_t": 0.0, "inc_count": 0, "inc_failed": 0, "inc_handled": 0,
		"inc_hot": 0.0, "lid_t": 0.0, "lid_used": false,
		"share_state": "", "share_count": 0, "share_bytes": 0, "share_force_fallback": false,
		"plate_t": 0.0,
	}

static func _v(m) -> Dictionary:
	return m.v24

# ------------------------------------------------------------------ 開始一局
static func start(m) -> void:
	var v := _v(m)
	v.react = ""; v.react_t = 0.0; v.react_log = []
	v.prev_flip = 0.0; v.prev_land = 0.0
	v.burn_seen = false; v.miss_seen = false; v.flip_checked = 0
	v.order_met = false; v.tip = 0
	v.inc_state = "none"; v.inc_kind = ""; v.inc_t = 0.0; v.inc_count = 0; v.inc_failed = 0; v.inc_handled = 0
	v.inc_hot = 0.0; v.lid_t = 0.0; v.lid_used = false
	v.share_state = ""; v.plate_t = 0.0
	var d: String = m.S.dish
	v.order = {}
	if m.mode == "battle" and ORDERS.has(d):
		var o: Dictionary = (ORDERS[d] as Dictionary).duplicate()
		# 第 2 章以後，部分客人改成要求時間（同一道菜每次相同，方便玩家練習）
		var idx: int = Progress.MAIN.find(d)
		if idx >= 8 or d == "pork_belly":
			if idx % 2 == 1 or d == "pork_belly":
				o = TIME_ORDER.duplicate()
				o["limit"] = int(TIME_LIMIT.get(d, 100))
		o["dish"] = d
		o["customer"] = CUSTOMERS[maxi(idx, 0) % CUSTOMERS.size()] if d != "pork_belly" else CUSTOMERS[1]
		v.order = o

static func incidents_allowed(m) -> bool:
	if m.mode == "tutorial" or m.S.is_empty():
		return false
	return str(m.S.dish) in LATE

# ------------------------------------------------------------------ 每幀更新
static func update(m, dt: float) -> void:
	var v := _v(m)
	# 橫幅在最上層子節點；離開烹飪畫面（結算、返回標題、公告欄）時要收起，否則會蓋住結算與公告
	if m.screen != "play":
		_hide_banner_layer(m)
	if v.react_t > 0.0:
		v.react_t = maxf(0.0, float(v.react_t) - dt)
		if v.react_t <= 0.0:
			v.react = ""
	if m.screen == "result":
		v.plate_t = float(v.plate_t) + dt
		return
	if m.screen != "play" or m.S.is_empty() or m.paused:
		return
	_watch_reactions(m)
	_update_incident(m, dt)
	if float(v.lid_t) > 0.0:
		v.lid_t = maxf(0.0, float(v.lid_t) - dt)

static func _react(m, kind: String, why: String, dur := 2.4) -> void:
	var v := _v(m)
	v.react = kind
	v.react_t = dur
	var log: Array = v.react_log
	log.append(kind + ":" + why)
	if log.size() > 20:
		log.pop_front()
	m.chef_mood = kind
	if kind == "clap":
		m.play_sfx("applause", 1.0, -8.0)

static func _watch_reactions(m) -> void:
	var v := _v(m)
	var S: Dictionary = m.S
	# 翻面：翻面動畫結束落地時判斷好壞
	var fl: float = float(m.anim.get("flip", 0.0))
	if float(v.prev_flip) <= 0.0 and fl > 0.0:
		v.flip_pending = true
	if v.get("flip_pending", false) and fl <= 0.0:
		v.flip_pending = false
		v.flip_checked = int(v.flip_checked) + 1
		if _flip_good(S):
			_react(m, "clap", "good_flip", 2.0)
		else:
			_react(m, "shake", "bad_flip", 2.2)
	v.prev_flip = fl
	# 燒焦／危險：皺眉
	var lv: Array = V23.levels(S)
	var burn: float = float(lv[2]) if lv.size() > 2 else 0.0
	if burn > 0.55 and not v.burn_seen:
		v.burn_seen = true
		_react(m, "frown", "burning", 3.0)
	elif burn < 0.3:
		v.burn_seen = false
	# 漏做步驟：皺眉或搖頭
	var miss := _missed_step(S)
	if miss and not v.miss_seen:
		v.miss_seen = true
		_react(m, "shake", "missed_step", 2.4)
	elif not miss:
		v.miss_seen = false

static func _flip_good(S: Dictionary) -> bool:
	var d: String = S.dish
	match d:
		"steak":
			return float(S.get("side_a", 0.0)) >= 0.45 and float(S.get("side_a", 0.0)) <= 1.0
		"salmon":
			return float(S.get("skin", 0.0)) >= 0.55 and float(S.get("skin", 0.0)) <= 1.12
		"tofu":
			return float(S.get("bottom", S.get("side_a", 0.6))) >= 0.4
	return true

static func _missed_step(S: Dictionary) -> bool:
	var d: String = S.dish
	if bool(S.get("stuck", false)):
		return true
	match d:
		"scramble":
			return bool(S.food) and float(S.since_stir) > 6.5
		"greens":
			return bool(S.greens) and float(S.since_stir) > 6.0
		"gyoza":
			return bool(S.food) and not bool(S.watered) and float(S.bottom) > 0.6
		"chicken":
			return bool(S.food) and float(S.since_turn) > 13.0
		"steak":
			return int(S.flips) == 0 and float(S.side_a) > 1.0
		"salmon":
			return int(S.get("face", 0)) == 0 and float(S.get("skin", 0.0)) > 1.0
	return false

# ------------------------------------------------------------------ 突發狀況
static func _update_incident(m, dt: float) -> void:
	var v := _v(m)
	if not incidents_allowed(m):
		return
	var S: Dictionary = m.S
	var st: String = v.inc_state
	if st == "active":
		v.inc_t = float(v.inc_t) + dt
		if int(S.heat) == 0:
			_resolve(m, "heat_off")
		elif float(v.inc_t) >= INCIDENT_LIMIT:
			v.inc_state = "failed"
			v.inc_failed = int(v.inc_failed) + 1
			_react(m, "frown", "incident_ignored", 3.0)
		return
	if st == "failed" or int(v.inc_count) >= 2:
		# 一次處理完後，若再次長時間大火，可能再發生一次（最多兩次）
		if st == "failed":
			return
	if st == "handled":
		# 處理後需降溫一段時間才可能再次發生
		if int(S.heat) >= 4:
			v.inc_hot = float(v.inc_hot) + dt
		else:
			v.inc_hot = 0.0
		if float(v.inc_hot) > 9.0 and int(v.inc_count) < 2:
			_begin(m)
		return
	# none
	var food_in: bool = bool(S.get("food", false)) or S.dish == "steak"
	if food_in and int(S.heat) >= 4 and float(S.get("pan", 0.0)) >= 185.0:
		v.inc_hot = float(v.inc_hot) + dt
	else:
		v.inc_hot = maxf(0.0, float(v.inc_hot) - dt * 0.5)
	if float(v.inc_hot) >= 5.0:
		_begin(m)

static func _begin(m) -> void:
	var v := _v(m)
	v.inc_state = "active"
	v.inc_t = 0.0
	v.inc_hot = 0.0
	v.inc_count = int(v.inc_count) + 1
	v.inc_kind = INCIDENT_KIND.get(str(m.S.dish), "flare")
	_react(m, "frown", "incident", 2.0)
	V23.vibrate(m, [60, 40, 60], "incident")

static func _resolve(m, how: String) -> void:
	var v := _v(m)
	if v.inc_state != "active":
		return
	v.inc_state = "handled"
	v.inc_handled = int(v.inc_handled) + 1
	v.inc_hot = 0.0
	v.inc_last_how = how
	if how == "lid":
		v.lid_t = LID_TIME
		v.lid_used = true
		m.play_sfx("lid_close", 1.0, -2.0)
	_react(m, "clap", "incident_handled", 2.0)

static func use_lid(m) -> void:
	var v := _v(m)
	if m.screen != "play" or v.inc_state != "active":
		return
	_resolve(m, "lid")

## 往下滑：蓋鍋蓋（只在突發狀況時有效）
static func check_swipe_down(m) -> void:
	var v := _v(m)
	if v.inc_state != "active":
		return
	var pts: Array = m.v23.get("gest_pts", [])
	if pts.size() < 2:
		return
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[-1]
	var stage: Rect2 = m.ui.get("stage", Rect2())
	var unit: float = maxf(minf(stage.size.x, stage.size.y), 100.0)
	var d := b - a
	if d.y > unit * 0.16 and absf(d.y) > absf(d.x) * 1.3:
		use_lid(m)

# ------------------------------------------------------------------ 結算
static func before_grade(m, reasons: Array) -> Dictionary:
	var v := _v(m)
	var pen := 0.0
	if incidents_allowed(m):
		var failed: int = int(v.inc_failed)
		if v.inc_state == "active":
			# 還在處理時間內就起鍋，不算放任；超過時間會先變成 failed
			v.inc_state = "handled"
		if failed > 0:
			pen = 16.0 * failed
			reasons.append("油爆或起火沒有處理，成品被波及扣分！")
	return {"penalty": pen}

static func on_result(m) -> void:
	var v := _v(m)
	var res: Dictionary = m.result
	v.plate_t = 0.0
	# 客人點單
	var o: Dictionary = v.order
	if m.mode == "battle" and not o.is_empty():
		var met := _order_met(m, o)
		v.order_met = met
		var tip := TIP if met else 0
		v.tip = tip
		res["order"] = {"kind": o.kind, "met": met, "tip": tip, "text": _order_text(o), "customer": o.customer}
		if met:
			m.save["tips"] = int(m.save.get("tips", 0)) + tip
			var by: Dictionary = m.save.get("tips_by_dish", {})
			by[str(res.dish)] = int(by.get(str(res.dish), 0)) + tip
			m.save["tips_by_dish"] = by
			m.save["orders_met"] = int(m.save.get("orders_met", 0)) + 1
	res["tips_total"] = int(m.save.get("tips", 0))
	res["incident_failed"] = int(v.inc_failed)
	res["incident_handled"] = int(v.inc_handled)
	# 大廚結果反應
	var g: String = res.grade
	if g == "S":
		_react(m, "clap", "grade_s", 999.0)
	elif g == "失敗":
		_react(m, "shake", "grade_fail", 999.0)
	elif int(v.inc_failed) > 0:
		_react(m, "frown", "incident_failed", 999.0)

static func _order_met(m, o: Dictionary) -> bool:
	var res: Dictionary = m.result
	var g: String = res.grade
	match str(o.kind):
		"time":
			return g != "失敗" and float(m.S.get("t", 0.0)) <= float(o.get("limit", 100))
		"texture":
			var lt: String = str(res.look_text)
			if g == "失敗" or res.visual == "burnt":
				return false
			return g in ["S", "A"]
		_:
			return g in ["S", "A"] and res.visual == "perfect"

static func _order_text(o: Dictionary) -> String:
	if str(o.kind) == "time":
		return str(o.text) % int(o.get("limit", 100))
	return str(o.text)

static func migrate(save: Dictionary) -> void:
	if not save.has("tips"):
		save["tips"] = 0
	if not save.has("tips_by_dish") or typeof(save["tips_by_dish"]) != TYPE_DICTIONARY:
		save["tips_by_dish"] = {}
	if not save.has("orders_met"):
		save["orders_met"] = 0
	save["v24"] = true

# ------------------------------------------------------------------ 畫面：大廚
static func chef_texture(m, mood: String) -> Texture2D:
	match mood:
		"frown": return m.tex.get("chef24_frown")
		"shake": return m.tex.get("chef24_shake")
		"clap": return m.tex.get("chef24_clap")
	return null

static func chef_rot(m) -> float:
	var v := _v(m)
	if v.react == "shake" and float(v.react_t) > 0.0:
		return sin(m.t_anim * 14.0) * 0.07
	if v.react == "clap" and float(v.react_t) > 0.0:
		return sin(m.t_anim * 10.0) * 0.02
	return 0.0

static func chef_bob(m) -> float:
	var v := _v(m)
	if v.react == "clap" and float(v.react_t) > 0.0:
		return -absf(sin(m.t_anim * 7.0)) * 8.0
	if v.react == "frown" and float(v.react_t) > 0.0:
		return 3.0
	return 0.0

# ------------------------------------------------------------------ 畫面：點單與突發狀況
static func draw_play(m) -> void:
	var v := _v(m)
	if m.screen != "play" or m.S.is_empty():
		_hide_banner_layer(m)
		return
	var stage: Rect2 = m.ui.get("stage", Rect2())
	if stage.size.x <= 0:
		_hide_banner_layer(m)
		return
	# 突發狀況：火焰／油爆疊在鍋上
	if v.inc_state == "active":
		var is_flare: bool = v.inc_kind == "flare"
		var t: Texture2D = m.tex.get("flare24" if is_flare else "splatter24")
		var sz: float = minf(stage.size.x, stage.size.y) * (0.62 if is_flare else 0.78)
		var c := stage.get_center() + Vector2(0, -stage.size.y * (0.08 if is_flare else 0.01))
		var flick := 0.9 + 0.1 * sin(m.t_anim * 18.0)
		if is_flare and t:
			m.draw_set_transform(c, 0.0, Vector2(flick, 1.0 / flick))
			m.draw_texture_rect(t, Rect2(Vector2(-sz, -sz * 1.05) * 0.5 - Vector2(0, sz * 0.2), Vector2(sz, sz)), false, Color(1, 1, 1, 0.92))
			m.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if float(v.lid_t) > 0.0:
		var lt: Texture2D = m.tex.get("lid24")
		var lw: float = minf(stage.size.x, stage.size.y) * 0.8
		var drop: float = clampf((LID_TIME - float(v.lid_t)) / 0.35, 0.0, 1.0)
		var lc := stage.get_center() + Vector2(0, -stage.size.y * 0.05 - (1.0 - drop) * 120.0)
		if lt:
			var lh := lw * lt.get_height() / lt.get_width()
			m.draw_texture_rect(lt, Rect2(lc - Vector2(lw, lh) * 0.5, Vector2(lw, lh)), false)
	var banners := []
	var o: Dictionary = v.order
	if m.mode == "battle" and not o.is_empty():
		banners.append("order")
	if v.inc_state == "active":
		banners.append("incident")
	if banners.is_empty():
		_hide_banner_layer(m)
		return
	var port: bool = m.layout_kind != "land"
	var bh := 64.0 if port else 58.0
	if port and m.VS.y < 700.0:
		bh = 58.0
	var y := stage.position.y + 2.0
	# 橫幅畫在最上層的子節點：v2.3 的上色／焦痕 Sprite 是子節點，會蓋住主畫布；
	# iPhone SE 這類較短的直式畫面鍋子會伸到橫幅位置，畫在主畫布會被鍋子蓋住。
	var banner_layer := _banner_layer(m)
	banner_layer.queue_redraw()
	for b in banners:
		var rw := stage.size.x - 8.0
		if m.layout_kind == "land" and m.ui.has("bubble"):
			# 橫式畫面：不要蓋到右上角的大廚對話框
			var bb: Rect2 = m.ui["bubble"]
			if bb.size.x > 0.0 and bb.position.x > stage.position.x + 200.0:
				rw = minf(rw, bb.position.x - stage.position.x - 12.0)
		var r := Rect2(stage.position.x + 4.0, y, rw, bh)
		var layer: Node2D = banner_layer
		if b == "order":
			_draw_order(m, r, o, layer)
		else:
			_draw_incident(m, r, layer)
		y += bh + 4.0

static func _draw_order(m, r: Rect2, o: Dictionary, ci: CanvasItem = null) -> void:
	_rr(m, ci, Rect2(r.position + Vector2(0, 3), r.size), Color(0, 0, 0, 0.35), 14)
	_rr(m, ci, r, Color(1.0, 0.97, 0.86, 0.95), 14, Color("c98a2b"), 3)
	var ct: Texture2D = m.tex.get(str(o.customer))
	var pw := r.size.y - 6.0
	if ct:
		_texfit(m, ci, ct, Rect2(r.position.x + 3, r.position.y + 3, pw, pw))
	var tx := r.position.x + pw + 8.0
	var tw := r.end.x - tx - 6.0
	var kind_name: String = {"doneness": "熟度", "texture": "口感", "time": "時間"}.get(str(o.kind), "熟度")
	var l1: String = m.tr_("客人點單") + "・" + m.tr_(kind_name) + "：" + m.tr_(_order_text(o))
	var l2: String = m.tr_("提示：") + m.tr_(str(o.hint))
	var f1: int = m._fit(l1, 24, tw, 15)
	var f2: int = m._fit(l2, 21, tw, 14)
	_txt(m, ci, l1, Vector2(tx, r.position.y + r.size.y * 0.46), f1, Color("5a1a08"))
	_txt(m, ci, l2, Vector2(tx, r.position.y + r.size.y * 0.90), f2, Color("1d4d7a"))
	m.ui["order_card"] = r

static func _draw_incident(m, r: Rect2, ci: CanvasItem = null) -> void:
	var v := _v(m)
	var pulse := 0.5 + 0.5 * sin(m.t_anim * 8.0)
	_rr(m, ci, r, Color(0.55, 0.05, 0.02, 0.94), 14, Color(1.0, 0.85, 0.3, 0.7 + 0.3 * pulse), 4)
	var left: float = maxf(INCIDENT_LIMIT - float(v.inc_t), 0.0)
	var title: String = "起火了！快蓋鍋蓋或關火" if v.inc_kind == "flare" else "油爆了！快蓋鍋蓋或關火"
	var bw := clampf(r.size.x * 0.26, 96.0, 170.0)
	var tw := r.size.x - bw - 24.0
	var s1: String = m.tr_(title)
	var s2: String = m.tr_("剩 %d 秒・下滑可蓋鍋蓋" % int(ceil(left)))
	var f1: int = m._fit(s1, 25, tw, 15)
	var f2: int = m._fit(s2, 20, tw, 13)
	_txt(m, ci, s1, Vector2(r.position.x + 10, r.position.y + r.size.y * 0.46), f1, Color("fff4c8"))
	_txt(m, ci, s2, Vector2(r.position.x + 10, r.position.y + r.size.y * 0.90), f2, Color.WHITE)
	var br := Rect2(r.end.x - bw - 6.0, r.position.y + 6.0, bw, r.size.y - 12.0)
	_lidbtn(m, ci, "lid24", br, "蓋鍋蓋", Color("2a7fe0"), 26, true, true)
	m.ui["incident_banner"] = r

# ------------------------------------------------------------------ 畫面：擺盤動畫與結果

# ------------------------------------------------------------------ 橫幅最上層
static func _banner_layer(m) -> Node2D:
	var n: Node2D = m.get_node_or_null("v24_banners")
	if n == null:
		n = Node2D.new()
		n.name = "v24_banners"
		n.z_index = 5
		m.add_child(n)
		n.draw.connect(func(): _draw_banner_layer(m, n))
	var v := _v(m)
	v["banner_cmds"] = []
	n.visible = m.screen == "play"
	n.position = V23.camera_offset(m) if m.screen == "play" else Vector2.ZERO
	return n

static func _hide_banner_layer(m) -> void:
	var n: Node2D = m.get_node_or_null("v24_banners")
	if n:
		n.visible = false

static func _cmds(m) -> Array:
	var v := _v(m)
	if not v.has("banner_cmds"):
		v["banner_cmds"] = []
	return v["banner_cmds"]

static func _rr(m, ci, rect: Rect2, col: Color, radius := 20.0, border := Color(0, 0, 0, 0), bw := 0.0) -> void:
	if ci == null:
		m.rr(rect, col, radius, border, bw)
	else:
		_cmds(m).append(["rr", rect, col, radius, border, bw])

static func _texfit(m, ci, t: Texture2D, rect: Rect2) -> void:
	if ci == null:
		m.draw_tex_fit(t, rect)
	else:
		_cmds(m).append(["tex", t, rect])

static func _txt(m, ci, s: String, pos: Vector2, size: int, col: Color) -> void:
	if ci == null:
		m.txt(s, pos, size, col)
	else:
		_cmds(m).append(["txt", s, pos, size, col])

static func _lidbtn(m, ci, id: String, rect: Rect2, label: String, col: Color, fs: int, enabled := true, lit := false) -> void:
	if ci == null:
		m._btn(id, rect, label, col, fs, enabled, lit)
		return
	# 只記錄按鈕，外觀畫在最上層
	m.buttons.append({"rect": rect, "id": id, "enabled": enabled})
	m.ui["btn_" + id] = rect
	_cmds(m).append(["btn", rect, label, col, fs])

static func _draw_splatter(m, n: Node2D) -> void:
	var stage: Rect2 = m.ui.get("stage", Rect2())
	if stage.size.x <= 0.0:
		return
	var top := stage.position.y
	if m.ui.has("incident_banner"):
		top = maxf(top, (m.ui["incident_banner"] as Rect2).end.y + 2.0)
	var area := Rect2(stage.position.x, top, stage.size.x, maxf(40.0, stage.end.y - top))
	var sz: float = minf(area.size.x * 0.90, area.size.y * 0.98)
	var c := area.get_center()
	if m.layout_kind == "land":
		c.x = stage.get_center().x
	var flick := 0.96 + 0.04 * sin(m.t_anim * 18.0)
	var t: Texture2D = m.tex.get("splatter24")
	var rect := Rect2(Vector2(-sz * 0.5, -sz * 0.5), Vector2(sz, sz))
	m.ui["splatter_fx"] = Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz))
	n.draw_set_transform(c, 0.0, Vector2(flick, 1.0 / flick))
	if t:
		var d := maxf(2.0, sz * 0.012)
		for off in [Vector2(-d, 0), Vector2(d, 0), Vector2(0, -d), Vector2(0, d)]:
			n.draw_texture_rect(t, Rect2(rect.position + off, rect.size), false, Color(0.25, 0.08, 0.0, 0.85))
		n.draw_texture_rect(t, rect, false, Color(1.6, 1.45, 1.05, 1.0))
		n.draw_texture_rect(t, rect, false, Color(1.5, 1.25, 0.75, 0.65))
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Burst rings and large droplets
	for k in range(2):
		var rp := fmod(m.t_anim * 1.6 + float(k) * 0.5, 1.0)
		var base := c + Vector2(0, sz * 0.28)
		n.draw_set_transform(base, 0.0, Vector2(1.0, 0.35))
		n.draw_arc(Vector2.ZERO, sz * (0.16 + 0.30 * rp), 0, TAU, 48, Color(1.0, 0.72, 0.08, (1.0 - rp) * 0.9), maxf(3.0, sz * 0.018), true)
		n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in range(24):
		var ph := fmod(m.t_anim * 1.8 + float(i) * 0.137, 1.0)
		var ang := float(i) * (TAU / 24.0) + sin(float(i) * 3.1) * 0.12
		var dir := Vector2(cos(ang), sin(ang) * 0.85)
		var rad := sz * (0.20 + 0.27 * ph)
		var p := c + dir * rad
		var dr := maxf(4.0, sz * (0.038 - 0.016 * ph))
		p.x = clampf(p.x, area.position.x + dr * 1.5, area.end.x - dr * 1.5)
		p.y = clampf(p.y, area.position.y + dr * 1.5, area.end.y - dr * 1.5)
		n.draw_line(p - dir * dr * 2.0, p, Color(0.36, 0.12, 0.0, 0.9), dr * 1.5, true)
		n.draw_line(p - dir * dr * 2.0, p, Color(1.0, 0.65, 0.0), dr * 0.9, true)
		n.draw_circle(p, dr * 1.3, Color(0.36, 0.12, 0.0, 0.95))
		n.draw_circle(p, dr, Color(1.0, 0.72, 0.02))
		n.draw_circle(p, dr * 0.65, Color(1.0, 0.94, 0.40))
		n.draw_circle(p - Vector2(dr * 0.25, dr * 0.25), dr * 0.28, Color(1, 1, 0.9))

static func _draw_banner_layer(m, n: Node2D) -> void:
	if m.screen != "play":
		return
	var vv := _v(m)
	if vv.inc_state == "active" and vv.inc_kind == "splatter":
		_draw_splatter(m, n)
	var font: Font = m.font
	for c in _cmds(m):
		match str(c[0]):
			"rr":
				var sb := StyleBoxFlat.new()
				sb.bg_color = c[2]
				sb.set_corner_radius_all(int(c[3]))
				sb.corner_detail = 10
				sb.anti_aliasing = true
				if float(c[5]) > 0.0:
					sb.border_color = c[4]
					sb.set_border_width_all(int(c[5]))
				n.draw_style_box(sb, c[1])
			"tex":
				var t: Texture2D = c[1]
				if t == null:
					continue
				var rect: Rect2 = c[2]
				var ts := t.get_size()
				var sc: float = minf(rect.size.x / ts.x, rect.size.y / ts.y)
				var sz := ts * sc
				n.draw_texture_rect(t, Rect2(rect.position + (rect.size - sz) * 0.5, sz), false)
			"txt":
				n.draw_string(font, c[2], m.tr_(str(c[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, int(c[3]), c[4])
			"btn":
				var rect: Rect2 = c[1]
				var depth := clampf(rect.size.y * 0.09, 5.0, 9.0)
				var sb2 := StyleBoxFlat.new()
				sb2.bg_color = Color(0, 0, 0, 0.45)
				sb2.set_corner_radius_all(int(rect.size.y * 0.3))
				n.draw_style_box(sb2, Rect2(rect.position + Vector2(0, depth), rect.size))
				var sb3 := StyleBoxFlat.new()
				sb3.bg_color = c[3]
				sb3.set_corner_radius_all(int(rect.size.y * 0.28))
				sb3.border_color = Color(1, 1, 1, 0.55)
				sb3.set_border_width_all(2)
				n.draw_style_box(sb3, Rect2(rect.position + Vector2(0, -depth * 0.4), rect.size))
				var label: String = m.tr_(str(c[2]))
				var fs: int = int(c[4])
				var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				while w > rect.size.x - 10.0 and fs > 14:
					fs -= 1
					w = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var asc := font.get_ascent(fs)
				var desc := font.get_descent(fs)
				var by := rect.position.y - depth * 0.4 + (rect.size.y + asc - desc) * 0.5
				n.draw_string_outline(font, Vector2(rect.get_center().x - w * 0.5, by), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.8))
				n.draw_string(font, Vector2(rect.get_center().x - w * 0.5, by), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

# Port and square: reserve space below dish photo for order banner
static func photo_rect(m, img_r: Rect2) -> Rect2:
	var out := img_r
	if m.layout_kind in ["port", "square"]:
		var reserve := 0.0
		if m.result.has("order"):
			reserve += 50.0
		if m.result.has("ta_score"):
			reserve += 50.0
		if reserve > 0.0:
			out.size.y = maxf(60.0, img_r.size.y - reserve)
	return out

static func draw_plate_back(m, img_r: Rect2, shown: Rect2 = Rect2()) -> void:
	var v := _v(m)
	var pt: Texture2D = m.tex.get("plate24")
	m.ui.erase("plate_rect")
	if pt == null:
		return
	var t: float = clampf(float(v.plate_t) / 0.45, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - t, 3.0)
	# 擺盤完成後底盤淡出，只留下成品照本身的盤子
	e *= 1.0 - clampf((float(v.plate_t) - 1.3) / 0.6, 0.0, 1.0)
	if e <= 0.0:
		return
	var bounds := shown if shown.size.x > 1.0 and shown.size.y > 1.0 else img_r
	# Keep white plate strictly inside dish photo bounds
	var pw := bounds.size.x * 0.94
	var ph := pw * pt.get_height() / pt.get_width()
	if ph > bounds.size.y * 0.94:
		ph = bounds.size.y * 0.94
		pw = ph * pt.get_width() / pt.get_height()
	var slide: float = 1.0 - pow(1.0 - t, 3.0)
	var max_shift := maxf(0.0, (bounds.size.x - pw) * 0.5)
	var cx := bounds.get_center().x - (1.0 - slide) * max_shift
	var cy := bounds.get_center().y
	var pr := Rect2(cx - pw * 0.5, cy - ph * 0.5, pw, ph)
	m.ui["plate_rect"] = pr
	m.draw_texture_rect(pt, pr, false, Color(1, 1, 1, e))

static func plate_transform(m, img_r: Rect2, it: Texture2D, rsc: float) -> Transform2D:
	var v := _v(m)
	var ts := it.get_size() if it != null else img_r.size
	var base_sz := ts * minf(img_r.size.x / maxf(ts.x, 1.0), img_r.size.y / maxf(ts.y, 1.0))
	var t: float = clampf((float(v.plate_t) - 0.15) / 0.85, 0.0, 1.0)
	var sc := rsc
	var off := Vector2.ZERO
	if t < 1.0:
		var e: float = t * t * (3.0 - 2.0 * t)
		sc = minf(rsc, lerpf(0.76, 1.0, e))
	sc = minf(sc, minf(img_r.size.x / maxf(base_sz.x, 1.0), img_r.size.y / maxf(base_sz.y, 1.0)))
	if t < 1.0:
		var e2: float = t * t * (3.0 - 2.0 * t)
		off.y = -minf(maxf((img_r.size.y - base_sz.y * sc) * 0.35, 0.0), 18.0) * (1.0 - e2)
	return Transform2D(Vector2(sc, 0), Vector2(0, sc), img_r.get_center() + off)

static func draw_result(m) -> void:
	var v := _v(m)
	if m.screen != "result" or m.result.is_empty():
		return
	var img_r: Rect2 = m.ui.get("result_img", Rect2())
	var card: Rect2 = m.ui.get("result_card", Rect2())
	# 點單結果與小費：畫在成品圖下方
	if m.result.has("order"):
		var od: Dictionary = m.result.order
		var met: bool = od.met
		var s: String
		if met:
			s = m.tr_("點單達成！小費 +%d・累計 %d" % [int(od.tip), int(m.result.get("tips_total", 0))])
		else:
			s = m.tr_("點單未達成・沒有小費・累計 %d" % int(m.result.get("tips_total", 0)))
		var h := 40.0
		var r := Rect2(img_r.position.x + 6, img_r.end.y - h - 4, img_r.size.x - 12, h)
		if m.result.has("ta_score"):
			r.position.y -= 50
		m.rr(r, Color(0.08, 0.32, 0.12, 0.92) if met else Color(0.25, 0.22, 0.2, 0.9), 12, Color("ffd23a") if met else Color("bbbbbb"), 2)
		var ct: Texture2D = m.tex.get(str(od.customer))
		if ct:
			m.draw_tex_fit(ct, Rect2(r.position.x + 2, r.position.y + 2, h - 4, h - 4))
		var f: int = m._fit(s, 24, r.size.x - h - 12, 14)
		m.txt_center(s, Rect2(r.position.x + h, r.position.y, r.size.x - h - 4, h), f, Color.WHITE, 4)
		m.ui["order_result"] = r
	# 分享按鈕：成品圖右上角
	var bw := clampf(img_r.size.x * 0.26, 118.0, 154.0) if m.layout_kind == "port" else clampf(img_r.size.x * 0.34, 110.0, 170.0)
	var sr := Rect2(img_r.end.x - bw - 4, img_r.position.y + 4, bw, 50.0)
	if m.layout_kind == "land":
		sr = Rect2(8, m.VS.y - 92.0 - 12.0 + 16.0, clampf(m.VS.x * 0.5 - bw - 24.0, 120.0, 170.0), 60.0)
	m._btn("share24", sr, "分享成果", Color("8a3fb5"), 26)
	var st: String = v.share_state
	m.ui.erase("share_toast")
	if st != "":
		var msg: String = {"shared": "已分享！", "downloaded": "已下載分享圖", "cancelled": "已取消分享", "failed": "無法分享，請直接截圖保存", "working": "正在製作分享圖…"}.get(st, "")
		if msg != "":
			var mr := Rect2(sr.position.x, sr.end.y + 4, maxf(bw, 220.0), 44.0)
			mr.size.x = minf(mr.size.x, img_r.end.x - mr.position.x - 4)
			var max_fs := 24
			if m.layout_kind == "port":
				# Port share toast: top bar right of Back button, large and clear
				var top_h := 54.0 if m.VS.y < 1260.0 else 60.0
				mr = Rect2(102.0, 8.0, m.VS.x - 110.0, top_h)
				max_fs = 28
			elif m.layout_kind == "land":
				# 橫式分享按鈕在畫面底部，提示改放上方返回鍵右側
				var top_h := clampf(minf(m.VS.x, m.VS.y) * 0.085, 54.0, 68.0)
				var left := 8.0 + top_h * 1.5 + 16.0
				var right := float(m.ui.get("top_controls_left", m.VS.x * 0.65)) - 12.0
				var text_w: float = m.font.get_string_size(m.tr_(msg), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 32.0
				mr = Rect2(left, 8.0 + (top_h - 44.0) * 0.5, maxf(80.0, minf(maxf(text_w, 200.0), right - left)), 44.0)
			m.rr(mr, Color(0.08, 0.08, 0.10, 0.88), 12, Color("ffd23a"), 2)
			var f2: int = m._fit(m.tr_(msg), max_fs, mr.size.x - 16, 15)
			m.txt_center(msg, mr, f2, Color.WHITE, 3)
			m.ui["share_toast"] = mr

# ------------------------------------------------------------------ 分享圖
class CardPainter extends Node2D:
	var host
	var dish_tex: Texture2D
	var card_tex: Texture2D
	var lines: Array = []
	var stars := 0
	var grade := ""
	func _draw() -> void:
		if card_tex:
			draw_texture_rect(card_tex, Rect2(0, 0, 720, 960), false)
		var f: Font = host.font
		var y := 196.0
		for i in range(lines.size()):
			var ln: Dictionary = lines[i]
			var fs: int = ln.fs
			var s: String = ln.text
			while fs > 18 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 540:
				fs -= 1
			draw_string_outline(f, Vector2(80, y), s, HORIZONTAL_ALIGNMENT_CENTER, 560, fs, 8, Color(1, 1, 1, 0.9))
			draw_string(f, Vector2(80, y), s, HORIZONTAL_ALIGNMENT_CENTER, 560, fs, ln.col)
			y += fs * 1.25
		if dish_tex:
			var box := Rect2(120, 285, 480, 390)
			var ts := dish_tex.get_size()
			var sc: float = minf(box.size.x / ts.x, box.size.y / ts.y)
			var sz := ts * sc
			draw_texture_rect(dish_tex, Rect2(box.get_center() - sz * 0.5, sz), false)
		# 評級徽章
		var bc := Vector2(560, 335)
		draw_circle(bc, 62, Color("6b4a12"))
		draw_circle(bc, 54, Color("f2b81a") if grade == "S" else (Color("d8d8e0") if grade == "A" else (Color("c98a4b") if grade == "B" else Color("8a8a8a"))))
		var gfs := 72 if grade != "失敗" else 36
		var gs := "F" if grade == "失敗" and host.lang == "en" else grade
		draw_string(f, Vector2(bc.x - 60, bc.y + gfs * 0.36), gs, HORIZONTAL_ALIGNMENT_CENTER, 120, gfs, Color("4a2c00") if grade != "失敗" else Color.WHITE)
		for k in range(3):
			var c := Vector2(360 + (k - 1) * 90, 716)
			_star(c, 32, Color("f2b81a") if k < stars else Color(0.4, 0.3, 0.2, 0.35))
		var foot := "Master of Heat" if host.lang == "en" else "火候大師"
		draw_string(f, Vector2(80, 786), foot, HORIZONTAL_ALIGNMENT_CENTER, 560, 32, Color("7a3b10"))
	func _star(c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(10):
			var a := -PI / 2 + i * PI / 5
			var rr := r if i % 2 == 0 else r * 0.45
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_colored_polygon(pts, col)

static func share(m) -> void:
	var v := _v(m)
	if m.screen != "result" or m.result.is_empty():
		return
	v.share_state = "working"
	v.share_count = int(v.share_count) + 1
	var vp := SubViewport.new()
	vp.size = Vector2i(720, 960)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var p := CardPainter.new()
	p.host = m
	p.card_tex = m.tex.get("sharecard24")
	p.dish_tex = m._result_image()
	var res: Dictionary = m.result
	p.grade = str(res.grade)
	p.stars = Progress.grade_stars(p.grade)
	var dish_name: String = ""
	for dd in m.DISHES:
		if dd.id == res.dish:
			dish_name = m.tr_(str(dd.name))
	var title := "My Dish" if m.lang == "en" else "我的作品"
	p.lines = [{"text": title, "fs": 40, "col": Color("8a3b10")}, {"text": dish_name, "fs": 58, "col": Color("5a1a08")}]
	vp.add_child(p)
	m.add_child(vp)
	await m.get_tree().process_frame
	await RenderingServer.frame_post_draw
	await m.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	vp.queue_free()
	if img == null:
		v.share_state = "failed"
		return
	var png := img.save_png_to_buffer()
	v.share_bytes = png.size()
	var fname := "chefs-heat-%s.png" % str(res.dish)
	if not OS.has_feature("web"):
		var path := "user://" + fname
		var fo := FileAccess.open(path, FileAccess.WRITE)
		if fo:
			fo.store_buffer(png)
			fo.close()
			v.share_state = "downloaded"
		else:
			v.share_state = "failed"
		return
	var b64 := Marshalls.raw_to_base64(png)
	var force: bool = v.share_force_fallback
	var js := """(function(){
	  try {
	    var b64='%s'; var bin=atob(b64); var arr=new Uint8Array(bin.length);
	    for (var i=0;i<bin.length;i++) arr[i]=bin.charCodeAt(i);
	    var blob=new Blob([arr],{type:'image/png'}); var name='%s';
	    var force=%s;
	    window.__chShareResult='working';
	    var download=function(){ try { var url=URL.createObjectURL(blob); var a=document.createElement('a'); a.href=url; a.download=name; document.body.appendChild(a); a.click(); setTimeout(function(){URL.revokeObjectURL(url); a.remove();}, 1500); window.__chShareResult='downloaded'; } catch(e) { window.__chShareResult='failed'; } };
	    try {
	      var file=new File([blob], name, {type:'image/png'});
	      if (!force && navigator.share && navigator.canShare && navigator.canShare({files:[file]})) {
	        navigator.share({files:[file], title:name}).then(function(){window.__chShareResult='shared';}).catch(function(e){ if (e && e.name==='AbortError') { window.__chShareResult='cancelled'; } else { download(); } });
	        return 'pending';
	      }
	    } catch(e) {}
	    download();
	    return window.__chShareResult;
	  } catch(e) { window.__chShareResult='failed'; return 'failed'; }
	})()""" % [b64, fname, "true" if force else "false"]
	var r = JavaScriptBridge.eval(js, true)
	v.share_state = str(r) if r != null else "failed"
	if v.share_state == "pending":
		v.share_state = "working"
		_poll_share(m)

static func _poll_share(m) -> void:
	var v := _v(m)
	for i in range(600):
		await m.get_tree().create_timer(0.25).timeout
		var s := str(JavaScriptBridge.eval("window.__chShareResult||''", true))
		if s != "" and s != "working":
			v.share_state = s
			return
	v.share_state = "downloaded"

static func poll_share_state(m) -> void:
	var v := _v(m)
	if v.share_state == "working" and OS.has_feature("web"):
		var s := str(JavaScriptBridge.eval("window.__chShareResult||''", true))
		if s != "" and s != "working" and s != "pending":
			v.share_state = s

static func state(m) -> Dictionary:
	var v := _v(m)
	var o: Dictionary = v.order
	return {
		"react": v.react, "react_log": v.react_log, "chef_mood": m.chef_mood,
		"order": o, "order_met": v.order_met, "tip": v.tip, "tips_total": int(m.save.get("tips", 0)),
		"tips_by_dish": m.save.get("tips_by_dish", {}), "orders_met": int(m.save.get("orders_met", 0)),
		"incident_allowed": incidents_allowed(m) if not m.S.is_empty() else false,
		 "splatter_visible": bool(m.ui.has("splatter_fx")), "incident": v.inc_state, "incident_kind": v.inc_kind, "incident_t": v.inc_t,
		"incident_count": v.inc_count, "incident_failed": v.inc_failed, "incident_handled": v.inc_handled,
		"lid_t": v.lid_t, "share_state": v.share_state, "share_count": v.share_count, "share_bytes": v.share_bytes,
		"banner_visible": bool(m.get_node_or_null("v24_banners") and m.get_node("v24_banners").visible), "plate_t": v.plate_t, "save_v24": bool(m.save.get("v24", false)),
	}
