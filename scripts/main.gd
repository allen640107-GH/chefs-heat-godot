extends Node2D
## 《火候大師：廚房實戰》主程式
## 畫面（標題／選關、料理、結算）、料理物理模擬、碎念大廚、音效與配音、存檔。

const Lines = preload("res://scripts/lines.gd")
const Progress = preload("res://scripts/progress.gd")
const DishesNew = preload("res://scripts/dishes_new.gd")
const DishesPlus = preload("res://scripts/dishes_plus.gd")
const Menu = preload("res://scripts/menu.gd")
const Finale = preload("res://scripts/finale.gd")
const I18n = preload("res://scripts/i18n.gd")
const Notice = preload("res://scripts/notice.gd")
const V23 = preload("res://scripts/v23.gd")
const V24 = preload("res://scripts/v24.gd")
var v23 := {}
var v24 := {}      # v2.4 狀態
const TA_LIMIT := {"egg": 55, "scramble": 50, "greens": 55, "steak": 85, "salmon": 90, "gyoza": 95, "shrimp": 70, "chicken": 110, "teriyaki": 95, "sanbei": 100, "pork_belly": 115, "tofu": 70, "scallion": 85, "ribs": 100, "brulee": 110}
const SETUP_ACTS := ["oil", "egg_in", "scramble_in", "chicken_in", "salmon_in", "gyoza_in"]
const FONT_PATH := "res://assets/fonts/NotoSansTC-Bold.otf"
const IMG := "res://assets/img/"
const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
const AMBIENT := 25.0
const HEAT_COLORS := [Color("6b6b6b"), Color("4aa3ff"), Color("3ecf6a"), Color("ffb02e"), Color("ff4b2b")]

# 火力：0 關火、1 小火、2 中小火、3 中火、4 大火
const HEAT_NAMES := ["關火", "小火", "中小火", "中火", "大火"]
const HEAT_TARGET := [25.0, 118.0, 155.0, 186.0, 232.0]

const DISHES := [
	{"id": "egg", "name": "完美荷包蛋", "stars": 1, "desc": "控油溫・中小火慢煎
不黏鍋・不破黃", "img": "egg_2"},
	{"id": "greens", "name": "蒜香炒青菜", "stars": 1, "desc": "倒油爆香・大火快炒
收汁剛好就起鍋", "img": "greens_1"},
	{"id": "scramble", "name": "滑嫩炒蛋", "stars": 2, "desc": "火候與翻炒節奏
不炒老・不焦底", "img": "scramble_2"},
	{"id": "tofu", "name": "金黃香煎豆腐", "stars": 2, "desc": "擦乾水分・中火慢煎
結皮再翻・只翻一次", "img": "tf_2"},
	{"id": "shrimp", "name": "蒜蓉奶油大蝦", "stars": 2, "desc": "爆香蒜末・煎蝦上色
奶油翻炒不過老", "img": "sh_2"},
	{"id": "scallion", "name": "台式酥脆蔥油餅", "stars": 2, "desc": "兩面壓平出層次
煎到金黃酥脆", "img": "cb_2"},
	{"id": "salmon", "name": "香煎脆皮鮭魚排", "stars": 3, "desc": "中小火逼油煎脆
翻面淋奶油香草", "img": "salmon_2"},
	{"id": "gyoza", "name": "黃金冰花鍋貼", "stars": 3, "desc": "煎底・粉水悶蒸
開蓋收出冰花", "img": "gyoza_2"},
	{"id": "teriyaki", "name": "照燒雞腿排", "stars": 3, "desc": "雞皮煎脆・照燒收汁
火大秒焦", "img": "tk_sauce"},
	{"id": "steak", "name": "香煎厚切牛排", "stars": 3, "desc": "大火封邊・翻面時機
奶油蒜頭・五分熟", "img": "steak_2"},
	{"id": "chicken", "name": "香脆炸雞腿", "stars": 3, "desc": "中小火炸熟內部
最後高溫搶酥逼油", "img": "chicken_2"},
	{"id": "ribs", "name": "台式糖醋排骨", "stars": 3, "desc": "油煎上色・糖醋收汁
翻炒裹醬不燒焦", "img": "rb_2"},
	{"id": "sanbei", "name": "台式三杯雞", "stars": 3, "desc": "麻油爆薑・三杯收汁
九層塔嗆香", "img": "sb_basil"},
	{"id": "brulee", "name": "法式焦糖烤布蕾", "stars": 3, "desc": "隔水烘烤・冷藏定型
撒糖炙燒焦糖脆殼", "img": "bl_3"},
	{"id": "pork_belly", "name": "主廚秘製脆皮豬五花", "stars": 3, "desc": "逼油脆皮・鎖住肉汁
蒜香大火爆脆", "img": "pb_herb"},
]
const PERSONAS := ["toxic", "gentle", "mute"]
const PERSONA_NAMES := {"toxic": "毒舌大廚", "gentle": "溫柔師父", "mute": "靜音"}

var font: Font
var tex := {}
var bg_layer: Node2D
var glow_layer: Node2D
var flame_p := {}

# ---------- 存檔 ----------
var save := {"version": SAVE_VERSION, "persona": "toxic", "volume": 0.8, "muted": false, "mode": "tutorial", "best": {}}

# ---------- 畫面 ----------
var screen := "title"   # title / play / result
var dish_idx := 0
var mode := "tutorial"
var t_anim := 0.0
var buttons := []       # 可點擊區塊 [{rect, id, enabled}]
var ui := {}            # 主要區塊，供測試檢查是否重疊／出界
var layout_kind := "land"
var VS := Vector2(1280, 720)

# ---------- 模擬 ----------
var S := {}
var particles := []
var chef_mood := "normal"
var bubble_text := ""
var bubble_t := 0.0
var last_say := {}
var last_variant := {}
const KEY_MOOD := {
	"cold_pan": "disgust", "no_oil_new": "disgust", "step_early": "disgust", "step_late": "shocked", "step_burn": "shocked", "sauce_burn": "shocked", "golden_now": "impatient", "time_up": "facepalm",
	"waiting": "impatient", "need_flip": "impatient", "stir_need": "impatient", "chicken_turn": "impatient", "crisp_time": "impatient",
	"burn_warn": "shocked", "garlic_burn": "shocked", "oil_hot": "shocked",
	"heat_high": "disgust", "heat_low": "disgust", "no_oil": "disgust", "no_oil_greens": "disgust", "oil_cold": "disgust", "watery": "disgust",
	"oil_too_hot": "shocked", "oil_too_low": "disgust", "butter_early": "disgust", "overstir": "disgust", "raw_warn": "worried",
	"salmon_low": "disgust", "salmon_hot": "shocked", "skin_burn": "shocked", "fish_flip": "impatient", "baste_early": "disgust", "fish_oil_cold": "disgust", "no_oil_fish": "disgust",
	"no_water": "impatient", "lid_wait": "impatient", "uncover_early": "disgust", "uncover_now": "impatient", "crust_burn": "shocked", "water_early": "disgust", "no_oil_gyoza": "disgust",
	"skin_ok": "amazed", "baste_ok": "thumbsup", "water_in": "thumbsup", "crust_ok": "amazed",
	"good": "amazed", "stir_good": "thumbsup", "flipped": "thumbsup", "butter_ok": "amazed", "reduce_ok": "amazed", "crisp_ok": "amazed",
}
var idle_t := 0.0
var anim := {"pour": 0.0, "flip": 0.0, "shake": 0.0, "stir": 0.0, "drop": 0.0, "oil": 0.0, "lid": 0.0, "lidoff": 0.0}
var simmer: AudioStreamPlayer
var burnp: AudioStreamPlayer   # v2.3 快燒焦警示聲
# 60 FPS 平滑動畫狀態（全部以 delta 連續插值）
var fx := {
	"flame": 0.0,          # 目前顯示的火焰強度（切換火力時平滑過渡）
	"knob": 0.0,           # 瓦斯旋鈕角度（以火力為單位，平滑旋轉）
	"oil": 0.0,            # 倒油後油亮光澤漸進浮現 0→1
	"chef_prev": "",       # 上一個表情（交叉淡出）
	"chef_cur": "normal",
	"chef_mix": 1.0,       # 表情切換進度
	"speak": 0.0,          # 說話彈跳強度
	"bubble_in": 1.0,      # 氣泡彈出進度
	"bubble_key": "",
	"press_id": "",
	"press_t": 0.0,
	"result_t": 0.0,
	"land": 0.0,           # 翻面落地回彈
}
var result := {}
var hint_text := ""
var golden_id := ""
# v2：章節、鍋具、語言、限時、通關過場
var chapter := 0
var tab_t := 0.0
var pan_panel := false
var notice_open := false
var notice_auto := false
var notice_tab := "update"
var notice_page := 0
var notice_qa := {}
var notice_t := 0.0
var notice_data: Dictionary = {}
var qa_notice_version := ""
var qa_now_date := ""
var paused := false
var confirm_quit := false
var save_panel := false
var save_msg := ""
var import_pending: Dictionary = {}
var _import_cb = null
var extra_loaded := false
var extra_tries := 0
var extra_state := "idle"
var extra_wait := {}
var extra_retry_t := 0.0
var panel_t := 0.0
var lang := "zh"
var finale_t := 0.0
var ta_left := 0.0
var combo := 0
var best_combo := 0
var img_sig := ""
var img_prev: Array = []
var img_last: Array = []
var img_fade := 1.0
var screen_t := 0.0
var last_screen := ""

# ---------- 街機 UI ----------
var sel := 1            # 主選單游標所在料理
var hover_id := ""
var held_id := ""       # 按住中的按鈕（按鈕帽下沉）
var can_hover := false
var wipe_t := 9.0       # 「開火！」轉場
var sbx := {}           # 九宮格貼圖樣式

# ---------- 音訊 ----------
var sfx := {}
var sizzle: AudioStreamPlayer
var fryp: AudioStreamPlayer
var ambient: AudioStreamPlayer
var voice: AudioStreamPlayer
var audio_unlocked := false
# 配樂
var bgm: Array = []            # 兩個播放器交叉淡入淡出
var bgm_gain: Array = [0.0, 0.0]
var bgm_active := 0
var bgm_track := ""
var bgm_danger: AudioStreamPlayer
var danger_gain := 0.0
var bgm_duck_db := 0.0
var jingle: AudioStreamPlayer
const BGM_DB := -13.0

# ---------- JS 測試介面 ----------
var _js_cb = null
var console_msgs := []

var _ready_textures_only := false

func _ready() -> void:
	if _ready_textures_only:
		_load_textures()
		return
	_load_textures()
	_ready_rest()

func _load_textures() -> void:
	if OS.has_feature("web") and not extra_loaded:
		_deferred = true
	font = load(FONT_PATH)
	for n in ["bg_kitchen_stove", "bg_serving_table", "bg_menu"]:
		tex[n] = _lt(IMG + n + ".webp")
	for n in ["pan_skillet", "pot_deep", "chef_normal", "chef_worried", "chef_thumbsup", "chef_laugh", "chef_fail", "chef_shocked", "chef_impatient", "chef_disgust", "chef_amazed", "chef_eating", "chef_facepalm"]:
		tex[n] = _lt(IMG + n + ".png")
	for d in ["egg", "steak", "scramble", "greens", "chicken"]:
		for k in range(4):
			tex["%s_%d" % [d, k]] = _lt(IMG + "%s_%d.png" % [d, k])
		tex["plated_" + d] = _lt(IMG + "plated_%s.webp" % d)
	for n in ["egg_light", "scramble_light", "greens_light", "chicken_light", "steak_light", "steak_butter", "steak_light_butter", "fx_flame", "fx_flame_core", "fx_glow", "fx_smoke"]:
		tex[n] = _lt(IMG + n + ".png")
	for n in ["icon_oil", "icon_egg", "icon_spatula", "icon_butter", "icon_garlic", "icon_greens", "icon_chicken", "icon_plate", "icon_flame", "icon_hat"]:
		tex[n] = _lt(IMG + n + ".png")
	for d in ["egg", "steak", "scramble", "greens", "chicken"]:
		tex["hero_" + d] = _lt(IMG + "hero_%s.webp" % d)
	# 第 6、7 道：鮭魚排與冰花鍋貼
	for n in ["salmon_0", "salmon_1", "salmon_2", "salmon_butter", "salmon_soft", "salmon_light", "salmon_3",
			"gyoza_0", "gyoza_1", "gyoza_water", "gyoza_lid", "gyoza_lid_top", "gyoza_2", "gyoza_wet", "gyoza_light", "gyoza_3",
			"ic_salmon_in", "ic_salmon_flip", "ic_baste", "ic_gyoza_in", "ic_water_lid", "ic_uncover"]:
		tex[n] = _lt(IMG + n + ".png")
	for n in ["hero_salmon", "hero_gyoza", "plated_salmon", "plated_salmon_dry", "plated_salmon_soggy", "plated_salmon_raw", "plated_salmon_burnt", "plated_salmon_outraw",
			"plated_gyoza", "plated_gyoza_soft", "plated_gyoza_soggy", "plated_gyoza_raw", "plated_gyoza_dark", "plated_gyoza_burnt"]:
		tex[n] = _lt(IMG + n + ".webp")
	for n in ["chef_hero", "ic_flip", "ic_stir", "ic_serve", "ic_fryer", "logo_h", "logo_v", "panel_steel9", "flame_ico",
			"btn_round_bezel", "btn_round_cap", "btn_round_gloss", "btn_rect_bezel", "btn_rect_cap", "btn_rect_gloss"]:
		tex[n] = _lt(IMG + n + ".png")
	tex["menu_bg"] = _lt(IMG + "menu_bg.webp")
	for n in ["notice_board_tall", "notice_board_wide"]:
		tex[n] = _lt(IMG + n + ".png")
	var nf := FileAccess.open("res://assets/notices.json", FileAccess.READ)
	if nf:
		var nd = JSON.parse_string(nf.get_as_text())
		if typeof(nd) == TYPE_DICTIONARY:
			notice_data = nd
	_setup_skins()
	for d2 in ["shrimp", "teriyaki", "sanbei", "pork_belly"]:
		tex["hero_" + d2] = _lt(IMG + "hero_%s.webp" % ("pork" if d2 == "pork_belly" else d2))
	for n in ["sh_0", "sh_1", "sh_2", "sh_over", "sh_3", "tk_0", "tk_meat", "tk_2", "tk_sauce", "tk_3", "sb_ginger", "sb_0", "sb_1", "sb_sauce", "sb_2", "sb_basil", "sb_3", "pb_0", "pb_1", "pb_2", "pb_herb", "pb_3"]:
		tex[n] = _lt(IMG + n + ".png")
	for n in ["shrimp", "shrimp_over", "shrimp_raw", "shrimp_burnt", "teriyaki", "teriyaki_burnt", "teriyaki_raw", "sanbei", "sanbei_burnt", "pork", "pork_burnt", "pork_soft"]:
		tex["plated_" + n] = _lt(IMG + "plated_%s.webp" % n)
	for n in ["finale_1a", "finale_1b", "finale_1c", "finale_medal"]:
		tex[n] = _lt(IMG + n + ".webp")
	for n in ["ic_shrimp_in", "ic_garlic", "ic_butter_toss", "ic_thigh_in", "ic_teriyaki", "ic_ginger_sesame", "ic_chicken_pieces", "ic_three_cup", "ic_basil", "ic_pork_in", "ic_herbs", "ic_pans",
			"pan_stainless", "pan_copper", "pan_gold", "pan_iron1", "pan_iron2", "pan_iron3", "th_cast", "th_stainless", "th_copper", "th_gold", "th_iron1", "th_iron2", "th_iron3"]:
		if ResourceLoader.exists(IMG + n + ".png") or _deferred:
			tex[n] = _lt(IMG + n + ".png")
	for d3 in ["tofu", "scallion", "ribs", "brulee"]:
		tex["hero_" + d3] = _lt(IMG + "hero_%s.webp" % d3)
		for v3 in ["", "_burnt", "_raw"]:
			tex["plated_" + d3 + v3] = _lt(IMG + "plated_%s%s.webp" % [d3, v3])
	for n in ["tf_0", "tf_1", "tf_2", "tf_3", "cb_0", "cb_1", "cb_2", "cb_3", "rb_0", "rb_1", "rb_2", "rb_3", "bl_0", "bl_1", "bl_2", "bl_3", "bl_4"]:
		tex[n] = _lt(IMG + n + ".png")
	for k in tex.keys():
		if ResourceLoader.exists(IMG + str(k) + "_f.png") or _deferred:
			tex[str(k) + "_f"] = _lt(IMG + str(k) + "_f.png")
	for n in ["plated_chicken_burnt", "plated_chicken_raw", "plated_chicken_soggy", "plated_chicken_pale", "plated_chicken_outraw", "plated_chicken_soggyraw", "plated_egg_burnt", "plated_egg_raw", "plated_greens_burnt", "plated_greens_raw", "plated_scramble_burnt", "plated_scramble_raw", "plated_steak_burnt", "plated_steak_outraw", "plated_steak_rare"]:
		tex[n] = _lt(IMG + n + ".webp")
	V23.load_textures(self)
	V24.load_textures(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _ready_rest() -> void:
	_load_save()   # 先讀存檔，音訊初始化時才能套用上次的音樂／音效開關
	V23.init(self)
	V24.init(self)
	sel = 0
	for i in range(DISHES.size()):
		if DISHES[i].id == str(save.get("last_dish_id", "")):
			sel = i
	for c in range(Progress.CHAPTERS.size()):
		if DISHES[sel].id in Progress.CHAPTERS[c].dishes:
			chapter = c
	lang = "en" if str(save.get("lang", "zh")) == "en" else "zh"
	I18n.lang = lang
	_setup_audio()
	mode = save.get("mode", "tutorial")
	# 背景與爐火放在本節點後方的兩個圖層（火焰外光用加色混合）
	bg_layer = Node2D.new()
	bg_layer.show_behind_parent = true
	bg_layer.draw.connect(_draw_bg_layer)
	add_child(bg_layer)
	glow_layer = Node2D.new()
	glow_layer.show_behind_parent = true
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_layer.material = add_mat
	glow_layer.draw.connect(_draw_glow_layer)
	add_child(glow_layer)
	get_viewport().size_changed.connect(_on_resize)
	if OS.has_feature("web"):
		can_hover = bool(JavaScriptBridge.eval("window.matchMedia('(hover: hover) and (pointer: fine)').matches", true))
	else:
		can_hover = not DisplayServer.is_touchscreen_available()
	_setup_js()
	_on_resize()

func _css_size() -> Vector2:
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("window.innerWidth+','+window.innerHeight", true)
		if typeof(v) == TYPE_STRING and "," in v:
			var p: PackedStringArray = v.split(",")
			return Vector2(float(p[0]), float(p[1]))
	return Vector2(DisplayServer.window_get_size())

func _on_resize() -> void:
	# 依實際視窗長寬比換基準解析度，讓手機上的字不會被縮得太小
	var css := _css_size()
	var a := css.x / maxf(css.y, 1.0)
	var base := Vector2i(1280, 720)
	if a < 0.8:
		layout_kind = "port"
		base = Vector2i(520, 520)
	elif a < 1.3:
		layout_kind = "square"
		base = Vector2i(960, 720)
	else:
		layout_kind = "land"
		if css.y < 560.0:
			base = Vector2i(960, 540)
	var win := get_window()
	if win.content_scale_size != base:
		win.content_scale_size = base
	VS = get_viewport_rect().size
	queue_redraw()

# =====================================================================
# 存檔（版本化，永不刪除舊存檔；新版格式只做補欄位）
# =====================================================================
func _load_save() -> void:
	var txt := ""
	if FileAccess.file_exists(SAVE_PATH):
		txt = FileAccess.get_file_as_string(SAVE_PATH)
	var d = JSON.parse_string(txt) if txt != "" else null
	if OS.has_feature("web"):
		# localStorage 鏡像：若比 IndexedDB 的存檔新（例如上次同步還沒完成就重新整理），以鏡像為準
		var ls := str(JavaScriptBridge.eval("try{localStorage.getItem('chefs_heat_save')||''}catch(e){''}", true))
		if ls != "":
			var dl = JSON.parse_string(ls)
			if typeof(dl) == TYPE_DICTIONARY:
				var rev_f := int(d.get("save_rev", 0)) if typeof(d) == TYPE_DICTIONARY else -1
				if int(dl.get("save_rev", 0)) >= rev_f:
					d = dl
	if typeof(d) != TYPE_DICTIONARY:
		if txt == "":
			save["audio_pref_v2"] = true   # 新玩家直接用預設：音樂開、音效開、音量大
			save["order_v22"] = true
			save["v23"] = true
		V24.migrate(save)
		return
	for k in d.keys():
		save[k] = d[k]
	if not save.has("best") or typeof(save["best"]) != TYPE_DICTIONARY:
		save["best"] = {}
	save["version"] = max(int(save.get("version", 1)), SAVE_VERSION)
	_migrate_audio_pref(d)
	Progress.migrate_v22(save)
	V24.migrate(save)
	if not bool(save.get("v23", false)):
		save["v23"] = true
	if not save.has("last_dish_id") and d.has("last_dish"):
		var old := ["egg", "steak", "scramble", "greens", "chicken", "salmon", "gyoza"]
		save["last_dish_id"] = old[clampi(int(d["last_dish"]), 0, old.size() - 1)]

# 一次性遷移：舊版音訊 bug 期間，玩家常把音樂／音效按成關閉並存進存檔。
# 只重設三個音訊偏好，通關成績、獎章、教學紀錄等其他欄位原封不動。
func _migrate_audio_pref(loaded: Dictionary) -> void:
	if loaded.get("audio_pref_v2", false) == true:
		return
	save["music_off"] = false
	save["muted"] = false
	save["volume"] = 0.8          # 介面顯示「音量：大」
	save["audio_pref_v2"] = true
	_write_save()

func _write_save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		save["save_rev"] = int(save.get("save_rev", 0)) + 1
		f.store_string(JSON.stringify(save, "\t"))
		f.close()
	if OS.has_feature("web"):
		# localStorage 同步寫入：切換語言後立刻重新整理也不會遺失；IndexedDB 仍照常同步
		JavaScriptBridge.eval("try{localStorage.setItem('chefs_heat_save', %s)}catch(e){}" % JSON.stringify(JSON.stringify(save, "\t")), true)
		JavaScriptBridge.eval("try{FS.syncfs(false,function(){})}catch(e){}", true)

# =====================================================================
# 音訊
# =====================================================================
func _setup_audio() -> void:
	for n in ["ignite", "click", "oil", "crack", "flip", "butter", "stir", "plate", "drop", "grade_s", "grade_a", "grade_b", "grade_fail", "tap", "arcade", "coin_start", "salmon_sear", "baste", "water_hiss", "lid_close", "lid_open", "sauce_boil", "basil_sizzle", "whoosh", "applause", "fanfare", "firework", "drumroll", "unlock", "pat_dry", "press_dough", "custard_pour", "sugar_sprinkle", "torch"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/audio/%s.ogg" % n)
		add_child(p)
		sfx[n] = p
	sizzle = _loop_player("sizzle")
	fryp = _loop_player("fry")
	ambient = _loop_player("ambient")
	simmer = _loop_player("steam")
	burnp = _loop_player("burn_warn")
	voice = AudioStreamPlayer.new()
	add_child(voice)
	for i in range(2):
		var bp := AudioStreamPlayer.new()
		add_child(bp)
		bgm.append(bp)
		_music_players.append(bp)
		_set_db(bp, -60.0)
	bgm_danger = AudioStreamPlayer.new()
	var dl: AudioStreamOggVorbis = load("res://assets/audio/bgm_danger_layer.ogg")
	dl.loop = true
	bgm_danger.stream = dl
	_music_players.append(bgm_danger)
	_set_db(bgm_danger, -60.0)
	add_child(bgm_danger)
	jingle = AudioStreamPlayer.new()
	_music_players.append(jingle)
	_set_db(jingle, -9.0)
	add_child(jingle)
	_apply_volume()

func _loop_player(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var st: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n)
	st.loop = true
	p.stream = st
	_set_db(p, -60.0)
	add_child(p)
	return p

# 音效／配樂分組一律用各播放器的音量控制，不可使用額外的 AudioServer 音軌：
# Godot 4.3 網頁版 Sample 播放在建立 Master 以外的音軌時，會把音軌順序排錯、
# send 形成迴圈，Web Audio 整個靜音（手機、電腦都沒聲音）。
const SILENT_DB := -80.0
const HEADROOM_DB := -2.0       # 總輸出預留空間，避免多個聲音疊加時破音
var _music_players: Array = []
var _base_db := {}            # 每個播放器「未靜音時」應有的音量

func _group_muted(p: AudioStreamPlayer) -> bool:
	if float(save.get("volume", 0.8)) <= 0.0:
		return true
	return bool(save.get("music_off", false)) if (p in _music_players or p == ambient) else bool(save.get("muted", false))

func _set_db(p: AudioStreamPlayer, db: float) -> void:
	_base_db[p] = db
	p.volume_db = SILENT_DB if _group_muted(p) else db

func _db(p: AudioStreamPlayer) -> float:
	return _base_db.get(p, p.volume_db)

func _apply_volume() -> void:
	var v := float(save.get("volume", 0.8))
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(v, 0.0001, 1.0)) + HEADROOM_DB)
	# 「音效」開關只控制音效／配音；環境音與配樂由「音樂」開關獨立控制（v2.3：關音效不會讓背景環境音靜音）
	for p in _base_db.keys():
		_set_db(p, _base_db[p])

func unlock_audio() -> void:
	if audio_unlocked:
		return
	audio_unlocked = true
	if not ambient.playing:
		ambient.play()
	if not sizzle.playing:
		sizzle.play()
	if not fryp.playing:
		fryp.play()
	if not simmer.playing:
		simmer.play()
	if burnp and not burnp.playing:
		burnp.play()
	_set_db(ambient, -16.0)
	_update_bgm(0.0)

func play_sfx(n: String, pitch := 1.0, vol_db := 0.0) -> void:
	if not sfx.has(n):
		return
	var p: AudioStreamPlayer = sfx[n]
	p.pitch_scale = pitch
	_set_db(p, vol_db)
	p.play()

# 音訊資源只載入一次並保留參照，避免重複讀取
var _streams := {}
func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path)
	return _streams[path]

func play_voice(key: String) -> void:
	var persona: String = save.get("persona", "toxic")
	if persona == "mute":
		voice.stop()
		return
	var pre := ("en_" if lang == "en" else "") + persona
	var path := "res://assets/voice/%s_%s.ogg" % [pre, key]
	if not ResourceLoader.exists(path):
		path = "res://assets/voice/%s_%s.ogg" % [pre, key.split("_2")[0] if key.ends_with("_2") else (key.substr(0, key.length() - 2) if (key.ends_with("_3")) else key)]
	if not ResourceLoader.exists(path):
		path = "res://assets/voice/%s_%s.ogg" % [persona, key]
	if not ResourceLoader.exists(path):
		return
	voice.stop()   # 新台詞打斷前一句，避免疊音
	voice.stream = _stream(path)
	_set_db(voice, 1.5)
	voice.play()

func _bgm_stream(track: String) -> AudioStreamOggVorbis:
	var st: AudioStreamOggVorbis = _stream("res://assets/audio/%s.ogg" % track)
	st.loop = true
	return st

func _update_bgm(dt: float) -> void:
	if bgm.is_empty():
		return
	# 情境選曲：主選單／教學＝輕鬆波薩諾瓦；實戰＝輕快烹飪爵士；結算＝短曲
	var want := ""
	if screen == "finale":
		want = "bgm_bistro_chill"
	elif screen == "play":
		want = "bgm_cooking_upbeat" if mode != "tutorial" else "bgm_bistro_chill"
	elif screen == "title":
		want = "bgm_bistro_chill"
	if audio_unlocked and want != "" and want != bgm_track:
		var nxt := 1 - bgm_active
		var np_: AudioStreamPlayer = bgm[nxt]
		np_.stream = _bgm_stream(want)
		_set_db(np_, -60.0)
		np_.play()
		bgm_active = nxt
		bgm_track = want
	elif screen == "result" and bgm_track != "":
		bgm_track = ""   # 結算時背景配樂淡出，讓結算短曲突出
	# 張力層與實戰配樂同步：實戰配樂開始時一起從頭播
	if audio_unlocked and bgm_track == "bgm_cooking_upbeat" and not bgm_danger.playing:
		var ap: AudioStreamPlayer = bgm[bgm_active]
		bgm_danger.play(ap.get_playback_position())
	elif bgm_track != "bgm_cooking_upbeat" and bgm_danger.playing and danger_gain <= 0.001 and bgm_gain[bgm_active] <= 0.001:
		bgm_danger.stop()
	for i in range(2):
		var target := 1.0 if (i == bgm_active and bgm_track != "") else 0.0
		bgm_gain[i] = move_toward(bgm_gain[i], target, dt / 1.2)
	# 配音 ducking：配音播放時平滑壓低配樂約 7 dB
	var duck_target := -10.0 if voice.playing else (-3.0 if screen == "finale" else 0.0)
	bgm_duck_db = move_toward(bgm_duck_db, duck_target, dt * (18.0 if duck_target < bgm_duck_db else 7.0))
	for i in range(2):
		var bp: AudioStreamPlayer = bgm[i]
		var g: float = bgm_gain[i]
		_set_db(bp, BGM_DB + linear_to_db(maxf(g, 0.0005)) + bgm_duck_db)
		if g <= 0.001 and target_stopped(i):
			bp.stop()
	# 高溫危險張力層：進入危險區平滑淡入、解除平滑淡出；與實戰配樂同步起播
	var danger := false
	if screen == "play" and mode != "tutorial" and not S.is_empty() and not S.get("done", false):
		var d: String = S.dish
		match d:
			"egg":
				danger = S.food and (S.bottom > 0.55 or S.broken)
			"steak":
				danger = maxf(S.side_a, S.side_b) > 0.95
			"scramble":
				danger = S.food and (S.bottom > 0.4 or S.dry > 0.4)
			"greens":
				danger = S.burn > 0.35 or S.garlic_brown > 0.9
			"chicken":
				danger = S.food and S.surf > 0.95
			"salmon":
				danger = S.food and (S.skin > 1.08 or S.flesh > 0.9)
			"gyoza":
				danger = S.food and (S.crust > 1.15 or S.bottom > 1.35)
		if DishesNew.has(d):
			danger = DishesNew.danger(S)
		elif DishesPlus.has(d):
			danger = DishesPlus.danger(S)
		if not danger and S.pan > 215.0 and d != "chicken" and not DishesNew.has(d) and not DishesPlus.has(d):
			danger = true
		if not danger and d == "chicken" and S.food and S.pan > 205.0:
			danger = true
	danger_gain = move_toward(danger_gain, 1.0 if danger else 0.0, dt / (1.0 if danger else 1.8))
	var upbeat_on: float = bgm_gain[bgm_active] if bgm_track == "bgm_cooking_upbeat" else 0.0
	_set_db(bgm_danger, -17.0 + linear_to_db(maxf(danger_gain * upbeat_on, 0.0005)) + bgm_duck_db)

func target_stopped(i: int) -> bool:
	return not (i == bgm_active and bgm_track != "")

func play_jingle(success: bool) -> void:
	if jingle == null:
		return
	jingle.stream = _stream("res://assets/audio/%s.ogg" % ("bgm_result_success" if success else "bgm_result_fail"))
	jingle.play()

func _update_loops(dt: float) -> void:
	var cook_amt := 0.0
	var temp := AMBIENT
	var fry_mode := false
	if screen == "play" and not S.is_empty():
		temp = S.pan
		fry_mode = S.dish == "chicken"
		if S.food and S.pan > 95.0:
			cook_amt = clampf((S.pan - 95.0) / 110.0, 0.0, 1.0)
			if S.dish != "chicken" and S.dish != "steak" and not DishesNew.has(S.dish) and not DishesPlus.has(S.dish) and not S.oil:
				cook_amt *= 0.45
			if S.dish == "gyoza" and S.water > 0.03:
				cook_amt *= 0.35 if S.covered else 0.7
		elif S.dish == "chicken" and not S.food and S.pan > 120.0:
			cook_amt = 0.15
	var target_db := -60.0
	if cook_amt > 0.01:
		target_db = lerpf(-34.0, -2.0, pow(cook_amt, 0.8))   # v2.3：火越大，滋滋聲越響（範圍加大）
	# 快燒焦：滋滋聲淡出，換成明顯不同的低鳴劈啪警示聲
	var burn_amt := 0.0
	if screen == "play" and not S.is_empty() and not S.get("done", false):
		burn_amt = float(V23.levels(S)[2])
	v23["burn_mix"] = move_toward(float(v23.get("burn_mix", 0.0)), burn_amt, dt * 1.5)
	var bm: float = v23["burn_mix"]
	var p := fryp if fry_mode else sizzle
	var other := sizzle if fry_mode else fryp
	var sizzle_db := target_db
	if bm > 0.01 and target_db > -60.0:
		sizzle_db = target_db + linear_to_db(maxf(1.0 - bm * 0.85, 0.05))
	elif bm > 0.01:
		sizzle_db = -60.0
	_set_db(p, lerpf(_db(p), sizzle_db, clampf(dt * 4.0, 0, 1)))
	_set_db(other, lerpf(_db(other), -60.0, clampf(dt * 4.0, 0, 1)))
	var burn_db := -60.0
	if bm > 0.02 and screen == "play":
		burn_db = lerpf(-26.0, -4.0, bm)
	_set_db(burnp, lerpf(_db(burnp), burn_db, clampf(dt * 4.0, 0, 1)))
	# 鍋溫越高，滋滋聲頻率（音高）越高
	var pitch := clampf(0.78 + (temp - 90.0) / 200.0, 0.7, 1.45)
	p.pitch_scale = lerpf(p.pitch_scale, pitch, clampf(dt * 3.0, 0, 1))
	# 蓋鍋悶蒸／粉水滾沸迴圈
	var steam_db := -60.0
	if screen == "play" and not S.is_empty() and S.dish == "gyoza" and S.water > 0.03 and not S.done:
		var hf: float = float(S.heat) / 4.0
		steam_db = (-14.0 + 8.0 * hf) if S.heat > 0 else -24.0
		if not S.covered:
			steam_db -= 4.0
	_set_db(simmer, lerpf(_db(simmer), steam_db, clampf(dt * 5.0, 0, 1)))
	if screen != "play":
		_set_db(sizzle, lerpf(_db(sizzle), -60.0, dt * 4.0))
		_set_db(fryp, lerpf(_db(fryp), -60.0, dt * 4.0))

# =====================================================================
# 開始料理／重置
# =====================================================================
func _needs_extra(dish_id: String) -> bool:
	return OS.has_feature("web") and not extra_loaded and dish_id != "egg"

func start_dish(idx: int) -> void:
	if _needs_extra(DISHES[idx].id):
		extra_wait = {"kind": "dish", "idx": idx}
		if extra_state == "gaveup":
			pass
		elif extra_state != "loading":
			extra_tries = 0
			_load_extra()
		return
	extra_wait = {}
	paused = false
	confirm_quit = false
	dish_idx = idx
	var id: String = DISHES[idx].id
	S = {
		"dish": id, "heat": 0, "pan": AMBIENT, "oil": false, "food": false, "t": 0.0, "t_food": 0.0,
		"stuck": false, "cold_drop": false, "burn": 0.0, "done": false,
		"flags": {}, "said": {},
	}
	match id:
		"egg":
			S.oil = false
			S.white = 0.0; S.bottom = 0.0; S.broken = false; S.overheat = 0.0
		"steak":
			S.food = true   # 牛排一開始就放在冷鍋上，要先大火預熱
			S.side_a = 0.0; S.side_b = 0.0; S.core = AMBIENT; S.face = 0; S.flips = 0
			S.butter = false; S.butter_melt = 0.0; S.hot_time = 0.0; S.side_time = 0.0
		"scramble":
			S.set = 0.0; S.dry = 0.0; S.bottom = 0.0; S.since_stir = 0.0; S.stirs = 0; S.last_stir = -10.0
		"greens":
			S.garlic = false; S.greens = false; S.garlic_brown = 0.0; S.green = 0.0
			S.water = 0.0; S.reduce = 0.0; S.since_stir = 0.0; S.t_greens = 0.0
		"chicken":
			S.core = AMBIENT; S.surf = 0.0; S.absorb = 0.0; S.turns = 0; S.crisp = 0.0
			S.hot_time = 0.0; S.low_time = 0.0; S.since_turn = 0.0
		"salmon":
			S.skin = 0.0; S.flesh = 0.0; S.core = AMBIENT; S.face = 0; S.flips = 0
			S.butter = false; S.butter_melt = 0.0; S.aroma = 0.0; S.skin_time = 0.0
		"gyoza":
			S.bottom = 0.0; S.water = 0.0; S.watered = false; S.covered = false; S.filling = 0.0
			S.crust = 0.0; S.opened = false; S.steam_time = 0.0
		_:
			if DishesNew.has(id):
				DishesNew.start(S)
			elif DishesPlus.has(id):
				DishesPlus.start(S)
	anim.lid = 0.0; anim.lidoff = 0.0
	particles.clear()
	sel = idx
	result = {}
	chef_mood = "normal"
	bubble_text = ""
	bubble_t = 0.0
	idle_t = 0.0
	V24.start(self)
	last_say.clear()
	screen = "play"
	combo = 0; best_combo = 0; golden_id = ""
	ta_left = float(TA_LIMIT.get(id, 90))
	img_sig = ""; img_fade = 1.0; img_last = []
	for c in range(Progress.CHAPTERS.size()):
		if id in Progress.CHAPTERS[c].dishes:
			chapter = c
	say("start_" + id, "normal", 0.0)
	queue_redraw()

func dish_id() -> String:
	return DISHES[dish_idx].id

# =====================================================================
# 大廚
# =====================================================================
func say(key: String, mood := "normal", cooldown := 6.0, force := false) -> void:
	var persona: String = save.get("persona", "toxic")
	var L: Dictionary = Lines.LINES
	if not L.has(key):
		return
	var now: float = S.get("t", 0.0)
	if not force and last_say.has(key) and now - float(last_say[key]) < cooldown:
		return
	last_say[key] = now
	chef_mood = KEY_MOOD.get(key, mood)
	if persona == "mute":
		bubble_text = ""
		voice.stop()
		return
	# 多組不重複台詞：隨機挑一組，且不與上一次相同
	var variants := [str(L[key].get(persona, L[key]["toxic"]))]
	for i in range(2, 6):
		var ak := persona + "_alts"
		if L[key].has(ak) and i - 2 < L[key][ak].size():
			variants.append(str(L[key][ak][i - 2]))
	var pick := randi() % variants.size()
	if variants.size() > 1 and last_variant.get(key, -1) == pick:
		pick = (pick + 1) % variants.size()
	last_variant[key] = pick
	bubble_text = variants[pick]
	bubble_t = 4.2
	fx.bubble_in = 0.0
	fx.speak = 1.0
	play_voice(key if pick == 0 else "%s_%d" % [key, pick + 1])

func chef_texture_for(m: String) -> Texture2D:
	var t24: Texture2D = V24.chef_texture(self, m)
	if t24 != null:
		return t24
	match m:
		"eating": return tex.chef_eating
		"facepalm": return tex.chef_facepalm
		"worried": return tex.chef_worried
		"thumbsup": return tex.chef_thumbsup
		"laugh": return tex.chef_laugh
		"fail": return tex.chef_fail
		"shocked": return tex.chef_shocked
		"impatient": return tex.chef_impatient
		"disgust": return tex.chef_disgust
		"amazed": return tex.chef_amazed
	return tex.chef_normal

func chef_texture() -> Texture2D:
	return chef_texture_for(chef_mood)

# =====================================================================
# 操作
# =====================================================================
func set_heat(h: int) -> void:
	h = clampi(h, 0, 4)
	if h == S.heat:
		return
	var was: int = S.heat
	S.heat = h
	idle_t = 0.0
	if was == 0 and h > 0:
		play_sfx("ignite")
	else:
		play_sfx("click")

func act(id: String) -> void:
	if screen != "play" or S.is_empty() or S.done:
		return
	V23.on_action(self, id)
	idle_t = 0.0
	var d: String = S.dish
	if id.begins_with("heat"):
		set_heat(int(id.substr(4)))
		return
	if golden_id != "" and id == golden_id and id != "serve":
		combo += 1
		best_combo = maxi(best_combo, combo)
		play_sfx("unlock", 1.0 + minf(combo, 6) * 0.08, -12.0)
	elif id != "oil" and id != "stir" and id != "turn" and id != "serve":
		combo = 0
	if DishesNew.has(d) and id != "oil" and id != "serve":
		DishesNew.act(self, S, id)
		return
	if DishesPlus.has(d) and id != "oil" and id != "serve":
		DishesPlus.act(self, S, id)
		return
	match id:
		"oil":
			if S.oil:
				return
			S.oil = true
			anim.oil = 1.0
			play_sfx("oil")
			if S.food and d == "egg":
				pass
		"egg_in":
			if S.food:
				return
			S.food = true
			S.t_food = 0.0
			anim.drop = 1.0
			play_sfx("crack")
			play_sfx("drop", 1.0, -4.0)
			if not S.oil:
				S.stuck = true
				say("no_oil", "worried", 0.0, true)
			elif S.pan < 100.0:
				S.cold_drop = true
				S.stuck = S.pan < 80.0
				say("oil_cold", "worried", 0.0, true)
			elif S.pan > 205.0:
				say("oil_hot", "worried", 0.0, true)
		"scramble_in":
			if S.food:
				return
			S.food = true
			S.t_food = 0.0
			anim.drop = 1.0
			play_sfx("drop")
			if not S.oil:
				S.stuck = true
				say("no_oil", "worried", 0.0, true)
			elif S.pan < 95.0:
				S.cold_drop = true
				S.stuck = S.pan < 75.0
				say("oil_cold", "worried", 0.0, true)
		"flip":
			if not S.food:
				return
			S.face = 1 - int(S.face)
			S.flips += 1
			S.side_time = 0.0
			anim.flip = 1.0
			anim.shake = 1.0
			fx.land = 1.0
			play_sfx("flip")
			if d == "salmon":
				play_sfx("salmon_sear", 1.1, -8.0)
				if S.flips == 1 and S.skin >= 0.7 and S.skin <= 1.15:
					say("skin_ok", "thumbsup", 0.0, true)
				elif S.flips == 1 and S.skin < 0.7:
					say("salmon_low", "disgust", 0.0, true)
				else:
					say("flipped", "thumbsup", 8.0)
			else:
				say("flipped", "thumbsup", 8.0)
		"butter":
			if S.butter:
				return
			S.butter = true
			S.butter_melt = 0.0
			play_sfx("butter")
			var seared: bool = S.side_a > 0.35 and S.side_b > 0.35
			if seared:
				say("butter_ok", "thumbsup", 0.0, true)
			else:
				S.flags["butter_early"] = true
				say("butter_early", "worried", 0.0, true)
		"stir":
			if not S.food:
				return
			anim.stir = 1.0
			anim.shake = 0.6
			play_sfx("stir")
			if d == "scramble":
				var gap: float = S.since_stir
				S.since_stir = 0.0
				S.stirs += 1
				S.bottom *= 0.7
				if gap < 1.0 and S.stirs > 2:
					S.flags["overstir"] = true
				elif gap >= 1.5 and gap <= 5.0:
					say("stir_good", "thumbsup", 9.0)
			elif d == "greens":
				S.since_stir = 0.0
				S.water = maxf(0.0, S.water - 0.04)
		"garlic":
			if S.garlic:
				return
			S.garlic = true
			anim.drop = 1.0
			play_sfx("drop", 1.1, -3.0)
			if S.oil:
				say("garlic_in", "normal", 0.0, true)
			else:
				say("no_oil_greens", "worried", 0.0, true)
		"greens_in":
			if S.greens:
				return
			S.greens = true
			S.food = true
			S.t_greens = 0.0
			anim.drop = 1.0
			play_sfx("drop")
			say("greens_in", "normal", 0.0, true)
		"chicken_in":
			if S.food:
				return
			S.food = true
			S.t_food = 0.0
			anim.drop = 1.0
			play_sfx("drop", 0.85)
			if S.pan < 140.0:
				S.cold_drop = true
			say("chicken_in", "normal", 0.0, true)
		"salmon_in":
			if S.food:
				return
			S.food = true
			S.t_food = 0.0
			anim.drop = 1.0
			play_sfx("drop", 0.9, -2.0)
			play_sfx("salmon_sear", 1.0, -2.0 if S.pan >= 110.0 else -14.0)
			if not S.oil:
				S.stuck = true
				say("no_oil_fish", "worried", 0.0, true)
			elif S.pan < 115.0:
				S.cold_drop = true
				S.stuck = S.pan < 80.0
				say("fish_oil_cold", "worried", 0.0, true)
			elif S.pan > 205.0:
				say("salmon_hot", "worried", 0.0, true)
			else:
				say("salmon_in", "normal", 0.0, true)
		"baste":
			if not S.food or S.butter:
				return
			S.butter = true
			S.butter_melt = 0.0
			anim.stir = 1.0
			play_sfx("butter")
			play_sfx("baste", 1.0, -1.0)
			if int(S.face) == 0:
				S.flags["baste_early"] = true
				say("baste_early", "worried", 0.0, true)
			else:
				say("baste_ok", "thumbsup", 0.0, true)
		"gyoza_in":
			if S.food:
				return
			S.food = true
			S.t_food = 0.0
			anim.drop = 1.0
			play_sfx("drop", 1.05)
			play_sfx("salmon_sear", 1.15, -6.0 if S.pan >= 110.0 else -18.0)
			if not S.oil:
				S.stuck = true
				say("no_oil_gyoza", "worried", 0.0, true)
			elif S.pan < 80.0:
				S.cold_drop = true
				say("oil_cold", "worried", 0.0, true)
			else:
				say("gyoza_in", "normal", 0.0, true)
		"water":
			if not S.food or S.watered:
				return
			S.watered = true
			S.covered = true
			S.water = 1.0
			anim.lid = 1.0
			anim.shake = 0.5
			play_sfx("water_hiss", 1.0, -1.0 if S.pan >= 120.0 else -9.0)
			play_sfx("lid_close", 1.0, -3.0)
			S.pan = minf(S.pan, 118.0)
			for i in range(26):
				particles.append({"k": "steam", "x": randf_range(-0.42, 0.42), "y": randf_range(-0.12, 0.2), "vx": randf_range(-0.12, 0.12), "vy": -randf_range(0.3, 0.8), "life": 1.0, "s": randf_range(0.8, 1.5)})
			if S.bottom < 0.22:
				S.flags["water_early"] = true
				say("water_early", "worried", 0.0, true)
			else:
				say("water_in", "thumbsup", 0.0, true)
		"uncover":
			if not S.covered:
				return
			S.covered = false
			S.opened = true
			anim.lidoff = 1.0
			play_sfx("lid_open", 1.0, -1.0)
			for i in range(22):
				particles.append({"k": "steam", "x": randf_range(-0.35, 0.35), "y": randf_range(-0.1, 0.15), "vx": randf_range(-0.08, 0.08), "vy": -randf_range(0.35, 0.8), "life": 1.0, "s": randf_range(0.8, 1.4)})
			if S.filling < 0.85:
				S.flags["uncover_early"] = true
				say("uncover_early", "worried", 0.0, true)
			else:
				say("uncover_ok", "thumbsup", 0.0, true)
		"turn":
			if not S.food:
				return
			S.turns += 1
			S.since_turn = 0.0
			anim.flip = 1.0
			anim.stir = 1.0
			play_sfx("stir", 0.9)
		"serve":
			finish()

# =====================================================================
# 物理模擬
# =====================================================================
func _physics(dt: float) -> void:
	if S.is_empty() or S.done:
		return
	S.t += dt
	var heat: int = S.heat
	var target: float = HEAT_TARGET[heat]
	var deep: bool = S.dish == "chicken"
	if deep and heat == 2:
		target = 167.0   # 深油鍋中小火穩在 160–170°C，與教學一致
	if heat == 0:
		# 關火：自然降回室溫（深油鍋降溫較慢）
		S.pan += (AMBIENT - S.pan) * (1.0 - exp(-dt * (0.035 if deep else 0.06)))
	else:
		var k := 0.16 if deep else 0.30
		if target < S.pan:
			k *= 0.7
		S.pan += (target - S.pan) * (1.0 - exp(-dt * k))
	if S.dish == "gyoza" and S.water > 0.03:
		# 鍋裡有粉水：蒸發吸熱，鍋溫維持在沸點附近
		var boil := minf(target, 112.0) if heat > 0 else AMBIENT
		if S.pan > boil:
			S.pan += (boil - S.pan) * (1.0 - exp(-dt * 0.9))
	var pan: float = S.pan
	if mode == "timeattack":
		ta_left -= dt
		if ta_left <= 0.0:
			ta_left = 0.0
			finish()
			return
	if S.dish in ["egg", "scramble", "greens"]:
		dt *= 0.85   # 第 1 章熱身：熟化／焦化都稍慢，容錯較大
	if DishesNew.has(S.dish):
		DishesNew.sim(self, S, dt, pan)
	elif DishesPlus.has(S.dish):
		DishesPlus.sim(self, S, dt, pan)
	match S.dish:
		"salmon": _sim_salmon(dt, pan)
		"gyoza": _sim_gyoza(dt, pan)
		"egg": _sim_egg(dt, pan)
		"steak": _sim_steak(dt, pan)
		"scramble": _sim_scramble(dt, pan)
		"greens": _sim_greens(dt, pan)
		"chicken": _sim_chicken(dt, pan)
	if not DishesNew.has(S.dish) and not DishesPlus.has(S.dish):
		_chef_watch(dt)
	_spawn_particles(dt)

func _sim_egg(dt: float, pan: float) -> void:
	if not S.food:
		return
	S.t_food += dt
	# 蛋白凝固：鍋溫越高越快
	var rate := clampf((pan - 70.0) / 90.0, 0.0, 2.2) * 0.075
	S.white += rate * dt
	# 底部焦化：高溫快速上升（表層）
	if pan > 165.0:
		S.bottom += pow((pan - 165.0) / 50.0, 1.6) * 0.075 * dt
	# 大火讓蛋黃油泡破裂
	if pan > 200.0:
		S.overheat += dt
		if S.overheat > 2.2:
			S.broken = true
	else:
		S.overheat = maxf(0.0, S.overheat - dt * 0.5)
	if S.stuck and pan > 110.0:
		S.bottom += 0.01 * dt

func _sim_steak(dt: float, pan: float) -> void:
	var contact := pan
	if not S.oil:
		contact = pan  # 牛排本身有油花
	# 中心溫度：厚切牛排熱傳導慢；下奶油後淋油會加快傳熱
	var k_core := 0.008 * (2.6 if S.butter else 1.0)
	S.core += (contact - S.core) * (1.0 - exp(-dt * k_core))
	# 表層梅納反應：只發生在接觸鍋面的那一面，高溫上升極快
	var sear := 0.0
	if pan > 140.0:
		sear = pow((pan - 140.0) / 70.0, 2.4) * 0.075  # 鍋越燙，表面焦化越暴衝
	if int(S.face) == 0:
		S.side_a += sear * dt
	else:
		S.side_b += sear * dt
	# 朝上的一面也會緩慢受熱
	var up := sear * 0.12 * dt
	if int(S.face) == 0:
		S.side_b += up
	else:
		S.side_a += up
	S.side_time += dt
	if pan > 150.0:
		S.hot_time += dt
	if S.butter:
		S.butter_melt = clampf(S.butter_melt + dt * clampf((pan - 60.0) / 120.0, 0.05, 1.0) * 0.35, 0.0, 1.0)

func _sim_scramble(dt: float, pan: float) -> void:
	if not S.food:
		return
	S.t_food += dt
	S.since_stir += dt
	var rate := clampf((pan - 65.0) / 90.0, 0.0, 2.2) * 0.080
	S.set += rate * dt
	# 凝固後繼續加熱會變乾老
	if S.set > 1.0:
		S.dry += (S.set - 1.0) * 0.10 * dt + maxf(0.0, pan - 170.0) / 100.0 * 0.05 * dt
	# 停手太久 → 焦底
	if S.since_stir > 4.0 and pan > 120.0:
		S.bottom += (S.since_stir - 4.0) * 0.012 * dt * clampf((pan - 100.0) / 80.0, 0.2, 2.0)
	if pan > 195.0:
		S.bottom += 0.03 * dt
	if S.stuck and pan > 110.0:
		S.bottom += 0.025 * dt

func _sim_greens(dt: float, pan: float) -> void:
	if S.garlic and not S.greens:
		if pan > 120.0:
			S.garlic_brown += pow((pan - 120.0) / 80.0, 1.5) * 0.055 * dt * (1.0 if S.oil else 1.8)
	if not S.greens:
		return
	S.t_greens += dt
	S.since_stir += dt
	if pan > 90.0:
		S.green += clampf((pan - 90.0) / 100.0, 0.0, 2.0) * 0.100 * dt
	# 出水：鍋溫不夠高、或太久沒翻炒
	if pan < 150.0 and pan > 60.0:
		S.water += (150.0 - pan) / 100.0 * 0.055 * dt
	if S.since_stir > 5.0:
		S.water += 0.02 * dt
	# 收汁：高溫把水分蒸發
	if pan > 160.0:
		S.reduce += (pan - 160.0) / 60.0 * 0.05 * dt
		S.water = maxf(0.0, S.water - (pan - 160.0) / 60.0 * 0.03 * dt)
	# 收汁後繼續加熱 → 焦
	if S.green > 1.0:
		S.burn += (S.green - 1.0) * 0.12 * dt
	if pan > 205.0:
		S.burn += 0.03 * dt
	if S.garlic_brown > 1.0:
		S.burn += 0.02 * dt
	if not S.oil and pan > 160.0:
		S.burn += 0.012 * dt

func _sim_chicken(dt: float, pan: float) -> void:
	if not S.food:
		return
	S.t_food += dt
	S.since_turn += dt
	# 中心熟度：熱傳導慢
	S.core += (pan - S.core) * (1.0 - exp(-dt * 0.022))
	# 外皮上色：油溫高時非常快
	if pan > 130.0:
		S.surf += pow((pan - 130.0) / 60.0, 2.6) * 0.092 * dt
	# 吸油：油溫太低
	if pan < 150.0:
		S.absorb += (150.0 - pan) / 50.0 * 0.060 * dt
		S.low_time += dt
	if pan > 198.0:
		S.hot_time += dt
	# 搶酥：內部熟了之後，高油溫讓外皮酥脆並逼出油
	if S.core > 70.0 and pan >= 178.0 and pan <= 206.0:
		S.crisp += dt
		S.absorb = maxf(0.0, S.absorb - 0.05 * dt)
	if S.surf > 1.15:
		S.burn = S.surf - 1.15

func _sim_salmon(dt: float, pan: float) -> void:
	if not S.food:
		return
	S.t_food += dt
	S.side_time = float(S.get("side_time", 0.0)) + dt
	# 中心熟度：厚魚排熱傳導慢，淋奶油加快
	var k_core := 0.010 * (2.2 if S.butter and int(S.face) == 1 else 1.0)
	S.core += (pan - S.core) * (1.0 - exp(-dt * k_core))
	# 只有貼鍋的那一面會上色：皮朝下煎魚皮、翻面後換魚肉面
	var sear := 0.0
	if pan > 130.0:
		sear = 0.045 * pow((pan - 130.0) / 25.0, 1.5)
	if int(S.face) == 0:
		S.skin += sear * dt
		S.skin_time += dt
	else:
		S.flesh += sear * 0.45 * dt
	if S.stuck and pan > 110.0:
		S.skin += 0.006 * dt
	# 奶油香草香氣：溫度適中才有香氣，太燙奶油會燒焦
	if S.butter:
		S.butter_melt = clampf(S.butter_melt + dt * clampf((pan - 60.0) / 120.0, 0.05, 1.0) * 0.35, 0.0, 1.0)
		if int(S.face) == 1 and pan >= 110.0 and pan <= 200.0:
			S.aroma = minf(1.0, S.aroma + dt * 0.4)
		elif pan > 205.0:
			S.flesh += 0.03 * dt
			S.aroma = maxf(0.0, S.aroma - dt * 0.2)

func _sim_gyoza(dt: float, pan: float) -> void:
	if not S.food:
		return
	S.t_food += dt
	var heat: int = S.heat
	if S.water > 0.03:
		# 粉水階段：蓋鍋悶蒸熟內餡；沒蓋蓋子蒸氣跑掉，熟得很慢
		var evap: float = [0.0, 0.025, 0.045, 0.07, 0.12][heat]
		if not S.covered:
			evap *= 1.6
		S.water = maxf(0.0, S.water - evap * dt)
		var cook: float = [0.0, 0.45, 0.75, 1.0, 1.3][heat] * 0.07
		if S.covered:
			S.filling += cook * dt
			S.steam_time += dt
		else:
			S.filling += cook * 0.25 * dt
		return
	# 鍋裡沒水：底部上色
	var brown := 0.0
	if pan > 140.0:
		brown = 0.05 * pow((pan - 140.0) / 46.0, 1.6)
	if not S.watered:
		S.bottom += brown * dt
		S.filling += clampf((pan - 90.0) / 100.0, 0.0, 1.5) * 0.006 * dt
	elif S.covered:
		# 水乾了還悶著：底繼續煎、冰花悶著脆不起來
		S.bottom += brown * 0.7 * dt
		S.crust += brown * 0.35 * dt
		S.filling += 0.02 * dt * clampf((pan - 90.0) / 100.0, 0.0, 1.0)
	else:
		var crisp := 0.0
		if pan > 135.0:
			crisp = 0.09 * pow((pan - 135.0) / 51.0, 1.5)
		S.crust += crisp * dt
		S.bottom += brown * 0.4 * dt
	if S.stuck and pan > 110.0:
		S.bottom += 0.012 * dt

# =====================================================================
# 大廚即時反應
# =====================================================================
func _chef_watch(dt: float) -> void:
	idle_t += dt
	var d: String = S.dish
	var pan: float = S.pan
	var danger := false
	match d:
		"egg":
			danger = S.food and (S.bottom > 0.55 or S.broken)
		"steak":
			danger = maxf(S.side_a, S.side_b) > 0.95
		"scramble":
			danger = S.food and (S.bottom > 0.4 or S.dry > 0.4)
			if S.food and S.since_stir > 5.5 and pan > 110.0:
				say("stir_need", "worried", 9.0)
		"greens":
			danger = S.burn > 0.35 or S.garlic_brown > 0.9
			if S.garlic and not S.greens and S.garlic_brown > 0.7:
				say("garlic_burn", "worried", 8.0)
			if S.greens and S.water > 0.45:
				say("watery", "worried", 10.0)
		"chicken":
			danger = S.food and S.surf > 0.95
			if S.food and pan > 200.0:
				say("oil_too_hot", "worried", 10.0)
			elif S.food and pan < 145.0 and S.heat > 0 and S.t_food > 4.0:
				say("oil_too_low", "worried", 10.0)
			if S.food and S.core > 70.0 and S.crisp < 0.5 and pan < 180.0:
				say("crisp_time", "normal", 12.0)
			if S.food and S.since_turn > 12.0:
				say("chicken_turn", "normal", 12.0)
		"salmon":
			if S.food:
				if int(S.face) == 0:
					if S.skin > 1.12:
						say("skin_burn", "worried", 8.0)
					elif S.skin > 0.85 and S.t_food > 3.0:
						say("fish_flip", "worried", 10.0)
					elif S.t_food > 7.0 and pan < 135.0:
						say("salmon_low", "worried", 12.0)
					if pan > 200.0:
						say("salmon_hot", "worried", 10.0)
				elif S.flesh > 0.85 or S.skin > 1.2:
					danger = true
		"gyoza":
			if S.food:
				if not S.watered:
					if S.bottom > 1.2:
						danger = true
					elif S.bottom > 0.45:
						say("no_water", "worried", 9.0)
				elif S.covered:
					if S.filling >= 0.95 and S.water <= 0.25:
						say("uncover_now", "normal", 9.0)
					elif S.water > 0.3 and S.steam_time > 5.0:
						say("lid_wait", "normal", 14.0)
					if S.water <= 0.03 and S.bottom > 1.1:
						danger = true
				else:
					if S.crust > 1.15 or S.bottom > 1.4:
						say("crust_burn", "worried", 8.0)
	if danger:
		say("burn_warn", "worried", 9.0)
	elif S.heat >= 4 and d in ["egg", "scramble"] and S.food and pan > 200.0:
		say("heat_high", "worried", 12.0)
	if d == "steak" and S.side_time > 11.0 and pan > 150.0 and S.flips < 3:
		var cur: float = S.side_a if int(S.face) == 0 else S.side_b
		if cur > 0.45:
			say("need_flip", "worried", 10.0)
	if idle_t > 16.0:
		say("waiting", "normal", 18.0)
		idle_t = 0.0
	# 做得好
	if d == "egg" and S.food and S.white > 0.85 and S.white < 1.15 and S.bottom < 0.4 and not S.broken and not S.stuck:
		say("good", "thumbsup", 30.0)
	if d == "steak" and S.core > 54.0 and S.core < 61.0 and S.side_a > 0.4 and S.side_b > 0.4 and maxf(S.side_a, S.side_b) < 1.1:
		say("good", "thumbsup", 30.0)
	if d == "chicken" and S.crisp > 3.0:
		say("crisp_ok", "thumbsup", 30.0)
	if d == "salmon" and S.food and int(S.face) == 1 and S.core > 50.0 and S.core < 58.0 and S.skin >= 0.75 and S.skin <= 1.12:
		say("good", "thumbsup", 30.0)
	if d == "gyoza" and S.opened and S.crust > 0.8 and S.crust < 1.15 and S.filling >= 0.9 and S.bottom < 1.4:
		say("crust_ok", "thumbsup", 30.0)

# =====================================================================
# 粒子
# =====================================================================

func _smoke_darkness() -> float:
	var b := 0.0
	match S.dish:
		"egg": b = maxf(S.bottom, 0.6 if S.broken else 0.0)
		"steak": b = maxf(S.side_a, S.side_b) - 0.6
		"scramble": b = maxf(S.bottom, S.dry)
		"greens": b = maxf(S.burn, S.garlic_brown - 0.5)
		"chicken": b = S.surf - 0.7
		"salmon": b = maxf(S.skin - 0.7, S.flesh - 0.4)
		"gyoza": b = maxf(S.bottom - 0.9, S.crust - 0.8)
	if DishesNew.has(S.dish):
		b = float(S.burn)
	var heat_f: float = clampf((S.pan - 200.0) / 40.0, 0.0, 0.5)
	return clampf(maxf(b, heat_f), 0.0, 1.0)

func _spawn_particles(dt: float) -> void:
	if S.is_empty():
		return
	var pan: float = S.pan
	var cooking: bool = S.food and pan > 100.0
	# 蒸氣
	if cooking and pan < 215.0 and randf() < dt * 9.0:
		particles.append({"k": "steam", "x": randf_range(-0.25, 0.25), "y": 0.0, "vx": randf_range(-0.03, 0.03), "vy": -randf_range(0.25, 0.4), "life": 1.0, "s": randf_range(0.5, 1.0)})
	# 過熱濃煙
	if pan > 205.0 and (S.food or S.get("garlic", false)) and randf() < dt * 14.0:
		particles.append({"k": "smoke", "x": randf_range(-0.2, 0.2), "y": 0.0, "vx": randf_range(-0.04, 0.04), "vy": -randf_range(0.3, 0.5), "life": 1.0, "s": randf_range(0.7, 1.3), "dk": _smoke_darkness()})
	if S.dish == "greens" and S.garlic and not S.greens and pan > 120.0 and randf() < dt * 6.0:
		particles.append({"k": "steam", "x": randf_range(-0.2, 0.2), "y": 0.0, "vx": 0.0, "vy": -0.3, "life": 1.0, "s": 0.6})
	# 油花
	if cooking and S.dish != "chicken" and randf() < dt * (2.0 + (pan - 100.0) / 20.0):
		particles.append({"k": "oil", "x": randf_range(-0.3, 0.3), "y": 0.0, "vx": randf_range(-0.25, 0.25), "vy": -randf_range(0.3, 0.7), "life": 1.0, "s": randf_range(0.4, 0.9)})
	# 炸雞：細密氣泡，頻率隨油溫
	if S.dish == "chicken" and S.food and pan > 110.0:
		var n := dt * clampf((pan - 110.0) * 0.9, 2.0, 90.0)
		while n > 0.0:
			if randf() < n:
				particles.append({"k": "bubble", "x": randf_range(-0.36, 0.36), "y": randf_range(-0.12, 0.12), "vx": randf_range(-0.02, 0.02), "vy": -randf_range(0.02, 0.08), "life": 1.0, "s": randf_range(0.3, 0.8)})
			n -= 1.0
	# 冰花鍋貼：蓋鍋時鍋緣大量蒸氣、開蓋粉水滾泡
	if S.dish == "gyoza" and S.water > 0.03 and S.heat > 0:
		var rate: float = dt * (14.0 + 9.0 * float(S.heat))
		while rate > 0.0:
			if randf() < rate:
				var ang := randf_range(0.0, TAU)
				var rim: float = randf_range(0.34, 0.44) if S.covered else randf_range(0.0, 0.3)
				particles.append({"k": "steam", "x": cos(ang) * rim, "y": sin(ang) * rim * 0.75, "vx": cos(ang) * 0.09, "vy": -randf_range(0.22, 0.55), "life": 1.0, "s": randf_range(0.55, 1.15)})
			rate -= 1.0
		if not S.covered and randf() < dt * 40.0:
			particles.append({"k": "bubble", "x": randf_range(-0.3, 0.3), "y": randf_range(-0.1, 0.16), "vx": 0.0, "vy": -0.03, "life": 1.0, "s": randf_range(0.5, 1.1)})
	# 醬汁滾泡（照燒／三杯）
	if DishesNew.has(S.dish) and S.food and pan > 105.0 and ((S.dish == "teriyaki" and int(S.step) >= 3) or (S.dish == "sanbei" and int(S.step) >= 3)) and randf() < dt * (10.0 + (pan - 105.0) * 0.4):
		particles.append({"k": "bubble", "x": randf_range(-0.28, 0.28), "y": randf_range(-0.08, 0.16), "vx": 0.0, "vy": -0.03, "life": 1.0, "s": randf_range(0.5, 1.2)})
	# 奶油融化泡泡
	if ((S.dish == "steak" or S.dish == "salmon") and S.butter or (S.dish == "shrimp" and int(S.step) >= 3)) and pan > 90.0 and randf() < dt * 16.0 * (1.0 - float(S.get("butter_melt", 0.3)) * 0.5):
		particles.append({"k": "butter", "x": randf_range(-0.25, 0.25), "y": randf_range(-0.05, 0.1), "vx": 0.0, "vy": -0.05, "life": 1.0, "s": randf_range(0.3, 0.7)})

func _update_particles(dt: float) -> void:
	for p in particles:
		p["age"] = float(p.get("age", 0.0)) + dt
		p.x += p.vx * dt
		p.y += p.vy * dt
		var decay := 0.55
		if p.k == "oil":
			p.vy += 1.6 * dt
			decay = 1.4
		elif p.k == "bubble":
			decay = 1.6
		elif p.k == "butter":
			decay = 1.8
		p.life -= dt * decay
	particles = particles.filter(func(p): return p.life > 0.0)
	if particles.size() > 400:
		particles = particles.slice(particles.size() - 400)

# =====================================================================
# 結算評分
# =====================================================================
func _clamp_score(x: float) -> float:
	return clampf(x, 0.0, 100.0)

func finish() -> void:
	if S.is_empty() or S.done:
		return
	S.done = true
	S.heat = 0
	play_sfx("plate")
	var d: String = S.dish
	var reasons := []      # 失敗／扣分原因
	var doneness := 0.0    # 熟度 %
	var heat_score := 100.0
	var look := 100.0
	var look_text := ""
	var done_text := ""
	var fatal := false
	var visual := "perfect"  # raw / perfect / over / burnt
	var r := {}
	var cap := 3             # 本局最高可得等級：3=S 2=A 1=B 0=失敗
	var timeup := mode == "timeattack" and ta_left <= 0.0
	var unlock_before := Progress.unlock_keys(save)
	var stars_before := Progress.dish_stars(save, d)
	if DishesNew.has(d):
		var ns := DishesNew.score(S)
		reasons = ns.reasons; fatal = ns.fatal; visual = ns.visual; look = ns.look; heat_score = ns.heat_score
		cap = ns.cap; doneness = ns.doneness; done_text = ns.done_text; look_text = ns.look_text
	elif DishesPlus.has(d):
		var ns2 := DishesPlus.score(S)
		reasons = ns2.reasons; fatal = ns2.fatal; visual = ns2.visual; look = ns2.look; heat_score = ns2.heat_score
		cap = ns2.cap; doneness = ns2.doneness; done_text = ns2.done_text; look_text = ns2.look_text
	match d:
		"egg":
			if not S.food:
				fatal = true; reasons.append("鍋子裡空空的，根本還沒打蛋下鍋！"); visual = "raw"
			var w: float = S.white
			doneness = clampf(w / 1.0 * 100.0, 0, 100) if w <= 1.0 else clampf(100.0 - (w - 1.15) * 120.0, 0, 100)
			if S.stuck:
				fatal = true
				reasons.append("沒倒油或冷鍋就打蛋，整顆黏在鍋底救不回來了！" if not S.oil else "冷鍋就打蛋，蛋白黏在鍋底撕不下來！")
			if w < 0.6:
				fatal = true; reasons.append("太早起鍋，蛋白還是透明的，這還是生的！"); visual = "raw"
			elif w < 0.85:
				reasons.append("蛋白還沒完全凝固，再煎一下下會更好。"); heat_score -= 20; visual = "raw"; cap = mini(cap, 1)
			if S.broken:
				reasons.append("火太大，蛋黃被煎破了，金黃蛋液流滿鍋！"); look -= 45; heat_score -= 30
				if visual == "perfect": visual = "over"
			if S.bottom > 1.0:
				fatal = true; reasons.append("鍋底整個焦黑，荷包蛋變成黑炭餅乾！"); visual = "burnt"; look -= 60
			elif S.bottom > 0.6:
				reasons.append("底部煎過頭了，邊緣焦黑苦苦的。"); look -= 30; heat_score -= 15
				if visual == "perfect": visual = "over"
			elif S.bottom > 0.35:
				look -= 10
			if w > 1.35:
				reasons.append("煎太久了，蛋黃都變硬了！"); look -= 25; visual = "over"
			if S.stuck:
				visual = "burnt" if S.bottom > 1.0 else "raw"
				look -= 50
			if S.bottom > 1.0:
				visual = "burnt"
			done_text = "蛋白凝固・半熟蛋黃" if visual == "perfect" else ("蛋白未熟" if visual == "raw" else ("底部焦黑" if visual == "burnt" else "過熟偏老"))
			if S.stuck:
				look_text = "黏鍋破損・撕不下來"
			elif visual == "raw":
				look_text = "蛋白透明未熟"
			elif S.bottom > 0.6 or visual == "burnt":
				look_text = "邊緣焦黑"
			elif S.broken:
				look_text = "蛋黃破裂"
			else:
				look_text = "潔白蛋白・金黃脆邊" if look >= 85 else "色澤普通"
			heat_score -= S.overheat * 6.0
		"steak":
			var core: float = S.core
			var sa: float = S.side_a
			var sb: float = S.side_b
			var smin: float = minf(sa, sb)
			var smax: float = maxf(sa, sb)
			doneness = clampf((core - 25.0) / (57.0 - 25.0) * 100.0, 0, 100) if core <= 57.0 else clampf(100.0 - (core - 62.0) * 4.0, 0, 100)
			done_text = "五分熟" if core >= 54.0 and core <= 63.0 else ("三分熟・偏生" if core < 54.0 else ("七分熟・偏老" if core <= 70.0 else "全熟"))
			if S.flips == 0:
				fatal = true; reasons.append("完全沒翻面！有一面根本沒煎到。")
			if core < 45.0 and not (smax > 1.25):
				fatal = true; reasons.append("太早起鍋，裡面還是生的，切開都在流血水！"); visual = "raw"
			elif core < 54.0 and not (smax > 1.25):
				reasons.append("中心溫度不夠，比五分熟還生一些。"); cap = mini(cap, 2)
				if core < 52.0: visual = "raw"
			if smax > 1.25 and core < 54.0:
				fatal = true; reasons.append("大火一路催到底，外焦內生！外面焦黑裡面還是生的。"); visual = "burnt"
			elif smax > 1.25:
				reasons.append("表面煎到焦黑了，火候太猛。"); look -= 45; visual = "burnt"
			elif smax > 1.18:
				reasons.append("表面有點煎過頭，焦痕太深。"); look -= 20; visual = "over"
			if smin < 0.5 and S.flips > 0:
				reasons.append("有一面梅納焦痕不足，雙面都煎出金黃才算到位。"); look -= 25; cap = mini(cap, 1)
			if core > 70.0:
				reasons.append("煎太久，牛排已經全熟又柴了。"); visual = "over"; look -= 20; cap = mini(cap, 1)
			elif core > 63.0:
				reasons.append("超過五分熟了，肉汁流失一些。"); cap = mini(cap, 2)
			if not S.butter:
				reasons.append("奶油蒜頭都沒下，少了香氣與光澤。"); look -= 20; heat_score -= 10; cap = mini(cap, 1)
			elif S.flags.get("butter_early", false):
				reasons.append("奶油太早下鍋，封邊還沒完成就被燒焦香味。"); cap = mini(cap, 1)
			if S.hot_time < 3.0:
				reasons.append("沒有用大火預熱封邊。"); heat_score -= 15; cap = mini(cap, 1)
			if look >= 85 and smin >= 0.5:
				look_text = "雙面金黃梅納焦痕"
			elif smax > 1.18:
				look_text = "表面焦黑"
			elif smin < 0.5:
				look_text = "有一面焦痕不足"
			else:
				look_text = "色澤尚可"
			r["core"] = core
		"scramble":
			var st: float = S.set
			doneness = clampf(st * 100.0, 0, 100) if st <= 1.0 else clampf(100.0 - S.dry * 100.0, 0, 100)
			if not S.food:
				fatal = true; reasons.append("鍋子裡空空的，蛋液都還沒下鍋！"); visual = "raw"
			elif st < 0.6:
				fatal = true; reasons.append("太早起鍋，蛋還是液狀的，根本沒熟！"); visual = "raw"
			elif st < 0.85:
				reasons.append("還有點太濕，再炒一下會更好。"); visual = "raw"
			if S.dry > 0.6:
				fatal = true; reasons.append("炒太久，炒蛋變乾老硬塊，咬下去卡牙！"); visual = "burnt"
			elif S.dry > 0.25:
				reasons.append("有點炒老了，不夠滑嫩。"); look -= 25; visual = "over"
			if S.bottom > 0.8:
				fatal = true; reasons.append("太久沒翻炒，鍋底焦黑結硬塊！"); visual = "burnt"
			elif S.bottom > 0.35:
				reasons.append("底部有點焦，翻炒要勤快一點。"); look -= 25
			if S.stuck:
				fatal = true; reasons.append("沒倒油或冷鍋就下蛋液，整鍋黏在鍋底！")
			if S.food and S.stirs == 0:
				reasons.append("從頭到尾都沒翻炒，這是煎蛋不是炒蛋。"); look -= 20; cap = mini(cap, 1)
			if S.flags.get("overstir", false):
				look -= 8
			if S.stuck:
				visual = "raw" if S.set < 0.85 else "over"
				look -= 50
			done_text = "柔滑剛好凝固" if visual == "perfect" else ("尚未凝固" if visual == "raw" else ("乾老焦糊" if visual == "burnt" else "偏老"))
			if S.stuck:
				look_text = "黏鍋結塊・撕不下來"
			elif visual == "burnt" or S.bottom > 0.35:
				look_text = "焦底結塊"
			elif visual == "raw":
				look_text = "蛋液未熟・濕軟"
			elif visual == "over":
				look_text = "乾老偏深"
			else:
				look_text = "金黃滑嫩" if look >= 85 else "色澤偏深"
		"greens":
			var g: float = S.green
			doneness = clampf(g * 100.0, 0, 100) if g <= 1.0 else clampf(100.0 - (g - 1.1) * 100.0, 0, 100)
			if not S.greens:
				fatal = true; reasons.append("青菜都還沒下鍋！"); visual = "raw"
			elif g < 0.55:
				fatal = true; reasons.append("太早起鍋，青菜還是生的！"); visual = "raw"
			elif g < 0.8:
				reasons.append("青菜還有點生，再炒一下。"); visual = "raw"
			if not S.oil:
				reasons.append("沒倒油就下鍋，蒜頭乾燒、青菜沒有油亮光澤。"); look -= 30; heat_score -= 10; cap = mini(cap, 1)
			if not S.garlic:
				reasons.append("沒有先爆香蒜頭，少了蒜香。"); look -= 15; cap = mini(cap, 1)
			if S.garlic_brown > 1.0:
				reasons.append("蒜頭爆香過頭炒焦了，帶苦味。"); look -= 25
			if S.water > 0.7:
				fatal = true; reasons.append("火太小或太久沒炒，青菜出水軟爛，根本是煮青菜湯！"); visual = "over"
			elif S.water > 0.35:
				reasons.append("青菜有點出水，不夠翠綠油亮。"); look -= 25
			if S.burn > 0.6:
				fatal = true; reasons.append("收汁過頭燒焦了，青菜變成黑炭！"); visual = "burnt"
			elif S.burn > 0.25:
				reasons.append("有點炒過頭，邊緣焦掉了。"); look -= 20; visual = "over"
			if visual == "perfect":
				done_text = "熟度剛好・翠綠"
			elif visual == "raw":
				done_text = "偏生"
			elif visual == "burnt":
				done_text = "燒焦"
			elif S.water > 0.7:
				done_text = "出水軟爛"
			elif S.water > 0.35:
				done_text = "稍微出水"
			else:
				done_text = "熟度剛好・邊緣微焦" if S.burn <= 0.45 else "偏熟・邊緣焦黃"
			if visual == "burnt":
				look_text = "燒焦黑掉"
			elif S.water > 0.35:
				look_text = "出水軟爛"
			elif visual == "raw":
				look_text = "葉片生硬偏生"
			elif visual == "over":
				look_text = "邊緣微焦" if S.burn <= 0.45 else "邊緣焦黃・過熟"
			else:
				look_text = "翠綠油亮・收汁剛好" if look >= 85 else "色澤普通"
		"chicken":
			var core: float = S.core
			var sf: float = S.surf
			doneness = clampf((core - 25.0) / (74.0 - 25.0) * 100.0, 0, 100) if core <= 74.0 else clampf(100.0 - (core - 86.0) * 3.0, 0, 100)
			if not S.food:
				fatal = true; reasons.append("雞腿都還沒下油鍋！"); visual = "raw"
			elif core < 70.0 and sf > 1.0:
				fatal = true; reasons.append("油溫太高，外焦內生！外面焦黑，裡面還是生肉。"); visual = "burnt"
			elif core < 62.0:
				fatal = true; reasons.append("還沒炸熟，裡面還帶血水！"); visual = "raw"
			elif core < 70.0:
				reasons.append("內部還差一點熟，再炸一下。"); visual = "raw"
			if sf > 1.3:
				fatal = true; reasons.append("外皮炸到焦黑了！"); visual = "burnt"; look -= 60
			elif sf > 1.1:
				reasons.append("外皮顏色太深，偏焦。"); look -= 25; visual = "over"
			if S.absorb > 0.6:
				fatal = true; reasons.append("油溫太低，整支吸油軟爛，油膩膩的！"); visual = "over"; look -= 40
			elif S.absorb > 0.3:
				reasons.append("油溫偏低，雞腿吸了一些油，不夠酥。"); look -= 20
			if S.crisp < 2.0 and not fatal:
				reasons.append("最後沒有拉高油溫搶酥逼油，外皮不夠酥脆。"); look -= 18; cap = mini(cap, 1)
			if S.food and S.turns == 0 and not fatal:
				reasons.append("整鍋都沒翻動，上色不均勻。"); look -= 10
			if sf < 0.55 and not fatal and core >= 62.0:
				reasons.append("外皮還沒炸上色，顏色太淡，不夠金黃酥脆。"); look -= 20; cap = mini(cap, 1)
				if visual == "perfect": visual = "raw"
			if core > 88.0:
				reasons.append("炸太久，肉變乾柴了。"); look -= 15; cap = mini(cap, 2)
				if visual == "perfect": visual = "over"
			done_text = "內部全熟多汁" if core >= 70.0 and core <= 88.0 else ("內部未熟" if core < 70.0 else "過熟乾柴")
			if visual == "burnt" or sf > 1.1:
				look_text = "外皮焦黑"
			elif S.absorb > 0.3:
				look_text = "吸油軟爛・外皮不酥"
			elif sf < 0.55:
				look_text = "外皮偏白・還沒上色"
			elif sf > 1.02:
				look_text = "外皮顏色偏深"
			elif S.crisp < 2.0:
				look_text = "金黃但不夠酥脆"
			else:
				look_text = "金黃酥脆・搶酥成功"
			r["core"] = core
		"salmon":
			var core: float = S.core
			var sk: float = S.skin
			doneness = clampf((core - 25.0) / (51.0 - 25.0) * 100.0, 0, 100) if core <= 58.0 else clampf(100.0 - (core - 58.0) * 4.0, 0, 100)
			done_text = "中心嫩滑剛好熟" if core >= 50.0 and core <= 60.0 else ("中心未熟" if core < 50.0 else "過熟乾柴")
			if not S.food:
				fatal = true; reasons.append("鍋子裡空空的，鮭魚都還沒下鍋！"); visual = "raw"
			else:
				if S.stuck and not S.oil:
					fatal = true; reasons.append("沒倒油就下鍋，魚皮整片黏在鍋底撕破了！"); look -= 50; visual = "over"
				elif S.stuck:
					fatal = true; reasons.append("冷鍋就下鮭魚，魚皮黏鍋撕不下來！"); look -= 50; visual = "over"
				elif S.cold_drop:
					reasons.append("鍋子還沒熱就下鍋，魚皮有點黏鍋。"); look -= 20; cap = mini(cap, 1)
				if S.flips == 0:
					fatal = true; reasons.append("完全沒翻面，上面的魚肉根本沒煎到！")
				if (sk > 1.3 or S.flesh > 1.1) and core < 45.0:
					fatal = true; reasons.append("火太大，外焦內生！魚皮焦黑黏鍋，中心還是生的。"); visual = "burnt"; look -= 55
				elif sk > 1.3 or S.flesh > 1.1:
					fatal = true; reasons.append("魚皮煎到焦黑黏鍋，苦味都出來了！"); visual = "burnt"; look -= 55
				elif sk > 1.15:
					reasons.append("魚皮上色太深，邊緣偏焦。"); look -= 22; visual = "over"; cap = mini(cap, 2)
				if core < 45.0 and not (sk > 1.3 or S.flesh > 1.1):
					fatal = true; reasons.append("太早起鍋，鮭魚中心還是生的！"); visual = "raw"
				elif core >= 45.0 and core < 50.0:
					reasons.append("中心還差一點熟，再煎一下下。"); cap = mini(cap, 2); visual = "raw"
				if sk < 0.45 and visual != "burnt":
					fatal = true; reasons.append("火太小又太早翻面，魚皮軟爛不脆，像溼抹布！"); look -= 40; visual = "over"
				elif sk < 0.75 and visual != "burnt":
					reasons.append("魚皮還不夠脆，皮朝下用中小火多煎一會兒。"); look -= 22; cap = mini(cap, 1)
					if visual == "perfect": visual = "over"
				if core > 72.0:
					fatal = true; reasons.append("煎太久，鮭魚乾柴到掉屑！")
					if visual == "perfect": visual = "over"
				elif core > 63.0:
					reasons.append("煎過頭了，魚肉偏乾柴。"); look -= 20; cap = mini(cap, 1)
					if visual == "perfect": visual = "over"
				if not S.butter:
					reasons.append("沒有淋奶油香草，少了香氣。"); look -= 18; heat_score -= 8; cap = mini(cap, 1)
				elif S.flags.get("baste_early", false):
					reasons.append("魚皮還朝下就淋奶油，皮泡軟了、香氣也散了。"); look -= 12; cap = mini(cap, 1)
				elif S.aroma < 0.6:
					reasons.append("奶油才剛下就起鍋，香草香氣還沒淋進去。"); look -= 8; cap = mini(cap, 2)
			if visual == "burnt":
				look_text = "魚皮焦黑"
			elif S.stuck:
				look_text = "黏鍋破皮"
			elif sk < 0.75:
				look_text = "魚皮軟爛不脆"
			elif sk > 1.15:
				look_text = "魚皮偏焦"
			elif core > 63.0:
				look_text = "皮脆但肉偏乾"
			elif visual == "raw":
				look_text = "皮脆但中心偏生"
			else:
				look_text = "金黃脆皮・奶油香草" if S.butter else "金黃脆皮"
			r["core"] = core
			r["skin"] = sk
		"gyoza":
			var fill: float = S.filling
			var cr: float = S.crust
			var bt: float = S.bottom
			doneness = clampf(fill / 0.95 * 100.0, 0, 100) if fill <= 1.45 else clampf(100.0 - (fill - 1.45) * 100.0, 0, 100)
			done_text = "內餡熟透多汁" if fill >= 0.9 and fill <= 1.45 else ("內餡未熟" if fill < 0.9 else "悶過頭皮爛")
			var burnt: bool = cr > 1.4 or bt > 1.6
			if not S.food:
				fatal = true; reasons.append("鍋子裡空空的，鍋貼都還沒排下去！"); visual = "raw"
			else:
				if S.stuck:
					fatal = true; reasons.append("沒倒油就排鍋貼，整排黏在鍋底扯破了！"); look -= 50
				if not S.watered:
					fatal = true; reasons.append("沒倒麵粉水蓋鍋悶蒸，內餡是生的，也沒有冰花！"); visual = "raw"
				elif fill < 0.6:
					fatal = true; reasons.append("太早開蓋起鍋，內餡還是生的！"); visual = "raw"
				elif fill < 0.9:
					reasons.append("悶蒸時間不夠，內餡中心還差一點熟。"); cap = mini(cap, 1); visual = "raw"
				if burnt:
					fatal = true; reasons.append("收過頭了，冰花和鍋貼底整片燒焦！"); visual = "burnt"; look -= 60
				elif cr > 1.18 or bt > 1.4:
					reasons.append("冰花顏色太深，偏焦了。"); look -= 22; cap = mini(cap, 2)
					if visual == "perfect": visual = "over"
				if S.watered and not burnt:
					if S.covered:
						fatal = true; reasons.append("蓋子沒開就起鍋，蒸氣悶成軟皮，冰花完全沒出來！"); visual = "over"; look -= 40
					elif S.water > 0.2:
						fatal = true; reasons.append("水分還沒收乾就起鍋，底部濕軟、沒有冰花！"); visual = "over"; look -= 40
					elif cr < 0.45:
						reasons.append("太早起鍋，底部濕軟沒冰花。"); look -= 35; cap = mini(cap, 1)
						if visual == "perfect": visual = "over"
					elif cr < 0.75:
						reasons.append("冰花還沒收脆，再多收一下水分。"); look -= 18; cap = mini(cap, 1)
						if visual == "perfect": visual = "over"
				if S.watered and S.flags.get("water_early", false):
					reasons.append("還沒煎出金黃底就倒水，底部少了焦香。"); look -= 15; cap = mini(cap, 1)
				if fill > 1.45:
					reasons.append("悶太久，鍋貼皮泡爛了。"); look -= 18; cap = mini(cap, 2)
					if visual == "perfect": visual = "over"
			if visual == "burnt":
				look_text = "冰花燒焦"
			elif S.stuck:
				look_text = "黏鍋破皮"
			elif not S.watered or S.covered or S.water > 0.2 or cr < 0.45:
				look_text = "濕軟沒冰花"
			elif cr < 0.75:
				look_text = "冰花偏軟"
			elif cr > 1.18 or bt > 1.4:
				look_text = "冰花偏深"
			else:
				look_text = "金黃冰花脆邊"
			r["filling"] = fill
			r["crust"] = cr
	doneness = _clamp_score(doneness)
	heat_score = _clamp_score(heat_score - (100.0 - doneness) * 0.25)
	# 星等要和評語一致：焦黑／過頭／未熟時，火候與色澤不能還顯示滿分
	if visual == "burnt":
		heat_score = minf(heat_score, 45.0); look = minf(look, 45.0)
	elif visual == "over" or visual == "raw":
		heat_score = minf(heat_score, 72.0); look = minf(look, 72.0)
	if fatal:
		heat_score = minf(heat_score, 50.0)
	look = _clamp_score(look)
	if fatal:
		look = minf(look, 30.0)   # 失敗的成品外觀不能還是滿分
	var pen24: float = float(V24.before_grade(self, reasons).penalty)
	if pen24 > 0.0:
		heat_score = maxf(heat_score - pen24, 0.0)
		look = maxf(look - pen24 * 0.5, 0.0)
	var total := doneness * 0.4 + heat_score * 0.3 + look * 0.3
	var grade := "B"
	if fatal or doneness < 45.0 or look < 35.0:
		grade = "失敗"
	elif total >= 88.0 and doneness >= 85.0:
		grade = "S"
	elif total >= 74.0:
		grade = "A"
	elif total >= 55.0:
		grade = "B"
	else:
		grade = "失敗"
	if timeup:
		grade = "失敗"
		reasons.push_front("時間到！限時挑戰沒能在倒數前起鍋。")
	# 只要有任何扣分評語、或外觀不完美，就不給 S；核心步驟沒做最高 B
	if not reasons.is_empty() or visual != "perfect":
		cap = mini(cap, 2)
	var names := ["失敗", "B", "A", "S"]
	grade = names[mini(names.find(grade), cap)]
	if reasons.is_empty():
		if grade == "S":
			reasons.append("火候掌控完美，這道菜可以端上桌了！")
		else:
			# 沒踩到任何扣分項、但差一點拿 S：給具體原因，評語與火候欄不能寫「完美」
			var near: Array = ["", "火候差一點點，在黃金時機出手就能拿 S！"] if DishesNew.has(d) else _near_miss(d)
			reasons.append(near[1])
			if d == "greens" and visual == "perfect" and near[0] != "":
				done_text = near[0]
			heat_score = minf(heat_score, 89.0)
	result = {
		"grade": grade, "doneness": doneness, "heat": heat_score, "look": look, "total": total,
		"reasons": reasons, "done_text": done_text, "look_text": look_text, "visual": visual,
		"stars_heat": clampi(int(round(heat_score / 20.0)), 1, 5), "stars_look": clampi(int(round(look / 20.0)), 1, 5 if visual == "perfect" else 3),
		"dish": d,
	}
	for k in r.keys():
		result[k] = r[k]
	# 最佳紀錄
	var order := {"失敗": 0, "B": 1, "A": 2, "S": 3}
	var key := d + "_" + mode
	var best: Dictionary = save.best
	if not best.has(key) or order[grade] > order.get(best[key], 0):
		best[key] = grade
		save["best"] = best
	var celebrate := []
	if grade != "失敗" and Progress.equipped(save) == "iron_wok":
		save["wok_clears"] = int(save.get("wok_clears", 0)) + 1
	if mode == "timeattack" and grade != "失敗":
		var used := float(TA_LIMIT.get(d, 90)) - ta_left
		var pts := int({"S": 1000, "A": 700, "B": 400}[grade]) + int(ta_left * 10.0) + best_combo * 150
		var ta: Dictionary = save.get("ta", {})
		var rec: Dictionary = ta.get(d, {})
		var nr := {"time": used if rec.is_empty() else minf(used, float(rec.get("time", used))), "score": pts if rec.is_empty() else maxi(pts, int(rec.get("score", 0)))}
		result["ta_score"] = pts
		result["ta_time"] = used
		result["ta_new"] = rec.is_empty() or pts > int(rec.get("score", 0)) or used < float(rec.get("time", 1e9))
		ta[d] = nr
		save["ta"] = ta
	for k2 in Progress.unlock_keys(save):
		if not k2 in unlock_before:
			celebrate.append(k2)
	result["celebrate"] = celebrate
	result["new_stars"] = maxi(0, Progress.dish_stars(save, d) - stars_before)
	result["combo"] = best_combo
	result["timeup"] = timeup
	if DishesNew.has(d):
		result["img"] = DishesNew.result_tex(d, visual)
	elif DishesPlus.has(d):
		result["img"] = DishesPlus.result_tex(d, visual)
	_write_save()
	screen = "result"
	pan_panel = false
	match grade:
		"S":
			play_sfx("grade_s", 1.0, -10.0)
			play_jingle(true)
			say("result_s", "laugh", 0.0, true)
		"A":
			play_sfx("grade_a", 1.0, -10.0)
			play_jingle(true)
			say("result_a", "thumbsup", 0.0, true)
		"B":
			play_sfx("grade_b", 1.0, -10.0)
			play_jingle(false)
			say("result_b", "normal", 0.0, true)
		_:
			play_sfx("grade_fail", 1.0, -10.0)
			play_jingle(false)
			var fk := _fail_voice_key(d, reasons)
			say(fk, "fail", 0.0, true)
	if grade in ["S", "A"]:
		if d == "steak":
			chef_mood = "eating"   # 只有牛排成功時大廚才吃牛排
		else:
			chef_mood = "laugh" if grade == "S" else "thumbsup"
	elif grade == "失敗":
		chef_mood = "facepalm"
	fx.result_t = 0.0
	v23["serve_zoom"] = 0.0
	V24.on_result(self)
	_write_save()
	queue_redraw()

func _near_miss(d: String) -> Array:
	var over := false
	var under := false
	match d:
		"egg": over = S.white > 1.15; under = S.white < 1.0
		"steak": over = S.core > 62.0; under = S.core < 57.0
		"scramble": over = S.set > 1.0; under = S.set < 1.0
		"greens": over = S.green > 1.1; under = S.green < 1.0
		"chicken": over = S.core > 86.0; under = S.core < 74.0
		"salmon": over = S.core > 58.0; under = S.core < 51.0
		"gyoza": over = S.filling > 1.3; under = S.filling < 0.95
	if over:
		return ["熟度稍過", "多煮了幾秒，口感稍微老了一點，下次早一點起鍋。"]
	if under:
		return ["熟度稍嫩", "火候還差一點點，下次多等幾秒再起鍋。"]
	return ["", "整體不錯，但火力控制還不夠穩，離滿分只差一步。"]

func _fail_voice_key(d: String, reasons: Array) -> String:
	if mode == "timeattack" and ta_left <= 0.0:
		return "time_up"
	if DishesNew.has(d):
		return "fail_" + d
	var txt := " ".join(reasons)
	if d == "salmon":
		if "空空" in txt: return "fail_no_food_fish"
		if "黏在鍋底" in txt or "黏鍋撕" in txt: return "fail_stick_fish"
		if "外焦內生" in txt: return "fail_high"
		if "焦黑" in txt: return "fail_burnt"
		if "生" in txt: return "fail_raw"
		if "軟爛" in txt: return "fail_soft_skin"
		if "沒翻面" in txt: return "fail_no_flip_fish"
		if "乾柴" in txt: return "fail_dry_fish"
		return "result_fail"
	if d == "gyoza":
		if "空空" in txt: return "fail_no_food_gyoza"
		if "黏在鍋底" in txt: return "fail_stick_gyoza"
		if "燒焦" in txt: return "fail_burnt"
		if "內餡" in txt: return "fail_filling_raw"
		if "蓋子沒開" in txt: return "fail_lid_on"
		if "冰花" in txt: return "fail_no_crust"
		return "result_fail"
	if "沒翻面" in txt and not "外焦內生" in txt: return "fail_no_flip"
	if "外焦內生" in txt: return "fail_crisp_out_raw" if d == "chicken" else "fail_high"
	if "吸油" in txt: return "fail_soggy"
	if "血水" in txt: return "fail_bloody" if d == "chicken" else "fail_raw"
	if "黏" in txt: return "fail_no_oil"
	if "空空" in txt: return "fail_no_food"
	if "蛋黃" in txt and "破" in txt: return "fail_broken"
	if "乾老" in txt: return "fail_dry"
	if "出水" in txt: return "fail_watery"
	if "焦" in txt: return "fail_burnt"
	if "生" in txt: return "fail_raw"
	return "result_fail"

# =====================================================================
# 教學提示
# =====================================================================
func _tutorial_hint() -> String:
	var d: String = S.dish
	if DishesNew.has(d):
		return DishesNew.hint(S)
	if DishesPlus.has(d):
		return DishesPlus.hint(S)
	var pan: float = S.pan
	# 已經煎過頭時，提示改成補救動作
	if d == "egg" and S.food and (S.bottom > 0.5 or S.broken): return "底部開始焦了，快按「起鍋」！"
	if d == "scramble" and S.food and (S.bottom > 0.35 or S.dry > 0.25): return "炒過頭了，快按「起鍋」！"
	if d == "greens" and S.greens and S.burn > 0.25: return "快燒焦了，快按「起鍋」！"
	if d == "steak" and maxf(S.side_a, S.side_b) > 1.18: return "表面快焦黑了，快按「起鍋」！"
	if d == "chicken" and S.food and S.surf > 1.08: return "外皮快焦了，按「撈起瀝油」！"
	if d == "salmon" and S.food and (S.skin > 1.12 or S.flesh > 0.95): return "快焦黑了，立刻按「起鍋」！"
	if d == "gyoza" and S.food and (S.crust > 1.15 or S.bottom > 1.45): return "冰花快焦了，按「起鍋」！"
	match d:
		"salmon":
			if S.heat == 0 and not S.food: return "步驟 1：按「開火」選中小火，先把鍋子預熱"
			if not S.oil: return "步驟 2：按「倒油」下少許油，魚皮才不黏鍋"
			if not S.food:
				if pan < 130.0: return "步驟 3：等鍋溫到 130°C 以上再下鮭魚"
				if pan > 190.0: return "鍋子太燙！轉中小火降溫，不然外焦內生"
				return "步驟 3：按「下鮭魚」，魚皮朝下放"
			if S.flips == 0:
				if pan > 180.0: return "火太大！轉回「中小火」慢慢逼油"
				if pan < 138.0 and S.t_food > 3.0: return "火太小皮不會脆，轉「中小火」"
				if S.skin < 0.85: return "步驟 4：保持中小火，把魚皮逼油煎脆"
				return "步驟 5：魚皮金黃酥脆了，按「翻面」！"
			if not S.butter: return "步驟 6：按「淋奶油」，下奶油香草澆淋"
			if S.core < 51.0 or S.aroma < 0.7: return "步驟 7：邊淋邊煎，讓中心嫩熟、吸飽香氣"
			return "步驟 8：中心剛好熟了，按「起鍋」！"
		"gyoza":
			if S.heat == 0 and not S.food: return "步驟 1：按「開火」選中火，先把鍋子預熱"
			if not S.oil: return "步驟 2：按「倒油」，沒油鍋貼會黏底"
			if not S.food:
				if pan < 140.0: return "步驟 3：等鍋溫到 140°C 以上再排鍋貼"
				return "步驟 3：按「排鍋貼」，整齊排進鍋裡"
			if not S.watered:
				if S.bottom < 0.4: return "步驟 4：中火煎底，煎到金黃焦香"
				return "步驟 5：底部金黃了，按「倒粉水蓋鍋」！"
			if S.covered:
				if S.filling < 0.95 or S.water > 0.3: return "步驟 6：中火蓋鍋悶蒸，先別偷開蓋"
				return "步驟 7：內餡熟了、水快乾了，按「開蓋」！"
			if S.water > 0.03: return "步驟 8：中火收乾水分，冰花就要出來了"
			if S.crust < 0.85: return "步驟 8：繼續收，等冰花變金黃酥脆"
			return "步驟 9：金黃冰花成形，按「起鍋」！"
		"egg":
			if S.heat == 0 and not S.food: return "步驟 1：按「開火」選擇中小火，先把鍋子預熱"
			if not S.oil: return "步驟 2：鍋子熱起來後按「倒油」，沒油會黏鍋！"
			if not S.food:
				if pan < 120.0: return "步驟 3：等油溫到 120°C 以上再按「打蛋」"
				if pan > 195.0: return "油溫太高了！轉小火降溫，不然會破黃焦底"
				return "步驟 3：油溫剛好，按「打蛋」下鍋"
			if S.white < 0.9: return "步驟 4：保持中小火慢煎，等蛋白凝固、邊緣金黃"
			return "步驟 5：蛋白凝固、蛋黃還是亮橘色時，按「起鍋」！"
		"steak":
			if S.heat < 4 and S.hot_time < 3.0: return "步驟 1：開「大火」預熱鍋子，把牛排表面封邊"
			if S.flips == 0:
				var a: float = S.side_a
				if a < 0.55: return "步驟 2：大火煎第一面，等底部出現金黃焦痕"
				return "步驟 3：第一面焦香了，按「翻面」！"
			if S.side_b < 0.55: return "步驟 4：繼續煎第二面，建立雙面梅納焦痕"
			if not S.butter: return "步驟 5：轉中小火，按「下奶油」加入奶油蒜頭"
			if S.core < 54.0: return "步驟 6：中小火，用奶油淋牛排，等中心到 55–60°C（五分熟）"
			if S.core <= 61.5: return "步驟 7：五分熟了！按「起鍋」靜置"
			return "中心溫度過高了，快起鍋！"
		"scramble":
			if S.heat == 0 and not S.food: return "步驟 1：按「開火」選中小火預熱"
			if not S.oil: return "步驟 2：按「倒油」，沒油會黏鍋"
			if not S.food:
				if pan < 110.0: return "步驟 3：等鍋溫上來再按「下蛋液」"
				return "步驟 3：按「下蛋液」"
			if S.set < 0.9:
				if S.since_stir > 3.5: return "步驟 4：該「翻炒」了！停手太久會焦底"
				return "步驟 4：中小火，每隔幾秒按「翻炒」推滑"
			return "步驟 5：蛋剛好柔滑凝固時，立刻按「起鍋」"
		"greens":
			if S.heat == 0: return "步驟 1：按「開火」選中火或大火"
			if not S.oil: return "步驟 2：按「倒油」，沒油蒜頭會焦鍋黏鍋！"
			if not S.garlic: return "步驟 3：油熱了，按「爆香蒜頭」"
			if not S.greens:
				if S.garlic_brown < 0.35: return "步驟 4：蒜頭爆香中，聞到香味再按「下青菜」"
				return "步驟 4：蒜頭香了，快按「下青菜」！別讓蒜頭焦掉"
			if S.green < 0.85:
				if S.since_stir > 3.5: return "步驟 5：按「翻炒收汁」！大火快炒保持翠綠"
				return "步驟 5：中大火快炒，記得翻炒，火太小會出水"
			return "步驟 6：收汁油亮時立刻按「起鍋」！"
		"chicken":
			if S.heat == 0 and not S.food: return "步驟 1：按「開火」選中小火，把油加熱到 160–170°C"
			if not S.food:
				if pan < 150.0: return "步驟 2：等油溫到 155°C 以上再按「下油鍋」"
				if pan > 185.0: return "油溫太高！轉小一點，不然會外焦內生"
				return "步驟 2：油溫剛好，按「下油鍋」放入雞腿"
			if S.core < 70.0:
				if pan > 190.0: return "油溫太高了！轉中小火，讓內部慢慢炸熟"
				if pan < 150.0 and S.heat > 0: return "油溫偏低，會吸油軟爛，轉中小火"
				if S.since_turn > 8.0: return "步驟 3：按「翻動雞腿」，讓它均勻上色"
				return "步驟 3：保持中小火（油溫 160–170°C）把內部炸熟"
			if S.crisp < 3.0:
				if pan < 180.0: return "步驟 4：內部熟了！轉「大火」拉高油溫到 185–195°C 搶酥"
				return "步驟 4：高溫搶酥逼油中，外皮金黃就起鍋"
			return "步驟 5：金黃酥脆！按「撈起瀝油」"
	return ""

# =====================================================================
# 主迴圈
# =====================================================================
func _process(dt: float) -> void:
	if OS.has_feature("web") and int(JavaScriptBridge.eval("var f=window.__chHiddenFlag||0;window.__chHiddenFlag=0;f", true)) == 1:
		# 手機切到其他 App／瀏覽器分頁時自動暫停
		if screen == "play" and not paused:
			paused = true
			_pause_audio(true)
		_sync_fs()
	t_anim += dt
	if paused and screen == "play":
		queue_redraw()
		return
	if screen == "play":
		_physics(dt)
	if screen == "play":
		var h := _tutorial_hint()
		golden_id = _golden(h)
		hint_text = h if mode == "tutorial" else ""
		_track_images(dt)
	if screen != last_screen:
		last_screen = screen
		screen_t = 0.0
	screen_t += dt
	if screen == "finale":
		Finale.update(self, dt)
	if screen == "result" and screen_t > 4.5 and Progress.finale_ready(save) and not bool(save.get("finale_seen", false)):
		start_finale()
	if screen == "title" and not notice_open and not pan_panel and not save_panel and screen_t > 0.6 and Notice.unseen(self):
		notice_open = true; notice_page = 0
		notice_auto = true
		notice_tab = "update"; notice_page = 0
		notice_t = t_anim
	if not extra_loaded and extra_state == "idle" and screen == "title":
		_load_extra()
	_update_particles(dt)
	for k in anim.keys():
		if anim[k] > 0.0:
			anim[k] = maxf(0.0, anim[k] - dt * (1.6 if k == "flip" else 2.2))
	if bubble_t > 0.0:
		bubble_t -= dt
		if bubble_t <= 0.0 and screen != "result":
			chef_mood = "normal"
	_update_loops(dt)
	_update_bgm(dt)
	V23.update(self, dt)
	V24.update(self, dt)
	V24.poll_share_state(self)
	_update_fx(dt)
	if extra_state == "retry":
		extra_retry_t -= dt
		if extra_retry_t <= 0.0:
			JavaScriptBridge.eval("window.__chExtra=null", true)
			extra_state = "idle"
			_load_extra()
	_poll_extra()
	queue_redraw()
	bg_layer.queue_redraw()
	glow_layer.queue_redraw()

func _golden(hint: String) -> String:
	if S.is_empty() or S.done:
		return ""
	if DishesNew.has(S.dish):
		return DishesNew.golden(S)
	if DishesPlus.has(S.dish):
		return DishesPlus.golden(S)
	if "再按" in hint or "每隔" in hint:
		return ""
	for a in _action_buttons():
		if a[3] and not a[0] in SETUP_ACTS and ("「%s」" % a[1]) in hint:
			return a[0]
	return ""

func _track_images(dt: float) -> void:
	# 食材狀態切換（不同貼圖組）時做 0.35 秒交叉淡化，避免硬切
	var imgs := _stage_images()
	var names := []
	_flat_names(imgs, names)
	var sig := ",".join(names)
	if sig != img_sig:
		var old_names := img_sig.split(",", false)
		var jump := true
		for n in names:
			if n in old_names:
				jump = false
		if jump and not img_last.is_empty() and not old_names.is_empty():
			img_prev = img_last
			img_fade = 0.0
		img_sig = sig
	img_last = imgs
	img_fade = minf(1.0, img_fade + dt / 0.35)

func _flat_names(a: Array, out: Array) -> void:
	if a.is_empty():
		return
	if a[0] is Array:
		_flat_names(a[0], out)
		_flat_names(a[1], out)
		return
	for i in range(2):
		if str(a[i]) != "" and not a[i] in out and (i == 0 or float(a[2]) > 0.02):
			out.append(a[i])

func start_finale() -> void:
	if OS.has_feature("web") and not extra_loaded:
		extra_wait = {"kind": "finale"}
		if extra_state != "loading" and extra_state != "gaveup":
			extra_tries = 0
			_load_extra()
		return
	screen = "finale"
	finale_t = 0.0
	S = {}
	pan_panel = false
	save["finale_seen"] = true
	_write_save()
	voice.stop()

func finale_say(key: String) -> void:
	var persona: String = save.get("persona", "toxic")
	if persona != "mute":
		play_voice(key)

func _ease_out_back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	var u := x - 1.0
	return 1.0 + c3 * u * u * u + c1 * u * u

func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _update_fx(dt: float) -> void:
	var heat_now := 0.0
	if screen == "play" and not S.is_empty():
		heat_now = float(S.heat)
	# 火焰強度與旋鈕：指數平滑趨近，切換火力不跳格
	var k := 1.0 - exp(-dt * 7.0)
	fx.flame = lerpf(float(fx.flame), heat_now, k)
	fx.knob = lerpf(float(fx.knob), heat_now, 1.0 - exp(-dt * 9.0))
	var oil_target := 0.0
	if screen == "play" and not S.is_empty() and S.get("oil", false):
		oil_target = 1.0
	if screen == "play" and not S.is_empty() and S.dish == "chicken":
		oil_target = 1.0
	fx.oil = move_toward(float(fx.oil), oil_target, dt * 0.9)
	if screen != "play":
		fx.oil = 0.0 if screen == "title" else fx.oil
	# 表情切換
	if chef_mood != fx.chef_cur:
		fx.chef_prev = fx.chef_cur
		fx.chef_cur = chef_mood
		fx.chef_mix = 0.0
	fx.chef_mix = minf(1.0, float(fx.chef_mix) + dt / 0.32)
	# 說話彈跳：配音播放中維持
	var talking: bool = voice != null and voice.playing
	fx.speak = move_toward(float(fx.speak), 1.0 if talking else 0.0, dt * (6.0 if talking else 2.5))
	fx.bubble_in = minf(1.0, float(fx.bubble_in) + dt / 0.38)
	fx.press_t = float(fx.press_t) + dt
	wipe_t += dt
	if screen == "result":
		fx.result_t = float(fx.result_t) + dt
	# 翻面落地回彈
	if anim.flip <= 0.0 and fx.land > 0.0:
		fx.land = maxf(0.0, float(fx.land) - dt * 3.0)

func _input(event: InputEvent) -> void:
	# 只處理滑鼠事件：觸控會由引擎自動模擬成滑鼠點擊（emulate_mouse_from_touch），
	# 若兩種都處理，手機上每點一下會觸發兩次（翻面翻回去、開關切兩次）
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			V23.pointer_move(self, event.position)
		if can_hover and event.button_mask == 0:
			hover_id = _button_at(event.position)
			if screen == "title" and hover_id.begins_with("dish"):
				var hi := int(hover_id.substr(4))
				if hi != sel:
					sel = hi
					play_sfx("click", 1.6, -12.0)
		return
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		held_id = ""
		V23.pointer_up(self, event.position)
		V24.check_swipe_down(self)
		return
	unlock_audio()
	V23.begin_dom(self)
	V23.pointer_down(self, event.position)
	if not v23.get("gest_down", false):
		v23["gest_dom"] = false
	var id := _button_at(event.position)
	if id == "":
		return
	held_id = id
	fx.press_id = id
	fx.press_t = 0.0
	get_viewport().set_input_as_handled()
	var starting: bool = screen != "play" and (id.begins_with("dish") or id == "go" or id == "retry" or id == "next")
	_press(id)
	if starting:
		wipe_t = 0.0
		play_sfx("coin_start", 1.0, -4.0)

func _button_at(pos: Vector2) -> String:
	# 轉成畫布座標
	var p: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * pos
	for i in range(buttons.size() - 1, -1, -1):
		var b: Dictionary = buttons[i]
		if b.enabled and (b.rect as Rect2).has_point(p):
			return b.id
	return ""

func _set_lang(l: String) -> void:
	lang = "en" if l == "en" else "zh"
	I18n.lang = lang
	save["lang"] = lang
	_write_save()

func _pause_audio(on: bool) -> void:
	voice.stream_paused = on
	for p in [sizzle, fryp, simmer, burnp]:
		if p:
			p.stream_paused = on

func _notification(what: int) -> void:
	# 手機切到其他 App／瀏覽器分頁時自動暫停
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		if screen == "play" and not paused:
			paused = true
			_pause_audio(true)
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_sync_fs()

func _sync_fs() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{FS.syncfs(false,function(){})}catch(e){}", true)

func _export_save() -> void:
	_write_save()
	var txt := JSON.stringify(save, "	")
	if OS.has_feature("web"):
		var js := "(function(t){try{var b=new Blob([t],{type:'application/json'});var a=document.createElement('a');a.href=URL.createObjectURL(b);a.download='chefs-heat-save.json';document.body.appendChild(a);a.click();setTimeout(function(){URL.revokeObjectURL(a.href);a.remove()},1500);return true}catch(e){return false}})(%s)" % JSON.stringify(txt)
		var ok = JavaScriptBridge.eval(js, true)
		save_msg = "已匯出 chefs-heat-save.json" if ok else "匯出失敗，請再試一次"
	else:
		var f := FileAccess.open("user://chefs-heat-save.json", FileAccess.WRITE)
		f.store_string(txt); f.close()
		save_msg = "已匯出到：" + ProjectSettings.globalize_path("user://chefs-heat-save.json")

func _pick_import() -> void:
	if OS.has_feature("web"):
		if _import_cb == null:
			_import_cb = JavaScriptBridge.create_callback(_on_import_text)
			JavaScriptBridge.get_interface("window").__chImport = _import_cb
		JavaScriptBridge.eval("(function(){var i=document.createElement('input');i.type='file';i.accept='.json,application/json';i.onchange=function(){var f=i.files[0];if(!f)return;var r=new FileReader();r.onload=function(){window.__chImport(String(r.result))};r.readAsText(f)};i.click()})()", true)
	else:
		if FileAccess.file_exists("user://chefs-heat-save.json"):
			_on_import_text([FileAccess.get_file_as_string("user://chefs-heat-save.json")])
		else:
			save_msg = "找不到匯入檔案"

func _on_import_text(args: Array) -> void:
	var txt := str(args[0]) if args.size() > 0 else ""
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY or not (d.has("best") or d.has("version")) or (d.has("best") and typeof(d["best"]) != TYPE_DICTIONARY):
		save_msg = "這個檔案不是《火候大師》的存檔，沒有匯入"
		return
	import_pending = d
	save_msg = ""

func _apply_import(d: Dictionary) -> void:
	for k in d.keys():
		save[k] = d[k]
	if not save.has("best") or typeof(save["best"]) != TYPE_DICTIONARY:
		save["best"] = {}
	Progress.migrate_v22(save)
	V24.migrate(save)
	if not bool(save.get("v23", false)):
		save["v23"] = true
	lang = "en" if str(save.get("lang", "zh")) == "en" else "zh"
	I18n.lang = lang
	mode = save.get("mode", "tutorial")
	save["audio_pref_v2"] = true
	_write_save()
	save_msg = "匯入完成！進度已更新"

func _load_extra() -> void:
	if not OS.has_feature("web"):
		extra_loaded = true
		return
	extra_state = "loading"
	extra_tries += 1
	JavaScriptBridge.eval("(function(){if(window.__chExtra)return;window.__chExtra='loading';fetch('extra.pck',{cache:'no-cache'}).then(function(r){if(!r.ok)throw new Error(r.status);return r.arrayBuffer()}).then(function(b){window.__chExtraData=new Uint8Array(b);window.__chExtra='ready'}).catch(function(e){window.__chExtra='fail:'+e})}())", true)

func _poll_extra() -> void:
	if extra_loaded or extra_state != "loading" or not OS.has_feature("web"):
		return
	var st := str(JavaScriptBridge.eval("window.__chExtra||''", true))
	if st == "ready":
		var data = JavaScriptBridge.eval("window.__chExtraData", true)
		var f := FileAccess.open("user://extra.pck", FileAccess.WRITE)
		f.store_buffer(data); f.close()
		if ProjectSettings.load_resource_pack("user://extra.pck", true):
			extra_loaded = true
			extra_state = "done"
			_reload_deferred_textures()
		else:
			extra_state = "fail"
	elif st.begins_with("fail"):
		extra_state = "fail"
	if extra_state == "fail":
		if extra_tries < 6:
			extra_state = "retry"
			extra_retry_t = 0.8 * extra_tries   # 失敗後稍等再重試，最多 6 次
		else:
			extra_state = "gaveup"
	if extra_loaded and not extra_wait.is_empty():
		var w := extra_wait
		extra_wait = {}
		if w["kind"] == "dish":
			start_dish(int(w["idx"]))
		else:
			start_finale()

func _press(id: String) -> void:
	if id != "mute" and id != "vol" and id != "music" and not id.begins_with("heat"):
		play_sfx("arcade", 1.0, -6.0)
	match id:
		"lid24":
			V24.use_lid(self)
		"share24":
			V24.share(self)
		"persona":
			var i := PERSONAS.find(save.get("persona", "toxic"))
			save["persona"] = PERSONAS[(i + 1) % PERSONAS.size()]
			if save["persona"] == "mute":
				voice.stop()
				bubble_text = ""
			_write_save()
		"mute":
			save["muted"] = not bool(save.get("muted", false))
			_apply_volume()
			_write_save()
		"music":
			save["music_off"] = not bool(save.get("music_off", false))
			_apply_volume()
			_write_save()
		"vol":
			var v := float(save.get("volume", 0.8))
			v = 0.8 if v < 0.2 else (0.45 if v > 0.6 else 0.0)
			save["volume"] = v
			_apply_volume()
			_write_save()
		"mode_tutorial":
			mode = "tutorial"; save["mode"] = mode; _write_save()
		"mode_battle":
			mode = "battle"; save["mode"] = mode; _write_save()
		"mode_timeattack":
			mode = "timeattack"; save["mode"] = mode; _write_save()
		"lang":
			_set_lang("en" if lang == "zh" else "zh")
		"lang_zh":
			_set_lang("zh")
		"lang_en":
			_set_lang("en")
		"notice_open":
			notice_open = true; notice_auto = false; notice_tab = "update"; notice_t = t_anim
		"notice_tab_update":
			notice_tab = "update"; notice_page = 0
		"notice_tab_notice":
			notice_tab = "notice"; notice_page = 0
		"extra_cancel":
			extra_wait = {}
		"extra_retry":
			extra_tries = 0
			extra_state = "idle"
			JavaScriptBridge.eval("window.__chExtra=null", true)
			_load_extra()
		"notice_prev":
			notice_page = maxi(notice_page - 1, 0)
		"notice_next":
			notice_page += 1
		"notice_close", "notice_block":
			if id == "notice_close":
				notice_open = false
				save["notice_seen"] = Notice.version(self)
				_write_save()
		"notice_block_unused":
			pass
		"pause":
			if screen == "play":
				paused = true
				_pause_audio(true)
		"pause_resume":
			paused = false
			_pause_audio(false)
		"pause_quit":
			confirm_quit = true
		"quit_yes":
			confirm_quit = false; paused = false; _pause_audio(false)
			screen = "title"; S = {}; voice.stop(); hover_id = ""; tab_t = t_anim
		"quit_no":
			confirm_quit = false
		"save_open":
			save_panel = true; save_msg = ""
		"save_close", "modal_block":
			if id == "save_close":
				save_panel = false
		"save_export":
			_export_save()
		"save_import":
			_pick_import()
		"import_yes":
			_apply_import(import_pending)
			import_pending = {}
		"import_no":
			import_pending = {}
			save_msg = "已取消匯入"
		"pans":
			pan_panel = true; panel_t = t_anim
		"pan_close":
			pan_panel = false
		"finale_replay":
			start_finale()
		"finale_skip":
			finale_t = Finale.total()
		"finale_done":
			screen = "title"; voice.stop(); tab_t = t_anim
		"back":
			if screen == "play":
				confirm_quit = true
				paused = true
				_pause_audio(true)
			else:
				screen = "title"; S = {}; voice.stop(); hover_id = ""; tab_t = t_anim
		"go":
			_press("dish%d" % sel)
		"retry":
			start_dish(dish_idx)
		"next":
			if Progress.finale_ready(save) and not bool(save.get("finale_seen", false)):
				start_finale()
				return
			var ni := (dish_idx + 1) % DISHES.size()
			if DISHES[ni].id == Progress.HIDDEN and not Progress.hidden_unlocked(save):
				ni = 0
			start_dish(ni)
		_:
			if id.begins_with("tab"):
				chapter = int(id.substr(3)); tab_t = t_anim
			elif id.begins_with("pan_"):
				var pid := id.substr(4)
				if Progress.pan_unlocked(save, pid):
					save["pan"] = pid
					_write_save()
					play_sfx("unlock", 1.0, -6.0)
			elif id.begins_with("dish"):
				sel = int(id.substr(4))
				if DISHES[sel].id == Progress.HIDDEN and not Progress.hidden_unlocked(save):
					return
				save["last_dish_id"] = DISHES[sel].id
				_write_save()
				start_dish(sel)
			elif screen == "play":
				act(id)

# =====================================================================
# 繪圖工具
# =====================================================================
func rr(rect: Rect2, col: Color, radius := 20.0, border := Color(0, 0, 0, 0), bw := 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.corner_detail = 10
	sb.anti_aliasing = true
	if bw > 0.0:
		sb.border_color = border
		sb.set_border_width_all(int(bw))
	draw_style_box(sb, rect)

func tr_(s: String) -> String:
	return I18n.t(s)

func txt(s: String, pos: Vector2, size: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0, ocol := Color(0, 0, 0, 0.85)) -> void:
	s = I18n.t(s)
	if width > 0.0 and lang == "en":
		var w0 := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		while w0 > width and size > 12:
			size -= 1
			w0 = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if outline > 0:
		draw_string_outline(font, pos, s, align, width, size, outline, ocol)
	draw_string(font, pos, s, align, width, size, col)

func txt_center(s: String, rect: Rect2, size: int, col: Color, outline := 0) -> void:
	var asc := font.get_ascent(size)
	var desc := font.get_descent(size)
	var y := rect.position.y + rect.size.y * 0.5 + (asc - desc) * 0.5
	txt(s, Vector2(rect.position.x, y), size, col, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER, outline)

const KEEP_WORDS := ["焦脆", "上色", "油泡", "蒸氣", "黑煙", "淋油", "壓煎", "的話", "黑炭", "火太", "太小", "快炒", "翻炒", "收汁", "起鍋", "下鍋", "爆香", "蒜頭", "青菜", "中火", "大火", "小火", "中小", "鍋溫", "預熱", "翻面", "奶油", "鮭魚", "牛排", "鍋貼", "雞腿", "豬五", "五花", "冰花", "荷包", "包蛋", "炒蛋", "油溫", "熟度", "火候", "時間", "記得", "不要", "可以", "已經", "還沒", "一下", "剛剛", "剛好", "漂亮", "完美", "美味", "香氣", "焦黑", "出水", "軟爛", "黏鍋", "蛋黃", "蛋白"]

# Notice word list: keep each word on one line (longest match first)
const NOTICE_WORDS := ["公告欄", "更新內容", "中英文", "匯出／匯入", "公告", "進度", "按鈕", "配音", "匯出", "匯入", "存檔", "選單", "裝置", "更新", "內容",
	"手機", "字體", "載入", "切換", "暫停", "確認", "溫柔", "師父", "英文", "自動", "跳出", "關閉", "玩家", "提醒", "新增", "菜色", "難度",
	"重排", "標示", "保留", "修正", "缺字", "改善", "直式", "讀取", "畫面", "食物", "加熱", "上色", "焦脆", "油泡", "蒸氣", "黑煙",
	"翻面", "淋油", "翻炒", "壓煎", "手勢", "滋滋聲", "火候", "警示聲", "燒焦", "換成", "可見", "備份", "轉移",
	"新裝置", "不再", "點選", "豆腐", "蔥油餅", "排骨", "烤布蕾", "糖醋", "焦糖", "全部", "舊存檔", "星級",
	"解鎖", "鍋具", "養鍋", "結局", "動畫", "限時", "放大", "加快", "補齊",
	"大廚", "皺眉", "搖頭", "鼓掌", "擺盤", "分享", "成果圖", "客人", "點單", "達成", "小費", "後段", "章節", "油爆", "起火", "鍋蓋", "關火", "處理",
	"實戰", "就有", "寫實", "仍可用", "可用", "變大", "快燒焦", "道菜", "香煎", "街機版", "挑戰", "黑鐵鍋", "小提醒", "想再看", "再到", "選單", "裝置", "依難度"]

func _notice_tokens(para: String) -> Array:
	var words := NOTICE_WORDS.duplicate()
	words.sort_custom(func(a, b): return str(a).length() > str(b).length())
	var out := []
	var i := 0
	while i < para.length():
		var hit := ""
		for w in words:
			var ws := str(w)
			if ws.length() > hit.length() and para.substr(i, ws.length()) == ws:
				hit = ws
		if hit == "":
			hit = para.substr(i, 1)
		# Keep runs of English letters and digits together
		if hit.length() == 1 and _is_latin(hit):
			var j := i + 1
			while j < para.length() and _is_latin(para.substr(j, 1)):
				j += 1
			hit = para.substr(i, j - i)
		i += hit.length()
		# 標點不落在行首：併入前一個詞；開引號併入後一個詞
		if not out.is_empty() and hit.length() == 1 and "，。！？；：、）」』…％".contains(hit):
			out[-1] = str(out[-1]) + hit
			continue
		if not out.is_empty() and "（「『".contains(str(out[-1]).substr(str(out[-1]).length() - 1)):
			out[-1] = str(out[-1]) + hit
			continue
		out.append(hit)
	return out

func wrap_lines(s: String, size: int, width: float, words := false) -> Array:
	# 以「詞塊」換行：數字／英文／°C 不拆開，標點不落在行首
	var out := []
	s = I18n.t(s)
	for para in s.split("\n"):
		var tokens := []
		if words:
			tokens = _notice_tokens(para)
		for ch in para:
			if words:
				break
			if tokens.is_empty():
				tokens.append(ch)
				continue
			var last: String = tokens[-1]
			var tail := last.substr(last.length() - 1)
			if "，。！？；：、）」』…％".contains(ch) or "（「『".contains(tail) or (_is_latin(ch) and _is_latin(tail)):
				tokens[-1] = last + ch
			else:
				tokens.append(ch)
		# 常見詞不拆開：把相鄰字合成一個詞塊
		var glued := []
		for tk in tokens:
			if not glued.is_empty():
				var pv: String = glued[-1]
				var pair := pv.substr(pv.length() - 1) + str(tk).substr(0, 1)
				if KEEP_WORDS.has(pair):
					glued[-1] = pv + str(tk)
					continue
			glued.append(tk)
		tokens = glued
		var cur := ""
		for tk in tokens:
			var test: String = cur + str(tk)
			if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and cur != "":
				# 盡量在標點後斷行，避免把詞句拆開
				var cut := -1
				for j in range(cur.length() - 1, 0, -1):
					if "，。！？；：、".contains(cur[j]):
						cut = j + 1
						break
				if cut > 0 and font.get_string_size(cur.substr(0, cut), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x >= width * 0.25 and font.get_string_size(cur.substr(cut) + str(tk), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
					out.append(cur.substr(0, cut))
					cur = cur.substr(cut) + str(tk)
				else:
					out.append(cur)
					cur = str(tk).strip_edges(true, false)
			else:
				cur = test
		out.append(cur)
	# 避免最後一行只剩一兩個字（例如「炭！」單獨一行）; notice wraps by word, so no single characters are moved
	if out.size() >= 2 and not words:
		var last: String = out[-1]
		var prev: String = out[-2]
		if last.length() <= 2 and prev.length() >= 4 and not "，。！？；：、".contains(prev[prev.length() - 1]):
			var mv := 3 - last.length()
			var cand_prev := prev.substr(0, prev.length() - mv)
			var cand_last := prev.substr(prev.length() - mv) + last
			if font.get_string_size(cand_last, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
				out[-2] = cand_prev
				out[-1] = cand_last
	return out

func _is_latin(c: String) -> bool:
	return c.unicode_at(0) < 128 and c != " " or c == "°" or c == "–"

func draw_tex_fit(t: Texture2D, rect: Rect2, modulate := Color.WHITE) -> Rect2:
	if t == null:
		return rect
	var ts := t.get_size()
	var sc: float = minf(rect.size.x / ts.x, rect.size.y / ts.y)
	var sz := ts * sc
	var p := rect.position + (rect.size - sz) * 0.5
	var r := Rect2(p, sz)
	draw_texture_rect(t, r, false, modulate)
	return r

func draw_bg(name: String) -> void:
	var t: Texture2D = tex[name]
	var ts := t.get_size()
	var sc: float = maxf(VS.x / ts.x, VS.y / ts.y)
	var sz := ts * sc
	var p := (VS - sz) * 0.5
	draw_texture_rect(t, Rect2(p, sz), false)

var _poly_index_cache := {}

# Convex shapes and simple polygons: fixed triangles, no runtime triangulation.
func draw_poly(pts: PackedVector2Array, cols: PackedColorArray, uvs := PackedVector2Array(), texture: Texture2D = null) -> void:
	var n := pts.size()
	if n < 3:
		return
	for v in pts:
		if not v.is_finite():
			return
	if not _poly_index_cache.has(n):
		var idx := PackedInt32Array()
		for i in range(1, n - 1):
			idx.append_array(PackedInt32Array([0, i, i + 1]))
		_poly_index_cache[n] = idx
	var cc := cols
	if cc.size() == 1:
		cc = _poly_color(cols[0], n)
	var trid := RID()
	if texture != null:
		trid = texture.get_rid()
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _poly_index_cache[n], pts, cc, uvs, PackedInt32Array(), PackedFloat32Array(), trid)

func _poly_color(col: Color, n: int) -> PackedColorArray:
	var cc := PackedColorArray()
	cc.resize(n)
	cc.fill(col)
	return cc

func draw_cpoly(pts: PackedVector2Array, col: Color) -> void:
	draw_poly(pts, _poly_color(col, pts.size()))

# Stars and radial shapes: fan from the center.
func draw_radial(c: Vector2, pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3 or not c.is_finite():
		return
	for v in pts:
		if not v.is_finite():
			return
	var key := -n
	if not _poly_index_cache.has(key):
		var idx := PackedInt32Array()
		for i in range(n):
			idx.append_array(PackedInt32Array([n, i, (i + 1) % n]))
		_poly_index_cache[key] = idx
	var all := pts.duplicate()
	all.append(c)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _poly_index_cache[key], all, _poly_color(col, n + 1))

func star(c: Vector2, r: float, col: Color) -> void:
	if r <= 0.0:
		return
	var pts := PackedVector2Array()
	for i in range(10):
		var ang := -PI / 2 + i * PI / 5
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_radial(c, pts, col)

# =====================================================================
# 繪製
# =====================================================================
func _draw() -> void:
	buttons.clear()
	ui.clear()
	var cam := V23.camera_offset(self) if screen == "play" else Vector2.ZERO
	if screen != "play":
		V23.hide_overlays(self)
	draw_set_transform(cam, 0.0, Vector2.ONE)
	match screen:
		"title": _draw_title()
		"play": _draw_play()
		"result": _draw_result()
		"finale": Finale.draw(self)
	if screen == "play" and paused:
		Notice.draw_pause(self)
		if confirm_quit:
			Notice.draw_confirm(self, "要離開這一局嗎？", "quit_yes", "離開", "quit_no", "繼續遊戲")
	if screen == "play" and confirm_quit and not paused:
		Notice.draw_confirm(self, "要離開這一局嗎？", "quit_yes", "離開", "quit_no", "繼續遊戲")
	if screen == "title" and save_panel:
		if import_pending.is_empty():
			Notice.draw_save(self)
		else:
			Notice.draw_confirm(self, "匯入會覆蓋目前的進度，確定嗎？", "import_yes", "覆蓋匯入", "import_no", "取消")
	if screen == "title" and notice_open:
		Notice.draw_board(self)
	if not extra_wait.is_empty():
		Notice.draw_extra_wait(self)
	if screen_t < 0.3 and screen != "play":
		draw_rect(Rect2(Vector2.ZERO, VS), Color(0.02, 0.01, 0.0, 1.0 - screen_t / 0.3))
	_draw_wipe()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

const BTN_ICONS := {
	"garlic_new": "ic_garlic", "shrimp_in": "ic_shrimp_in", "butter_toss": "ic_butter_toss", "thigh_in": "ic_thigh_in", "teriyaki": "ic_teriyaki",
	"ginger": "ic_ginger_sesame", "chicken_pieces": "ic_chicken_pieces", "three_cup": "ic_three_cup", "basil": "ic_basil", "pork_in": "ic_pork_in", "herbs": "ic_herbs",
	"oil": "icon_oil", "egg_in": "icon_egg", "scramble_in": "icon_egg", "flip": "ic_flip", "stir": "ic_stir",
	"turn": "ic_fryer", "butter": "icon_butter", "garlic": "icon_garlic", "greens_in": "icon_greens",
	"chicken_in": "icon_chicken", "serve": "ic_serve", "retry": "icon_flame", "next": "ic_serve",
	"salmon_in": "ic_salmon_in", "baste": "ic_baste", "gyoza_in": "ic_gyoza_in", "water": "ic_water_lid", "uncover": "ic_uncover",
}
# 操作鍵按鈕帽顏色（亮面壓克力）
const CAP_COLORS := {
	"oil": Color("e8382c"), "egg_in": Color("ffb411"), "scramble_in": Color("ffb411"), "flip": Color("22b04a"),
	"stir": Color("22b04a"), "turn": Color("22b04a"), "butter": Color("2a7fe0"), "garlic": Color("e8382c"),
	"greens_in": Color("ffb411"), "chicken_in": Color("e8382c"), "serve": Color("f26a12"),
	"salmon_in": Color("ffb411"), "baste": Color("2a7fe0"), "gyoza_in": Color("ffb411"), "water": Color("2a7fe0"), "uncover": Color("22b04a"),
}

# =====================================================================
# 街機 UI：實體按鈕、招牌、主選單、爐台操作台
# =====================================================================
func _setup_skins() -> void:
	for n in ["btn_rect_bezel", "btn_rect_cap", "btn_rect_gloss"]:
		sbx[n] = _sb9(tex[n], 64.0)
	sbx["panel"] = _sb9(tex["panel_steel9"], 48.0)

func _sb9(t: Texture2D, m: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.set_texture_margin_all(m)
	return sb

# 九宮格貼圖按比例縮放（圓角與邊框不變形）
func _skin(n: String, r: Rect2, mod := Color.WHITE) -> void:
	var sc := minf(r.size.y / 160.0, r.size.x / 150.0)
	var sb: StyleBoxTexture = sbx[n]
	sb.modulate_color = mod
	draw_set_transform(r.position, 0.0, Vector2(sc, sc))
	draw_style_box(sb, Rect2(Vector2.ZERO, r.size / sc))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _steel(r: Rect2, shade_ := 1.0, sc := 0.6) -> void:
	var sb: StyleBoxTexture = sbx["panel"]
	sb.modulate_color = Color(shade_, shade_, shade_, 1.0)
	draw_set_transform(r.position, 0.0, Vector2(sc, sc))
	draw_style_box(sb, Rect2(Vector2.ZERO, r.size / sc))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _is_down(id: String) -> bool:
	return held_id == id or (fx.press_id == id and float(fx.press_t) < 0.14)

func _glow(r: Rect2, col: Color, a: float) -> void:
	draw_texture_rect(tex["fx_glow"], r, false, Color(col.r, col.g, col.b, a))

func _press_ring(id: String, r: Rect2, col: Color, radius: float) -> void:
	if fx.press_id != id or float(fx.press_t) > 0.42:
		return
	var p: float = float(fx.press_t) / 0.42
	var c := col.lightened(0.45)
	c.a = 1.0 - p
	rr(r.grow(2.0 + p * 14.0), Color(0, 0, 0, 0), radius + p * 14.0, c, 5.0 * (1.0 - p) + 1.0)

func _fit(label: String, fs: int, width: float, min_fs := 18) -> int:
	while fs > min_fs and _tw(label, fs) > width:
		fs -= 1
	return fs

# 矩形街機按鍵：金屬外框＋凸起壓克力帽＋高光；按下時帽面下沉
func _arc_face(id: String, rect: Rect2, col: Color, enabled := true, lit := false) -> Rect2:
	var depth := clampf(rect.size.y * 0.09, 5.0, 9.0)
	var down := enabled and _is_down(id)
	var hov := enabled and hover_id == id
	if lit:
		_glow(rect.grow_individual(rect.size.x * 0.22, rect.size.y * 0.45, rect.size.x * 0.22, rect.size.y * 0.45), col.lightened(0.25), 0.75 + 0.2 * sin(t_anim * 5.0))
	elif hov or down:
		_glow(rect.grow(rect.size.y * 0.35), col.lightened(0.4), 0.7)
	rr(Rect2(rect.position + Vector2(0, depth), rect.size), Color(0, 0, 0, 0.45), rect.size.y * 0.3)
	_skin("btn_rect_bezel", rect)
	var c := col
	if not enabled:
		c = Color(col.get_luminance(), col.get_luminance(), col.get_luminance()).lerp(col, 0.25).darkened(0.55)
	elif hov:
		c = col.lightened(0.14)
	var off := Vector2(0, depth * 0.45 if down or not enabled else -depth * 0.55)
	_skin("btn_rect_cap", Rect2(rect.position + Vector2(0, depth * 0.45), rect.size), c.darkened(0.55))
	_skin("btn_rect_cap", Rect2(rect.position + off, rect.size), c)
	_skin("btn_rect_gloss", Rect2(rect.position + off, rect.size), Color(1, 1, 1, 1.0 if enabled else 0.22))
	_press_ring(id, rect, col, rect.size.y * 0.3)
	var inset := 13.0 * rect.size.y / 160.0
	return Rect2(rect.position + off, rect.size).grow(-inset)

func _btn(id: String, rect: Rect2, label: String, col: Color, fs: int, enabled := true, lit := false) -> void:
	buttons.append({"rect": rect, "id": id, "enabled": enabled})
	ui["btn_" + id] = rect
	var face := _arc_face(id, rect, col, enabled, lit)
	var tc := Color.WHITE if enabled else Color(1, 1, 1, 0.55)
	var icon_name: String = BTN_ICONS.get(id, "")
	if icon_name != "":
		var isz := face.size.y * 0.8
		var f := _fit(label, fs, face.size.x - isz - 14.0, 22)
		var w := _tw(label, f)
		var gx := face.get_center().x - (isz + 8.0 + w) * 0.5
		draw_texture_rect(tex[icon_name], Rect2(gx, face.get_center().y - isz * 0.5, isz, isz), false)
		txt_center(label, Rect2(gx + isz + 8.0, face.position.y, w + 4.0, face.size.y), f, tc, 8)
	else:
		var f2 := _fit(label, fs, face.size.x - 8.0, 26 if layout_kind == "port" else 18)
		txt_center(label, face, f2, tc, 7)

# 圓形 Sanwa 式街機鍵：圖示在按鈕帽上，名稱在下方銘牌
# 銘牌文字排版：寬度上限＝格寬-8（相鄰銘牌至少 8px）；先單行縮字，仍放不下就折兩行
var cap_info: Array = []

func _cap_lines(label: String, fs: int, maxw: float) -> Dictionary:
	var t := I18n.t(label)
	var room := maxw - 10.0
	var one := _fit(t, fs, room, 26 if layout_kind == "port" else 20)
	if _tw(t, one) <= room:
		return {"lines": [t], "fs": one}
	var best: Array = []
	if t.contains(" ") or t.contains("+"):
		for i in range(1, t.length()):
			if t[i] != " " and t[i - 1] != "+":
				continue
			var cand := [t.substr(0, i).strip_edges(), t.substr(i).strip_edges()]
			if best.is_empty() or maxf(_tw(cand[0], fs), _tw(cand[1], fs)) < maxf(_tw(best[0], fs), _tw(best[1], fs)):
				best = cand
	elif lang == "zh" and t.length() >= 4:
		var half := int(ceil(t.length() / 2.0))
		best = [t.substr(0, half), t.substr(half)]
	if best.is_empty():
		best = [t]
	var f := fs - 4
	if layout_kind == "port":
		f = maxi(f, 26)   # 手機兩行銘牌也維持大字（Fold 外螢幕 ≥ 16 CSS px）
	else:
		f = mini(f, 21)
	for ln in best:
		f = mini(f, _fit(ln, fs, room, 26 if layout_kind == "port" else 14))
	return {"lines": best, "fs": f}

func _round_btn(id: String, c: Vector2, dia: float, hit: Rect2, label: String, fs: int, col: Color, enabled: bool, side := false, side_caption := -1.0) -> void:
	buttons.append({"rect": hit, "id": id, "enabled": enabled})
	ui["btn_" + id] = hit
	var depth := clampf(dia * 0.075, 5.0, 9.0)
	var down := enabled and _is_down(id)
	var hov := enabled and hover_id == id
	var r := Rect2(c - Vector2(dia, dia) * 0.5, Vector2(dia, dia))
	if hov or down:
		_glow(r.grow(dia * 0.34), col.lightened(0.4), 0.85)
	elif enabled:
		_glow(r.grow(dia * 0.2), col, 0.30 + 0.12 * sin(t_anim * 3.0 + c.x * 0.02))
	draw_circle(c + Vector2(0, depth * 1.1), dia * 0.5, Color(0, 0, 0, 0.45))
	draw_texture_rect(tex["btn_round_bezel"], r, false)
	var cc := col
	if not enabled:
		cc = Color(0.30, 0.28, 0.27).lerp(col, 0.18)
	elif hov:
		cc = col.lightened(0.12)
	var off := Vector2(0, depth * 0.45 if down or not enabled else -depth * 0.55)
	draw_texture_rect(tex["btn_round_cap"], Rect2(r.position + Vector2(0, depth * 0.5), r.size), false, cc.darkened(0.55))
	draw_texture_rect(tex["btn_round_cap"], Rect2(r.position + off, r.size), false, cc)
	var icon_name: String = BTN_ICONS.get(id, "")
	if id == "flip" and not S.is_empty() and S.dish == "salmon":
		icon_name = "ic_salmon_flip"
	if icon_name != "":
		var isz := dia * 0.68
		var ir := Rect2(c + off - Vector2(isz, isz) * 0.5, Vector2(isz, isz))
		draw_texture_rect(tex[icon_name], Rect2(ir.position + Vector2(0, 3), ir.size), false, Color(0, 0, 0, 0.35))
		draw_texture_rect(tex[icon_name], ir, false, Color.WHITE if enabled else Color(0.68, 0.64, 0.6, 0.85))
	draw_texture_rect(tex["btn_round_gloss"], Rect2(r.position + off, r.size), false, Color(1, 1, 1, 0.75 if enabled else 0.2))
	_press_ring(id, r, col, dia * 0.5)
	# 銘牌
	var caption_w := hit.size.x - 8.0
	if side:
		caption_w = hit.end.x - (c.x + dia * 0.5) - 8.0
		if side_caption > 0.0:
			caption_w = minf(caption_w, side_caption)
	var cl := _cap_lines(label, fs, caption_w)
	var lines: Array = cl.lines
	var f: int = cl.fs
	if side:
		var css_k := _css_size().x / maxf(VS.x, 1.0)
		var min_side := mini(f, maxi(16, int(ceil(16.5 / maxf(css_k, 0.01)))))
		while f > min_side:
			var widest := 0.0
			for ln in lines:
				widest = maxf(widest, _tw(str(ln), f))
			if widest <= caption_w - 10.0:
				break
			f -= 1
	var tw := 0.0
	for ln in lines:
		tw = maxf(tw, _tw(ln, f))
	var pw := minf(tw + 16.0, caption_w)
	var lh := f * 1.18
	var ph := lh * lines.size() + f * 0.10
	var plate := Rect2(c.x - pw * 0.5, hit.end.y - ph - 2.0, pw, ph)
	if side:
		plate = Rect2(c.x + dia * 0.5 + 4.0, hit.get_center().y - ph * 0.5, pw, ph)
	ui["cap_" + id] = plate
	cap_info.append({"id": id, "x": plate.position.x, "y": plate.position.y, "w": plate.size.x, "h": plate.size.y, "tw": tw, "fs": f, "lines": lines, "bx": c.x - dia * 0.5, "by": c.y - dia * 0.5})
	rr(plate, Color(0.05, 0.03, 0.02, 0.92), 8, col if enabled else Color(0.35, 0.33, 0.3), 2)
	for i in range(lines.size()):
		txt_center(lines[i], Rect2(plate.position.x, plate.position.y + f * 0.05 + lh * i, plate.size.x, lh), f, Color.WHITE if enabled else Color(0.93, 0.91, 0.86), 4)

# ---------- 爐台操作台 ----------
func _console_metrics(n_acts := 0) -> Dictionary:
	var H := VS.y
	if layout_kind == "land":
		var h := clampf(H * 0.205, 134.0, 168.0)
		return {"two": false, "h": h, "act_h": h, "heat_h": h}
	var compact := H < 1000.0
	var act_h := 122.0 if compact else 142.0
	var heat_h := 118.0 if compact else 138.0
	if layout_kind == "square":
		act_h = 152.0
		heat_h = 124.0
	elif layout_kind == "port":
		act_h = maxf(act_h, 176.0)   # 手機銘牌大字（含兩行）
		heat_h = maxf(heat_h, 150.0)
		if n_acts >= 4:
			# 手機動作鍵 4 個以上：排成兩列，每顆變寬，銘牌可用大字不必縮小
			act_h = 300.0
			if H < 1050.0:
				# Short portrait screens: leave more room for the pan and gauge
				act_h = 180.0
				heat_h = 116.0
			return {"two": true, "h": act_h + heat_h, "act_h": act_h, "heat_h": heat_h, "rows": 2}
	return {"two": true, "h": act_h + heat_h, "act_h": act_h, "heat_h": heat_h}

func _draw_console(acts: Array, cm: Dictionary) -> void:
	var W := VS.x
	var top: float = VS.y - cm.h
	var base_r := Rect2(-6, top, W + 12, cm.h + 8)
	_steel(base_r, 0.92, 0.7)
	draw_rect(Rect2(0, top, W, 5), Color("c8231a"))
	draw_rect(Rect2(0, top + 5, W, 2), Color("ffd66e"))
	var act_r: Rect2
	var heat_r: Rect2
	if cm.two:
		act_r = Rect2(0, top + 7, W, cm.act_h - 7)
		heat_r = Rect2(0, top + cm.act_h, W, cm.heat_h)
	else:
		var heat_w := clampf(W * 0.50, 540.0, 660.0)
		act_r = Rect2(0, top + 7, W - heat_w, cm.h - 7)
		heat_r = Rect2(W - heat_w, top + 7, heat_w, cm.h - 7)
	ui["console"] = Rect2(0, top, W, cm.h)
	var n := acts.size()
	cap_info.clear()
	if int(cm.get("rows", 1)) == 2 and n >= 4:
		var lfs2 := 36
		var top_n := int(ceil(n / 2.0))
		var rows := [acts.slice(0, top_n), acts.slice(top_n)]
		var rh := act_r.size.y / 2.0
		for ri in range(2):
			var row: Array = rows[ri]
			var m := row.size()
			var slot2 := (act_r.size.x - 8.0) / m
			var dia2 := clampf(minf(slot2 - 30.0, rh - 50.0), 48.0, 92.0)
			var x2 := act_r.position.x + (act_r.size.x - slot2 * m) * 0.5
			var ry := act_r.position.y + ri * rh
			# Give longer labels more room on short portrait screens
			var row_slots: Array = []
			for _a in row:
				row_slots.append(slot2)
			if VS.y < 1050.0:
				var icon_w := minf(54.0, rh - 16.0)
				var equal_cap := slot2 - 2.0 - icon_w - 16.0
				var needs: Array = []
				var sum_need := 0.0
				var redistribute := false
				for aa in row:
					var at := I18n.t(str(aa[1]))
					var need_text := _tw(at, 30)
					if need_text > equal_cap - 16.0:
						redistribute = true
						var parts := _cap_lines(str(aa[1]), 32, equal_cap)
						need_text = 0.0
						for part in parts.lines:
							need_text = maxf(need_text, _tw(str(part), 30))
					var need := need_text + 16.0 + icon_w + 18.0
					needs.append(need)
					sum_need += need
				if redistribute:
					var total_w := slot2 * m
					for j in range(m):
						if sum_need <= total_w:
							row_slots[j] = float(needs[j]) + (total_w - sum_need) / m
						else:
							row_slots[j] = total_w * float(needs[j]) / sum_need
			var ai := 0
			for a in row:
				var cur_slot: float = row_slots[ai]
				ai += 1
				var hit2 := Rect2(x2 + 1.0, ry + 1.0, cur_slot - 2.0, rh - 2.0)
				var cy2 := hit2.position.y + 4.0 + dia2 * 0.5
				if VS.y < 1050.0:
					var sd := minf(54.0, rh - 16.0)
					var avail_label := hit2.size.x - sd - 16.0
					var scapt := _cap_lines(a[1], 32, avail_label)
					var sw := 0.0
					for sl in scapt.lines:
						sw = maxf(sw, _tw(str(sl), int(scapt.fs)))
					sw = minf(sw + 16.0, avail_label)
					var sx := hit2.get_center().x - (sd + 4.0 + sw) * 0.5
					_round_btn(a[0], Vector2(sx + sd * 0.5, hit2.get_center().y), sd, hit2, a[1], 32, CAP_COLORS.get(a[0], a[2]), a[3], true, avail_label)
				else:
					_round_btn(a[0], Vector2(x2 + slot2 * 0.5, cy2), dia2, hit2, a[1], lfs2, CAP_COLORS.get(a[0], a[2]), a[3])
				x2 += cur_slot
		_heat_panel(heat_r)
		return
	var slot := (act_r.size.x - 8.0) / n
	var lfs := (36 if layout_kind == "port" else 26) if VS.y >= 700.0 else 24
	var dia := clampf(minf(slot - 6.0, act_r.size.y - lfs * 1.28 - 8.0), 56.0, 112.0)
	var two := false
	for a in acts:
		if _cap_lines(a[1], lfs, minf(slot, dia + 80.0) - 10.0).lines.size() > 1:
			two = true
	if two:   # 有兩行銘牌時圓鍵略縮，圖示不被蓋住
		dia = clampf(minf(dia, act_r.size.y - 61.0), 56.0, 112.0)
	slot = minf(slot, dia + 80.0)
	var x := act_r.position.x + (act_r.size.x - slot * n) * 0.5
	for a in acts:
		var hit := Rect2(x + 1.0, act_r.position.y + 1.0, slot - 2.0, act_r.size.y - 3.0)
		var cy := hit.position.y + 5.0 + dia * 0.5
		_round_btn(a[0], Vector2(x + slot * 0.5, cy), dia, hit, a[1], lfs, CAP_COLORS.get(a[0], a[2]), a[3])
		x += slot
	_heat_panel(heat_r)

func _heat_panel(r: Rect2) -> void:
	var box := Rect2(r.position.x + 6, r.position.y + 3, r.size.x - 12, r.size.y - 9)
	rr(box, Color(0.04, 0.03, 0.03, 0.88), 18, Color("a9a39a"), 3)
	rr(box.grow(-4), Color(0, 0, 0, 0), 14, Color(0, 0, 0, 0.8), 3)
	var head := clampf(box.size.y * 0.21, 24.0, 30.0)
	var hfs := int(head * 0.82)
	var h: int = S.heat
	txt_center("瓦斯火力", Rect2(box.position.x + 10, box.position.y + 3, _tw("瓦斯火力", hfs) + 6, head), hfs, Color("ffd66e"), 4)
	# 火力刻度光條
	var bx := box.position.x + _tw("瓦斯火力", hfs) + 28.0
	var bw := box.end.x - 14.0 - bx
	var seg := bw / 4.0
	for i in range(4):
		var on := h > i
		var sr := Rect2(bx + seg * i + 2.0, box.position.y + head * 0.34 + 3.0, seg - 4.0, head * 0.40)
		var col: Color = HEAT_COLORS[i + 1]
		if on:
			_glow(sr.grow(7), col, 0.8)
		rr(sr, col if on else Color(0.20, 0.18, 0.17), sr.size.y * 0.5)
	var gap := 6.0
	var kw := (box.size.x - 14.0 - gap * 4) / 5.0
	var ky := box.position.y + head + 10.0
	var kh := box.end.y - ky - 8.0
	for i in range(5):
		_heat_key(i, Rect2(box.position.x + 7.0 + i * (kw + gap), ky, kw, kh))

func _heat_key(h: int, r: Rect2) -> void:
	var id := "heat%d" % h
	buttons.append({"rect": r, "id": id, "enabled": true})
	ui["btn_" + id] = r
	var lit: bool = int(S.heat) == h
	var base: Color = HEAT_COLORS[h]
	if h == 0:
		base = Color("c9c9d2")
	var col := base.lightened(0.08) if lit else base.darkened(0.58)
	var face := _arc_face(id, r, col, true, lit)
	if lit:
		rr(r.grow(2), Color(0, 0, 0, 0), r.size.y * 0.28, Color(1.0, 0.96, 0.62, 0.75 + 0.25 * sin(t_anim * 5.0)), 4)
	var nfs := int(clampf(face.size.y * 0.40, 22.0, 30.0))
	nfs = _fit(HEAT_NAMES[h], nfs, face.size.x - 4.0, 20)
	var icon_h := face.size.y - nfs * 1.2
	var icy := face.position.y + icon_h * 0.5 + 2.0
	if h == 0:
		var rad := minf(icon_h * 0.30, 11.0)
		var cc := Vector2(face.get_center().x, icy + 1.0)
		var ic := Color.WHITE if lit else Color(0.85, 0.85, 0.88)
		draw_arc(cc, rad, -PI * 0.5 + 0.65, PI * 1.5 - 0.65, 24, ic, 3.5, true)
		draw_line(cc + Vector2(0, -rad - 3.0), cc + Vector2(0, -rad * 0.15), ic, 3.5, true)
	else:
		var fw := minf(minf(face.size.x / (h + 0.3), icon_h * 1.05), 34.0)
		var sx := face.get_center().x - fw * h * 0.5
		for i in range(h):
			var fl := 1.0 + (0.07 * sin(t_anim * 11.0 + i * 1.7) if lit else 0.0)
			var fr := Rect2(sx + fw * i, icy - fw * fl * 0.5, fw, fw * fl)
			draw_texture_rect(tex["flame_ico"], fr, false, Color.WHITE if lit else Color(0.82, 0.86, 0.95, 0.85))
	txt_center(HEAT_NAMES[h], Rect2(face.position.x, face.end.y - nfs * 1.25, face.size.x, nfs * 1.2), nfs, Color.WHITE, 7)

# ---------- 招牌與指令看板 ----------
func _slant(r: Rect2, sk: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(sk, 0), Vector2(r.end.x + sk * 0.0, r.position.y), r.end - Vector2(sk, 0), Vector2(r.position.x, r.end.y)])

func _closed(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q

func _plate(r: Rect2, col: Color, sk := 16.0) -> void:
	var p := _slant(r, sk)
	var sh := PackedVector2Array()
	for v in p:
		sh.append(v + Vector2(3, 6))
	draw_cpoly(sh, Color(0, 0, 0, 0.5))
	draw_cpoly(p, col)
	draw_cpoly(PackedVector2Array([p[0], p[1], p[1].lerp(p[2], 0.42), p[0].lerp(p[3], 0.42)]), Color(1, 1, 1, 0.14))
	draw_polyline(_closed(p), Color("ffd66e"), 3.0, true)

# 直向手機標題：完整顯示菜名與模式，字級不低於 26；行數增加時加大標題區。
var title_qa := {}
var stage_full_w := 0.0
var pan_qa := {}
var gauge_qa := {}
var bubble_qa := {}

func _title_widest(lines: Array, fs: int) -> float:
	var w := 0.0
	for ln in lines:
		w = maxf(w, _tw(str(ln), fs))
	return w

func _title_breaks(t: String) -> Array:
	var out: Array = []
	var words := t.contains(" ")
	for i in range(1, t.length()):
		if t[i] == "・":
			out.append(i)
		elif words:
			if t[i] == " ":
				out.append(i)
		elif not (t[i - 1] == "・"):
			out.append(i)
	return out

func _title_clean(t: String, lang_en: bool) -> String:
	t = t.strip_edges()
	if t.begins_with("・"):
		t = t.substr(1).strip_edges()
	if lang_en:
		t = t.replace("・", " · ")
	return t

func _port_title_layout(s_: String, width: float) -> Dictionary:
	var en := lang == "en"
	var full := _title_clean(s_, en)
	var avail := width - 34.0
	if _tw(full, 28) <= avail:
		return {"lines": [full], "fs": _fit(full, 30, avail, 28)}
	var parts := s_.split("・")
	if parts.size() > 1:
		var natural: Array = [parts[0], "・".join(parts.slice(1))]
		if _title_widest(natural, 26) <= avail:
			return {"lines": natural, "fs": 28 if _title_widest(natural, 28) <= avail else (27 if _title_widest(natural, 27) <= avail else 26)}
	var cuts := _title_breaks(s_)
	var best: Array = []
	var best_w := INF
	for i in cuts:
		var cand: Array = [_title_clean(s_.substr(0, i), en), _title_clean(s_.substr(i), en)]
		var w := _title_widest(cand, 26)
		if w < best_w:
			best_w = w
			best = cand
	if not best.is_empty() and best_w <= avail:
		return {"lines": best, "fs": 28 if _title_widest(best, 28) <= avail else (27 if _title_widest(best, 27) <= avail else 26)}
	best = []
	best_w = INF
	for x in range(cuts.size()):
		for y in range(x + 1, cuts.size()):
			var i: int = cuts[x]
			var j: int = cuts[y]
			var cand: Array = [_title_clean(s_.substr(0, i), en), _title_clean(s_.substr(i, j - i), en), _title_clean(s_.substr(j), en)]
			var w := _title_widest(cand, 26)
			# 模式獨立放在最後一行較好讀
			var score := w
			if parts.size() > 1 and cand[2] != parts[parts.size() - 1]:
				score += 1.0
			if score < best_w:
				best_w = score
				best = cand
	if best.is_empty():
		best = wrap_lines(full, 26, avail)
	return {"lines": best, "fs": 26}

func _port_title_height(lay: Dictionary) -> float:
	var n: int = lay["lines"].size()
	if n <= 1:
		return 60.0
	return float(n * (int(lay["fs"]) + 6) + 12)

func _title_capsule_port(s_: String, rect: Rect2, fs: int) -> void:
	var lay := _port_title_layout(s_, rect.size.x)
	var lines: Array = lay["lines"]
	var f: int = int(lay["fs"])
	var lh := float(f + 6)
	var w := minf(_title_widest(lines, f) + 40.0, rect.size.x)
	var cap := Rect2(rect.get_center().x - w * 0.5, rect.position.y, w, rect.size.y)
	_plate(cap, Color("a5160f"), 10.0)
	var yy := cap.position.y + (cap.size.y - lh * lines.size()) * 0.5
	for ln in lines:
		# Noto 的上下邊界較大，依實際字形中心放置
		var baseline := yy + lh * 0.5 + f * 0.36
		txt(str(ln), Vector2(cap.position.x, baseline), f, Color("fff1c9"), cap.size.x, HORIZONTAL_ALIGNMENT_CENTER, 4)
		yy += lh
	ui["title_cap"] = cap
	title_qa = {"lines": lines, "fs": f, "width": _title_widest(lines, f), "height": lh * lines.size()}

func _title_capsule(s_: String, rect: Rect2, fs: int) -> void:
	fs = _fit(s_, fs, rect.size.x - 44.0, 20)
	var w := minf(_tw(s_, fs) + 60.0, rect.size.x)
	var cap := Rect2(rect.get_center().x - w * 0.5, rect.position.y + 4, w, rect.size.y - 8)
	_plate(cap, Color("a5160f"), 14.0)
	txt_center(s_, cap, fs, Color("fff1c9"), 7)
	ui["title_cap"] = cap
	title_qa = {"lines": [s_], "fs": fs, "width": _tw(s_, fs), "height": float(fs)}

func _ticker_frame(hr: Rect2) -> void:
	rr(Rect2(hr.position + Vector2(0, 5), hr.size), Color(0, 0, 0, 0.4), 14)
	rr(hr, Color(0.07, 0.05, 0.04, 0.94), 14, Color("ffd66e"), 3)
	for side in [hr.position.x + 8.0, hr.end.x - 24.0]:
		var y := hr.position.y + 7.0
		while y < hr.end.y - 16.0:
			var lit := int(t_anim * 4.0 + (y - hr.position.y) / 14.0) % 2 == 0
			draw_cpoly(PackedVector2Array([Vector2(side, y), Vector2(side + 16, y + 6), Vector2(side, y + 12)]) if side < hr.get_center().x else PackedVector2Array([Vector2(side + 16, y), Vector2(side, y + 6), Vector2(side + 16, y + 12)]), Color("ffb411") if lit else Color("6b4a0c"))
			y += 14.0

func _draw_wipe() -> void:
	if wipe_t > 0.55:
		return
	var W := VS.x
	var H := VS.y
	var p := wipe_t / 0.55
	var off := 0.0
	if p < 0.25:
		off = (1.0 - _ease_out_cubic(p / 0.25)) * W
	elif p > 0.72:
		off = -_smooth((p - 0.72) / 0.28) * W * 1.3
	var bh := clampf(H * 0.17, 100.0, 170.0)
	var r := Rect2(off - 40.0, H * 0.42 - bh * 0.5, W + 80.0, bh)
	_plate(r, Color("c8231a"), 40.0)
	txt_center("開火！", r, int(bh * 0.66), Color("fff27a"), 16)

# ---------- 圖塊繪圖 ----------
func _poly_tex(t: Texture2D, pts: PackedVector2Array, mod := Color.WHITE, focus := Vector2(0.5, 0.5), zoom := 1.0) -> void:
	var b := Rect2(pts[0], Vector2.ZERO)
	for v in pts:
		b = b.expand(v)
	var ts := t.get_size()
	var sc := maxf(b.size.x / ts.x, b.size.y / ts.y) * zoom
	var used := ts * sc
	var org := b.position + (b.size - used) * focus
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for v in pts:
		uvs.append((v - org) / used)
		cols.append(mod)
	draw_poly(pts, cols, uvs, t)

func _medal(c: Vector2, d: float, grade: String, tag: String, label_left := false) -> void:
	var rim: Color = {"S": Color("ffc21a"), "A": Color("dfe4ee"), "B": Color("d18a45"), "失敗": Color("8a8a8a")}.get(grade, Color(0.55, 0.5, 0.45))
	var has := grade != ""
	if grade == "S":
		_glow(Rect2(c - Vector2(d, d), Vector2(d, d) * 2.0), Color("ffd24a"), 0.7)
	draw_circle(c + Vector2(0, 3), d * 0.5, Color(0, 0, 0, 0.55))
	draw_circle(c, d * 0.5, rim)
	draw_circle(c, d * 0.40, Color(0.13, 0.07, 0.04) if has else Color(0.10, 0.08, 0.07, 0.95))
	draw_arc(c, d * 0.45, PI * 1.05, PI * 1.75, 16, Color(1, 1, 1, 0.75), 2.0, true)
	var g := grade if has else "－"
	if grade == "失敗":
		g = "×"
	txt_center(g, Rect2(c.x - d * 0.5, c.y - d * 0.55, d, d), int(d * 0.54), rim.lightened(0.2) if has else Color(0.6, 0.57, 0.53), 3)
	var full: String = tr_("實戰" if tag == "戰" else "教學")
	var tfs := int(clampf(d * 0.34, 16.0, 21.0))
	var tw := _tw(full, tfs) + tfs * 0.7
	var tr := Rect2(c.x - tw * 0.5, c.y + d * 0.22, tw, tfs * 1.25)
	if label_left:
		tr = Rect2(c.x - d * 0.5 - 6.0 - tw, c.y - tfs * 0.625, tw, tfs * 1.25)
	rr(tr, Color("a5160f") if tag == "戰" else Color("1d7a32"), 6, Color(1, 1, 1, 0.85), 1)
	txt_center(full, tr, tfs, Color.WHITE, 3)

func _medals(id: String, right: float, cy: float, d: float, card_h := 0.0) -> void:
	var b: Dictionary = save.best
	if lang == "en" and card_h > 0.0:
		# 英文標籤較長：上下排列，標籤放在獎牌左側，避免互相重疊
		var dd := minf(d, card_h * 0.24)
		var cx := right - dd * 0.5
		var y1 := cy - d * 0.2
		_medal(Vector2(cx, y1), dd, str(b.get(id + "_tutorial", "")), "教", true)
		_medal(Vector2(cx, y1 + dd * 1.25), dd, str(b.get(id + "_battle", "")), "戰", true)
		return
	_medal(Vector2(right - d * 3.05, cy), d, str(b.get(id + "_tutorial", "")), "教")
	_medal(Vector2(right - d * 0.85, cy), d, str(b.get(id + "_battle", "")), "戰")

func _diff_stars(x: float, cy: float, r: float, n: int) -> void:
	for i in range(3):
		var c := Vector2(x + r + i * r * 2.25, cy)
		star(c, r + 3.0, Color(0.12, 0.05, 0.0, 0.92))
		star(c, r, Color("ffd21e") if i < n else Color(1, 1, 1, 0.28))

# ---------- 主選單 ----------
func _menu_backdrop() -> void:
	var W := VS.x
	var H := VS.y
	_poly_tex(tex["menu_bg"], PackedVector2Array([Vector2.ZERO, Vector2(W, 0), Vector2(W, H), Vector2(0, H)]))
	# 斜向速度線緩緩流動
	var step := 130.0
	var x := -H * 0.55 + fmod(t_anim * 26.0, step)
	while x < W + 40.0:
		draw_cpoly(PackedVector2Array([Vector2(x + H * 0.55, 0), Vector2(x + H * 0.55 + 34, 0), Vector2(x + 34, H), Vector2(x, H)]), Color(1.0, 0.36, 0.08, 0.075))
		x += step

func _bulbs(y: float, x0: float, x1: float) -> void:
	var x := x0
	var i := 0
	while x < x1:
		var on := (i + int(t_anim * 3.0)) % 3 != 0
		if on:
			_glow(Rect2(x - 11, y - 11, 22, 22), Color("ffcf4a"), 0.8)
		draw_circle(Vector2(x, y), 3.6, Color("fff3b0") if on else Color("7a5a1c"))
		x += 24.0
		i += 1

func _mode_buttons(x: float, y: float, w: float, h: float, gap: float, fs: int) -> void:
	_btn("mode_tutorial", Rect2(x, y, w, h), "教學模式", Color("23a843") if mode == "tutorial" else Color("4d5a4f"), fs, true, mode == "tutorial")
	_btn("mode_battle", Rect2(x + w + gap, y, w, h), "實戰模式", Color("e0301f") if mode == "battle" else Color("66504c"), fs, true, mode != "tutorial")

func _draw_title() -> void:
	_menu_backdrop()
	Menu.draw(self)

func unit_clamp(h: float) -> float:
	return minf(h, 130.0)

func _tw(t: String, size: int) -> float:
	t = I18n.t(t)
	return font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _control_specs() -> Array:
	# [id, 文字, 顏色]：大廚個性、音量、音樂、音效
	var persona: String = save.get("persona", "toxic")
	var pc: Color = {"toxic": Color("8a2f2f"), "gentle": Color("2f7a45"), "mute": Color("555555")}[persona]
	var v := float(save.get("volume", 0.8))
	var vol := "音量：大" if v > 0.6 else ("音量：中" if v > 0.2 else "音量：關")
	var moff := bool(save.get("music_off", false))
	var muted := bool(save.get("muted", false))
	return [["persona", PERSONA_NAMES[persona], pc], ["vol", vol, Color("2f5d8a")],
		["music", "音樂關" if moff else "音樂開", Color("8b1e1e") if moff else Color("6a4a8a")],
		["mute", "音效關" if muted else "音效開", Color("8b1e1e") if muted else Color("2f5d8a")]]

func _controls_equal(x: float, y: float, w: float, h: float, fs: int) -> void:
	var gap := 8.0
	var bw := (w - gap * 3) / 4.0
	for spec in _control_specs():
		_btn(spec[0], Rect2(x, y, bw, h), spec[1], spec[2], fs)
		x += bw + gap

func _top_controls_width(h: float, fs: int) -> float:
	var w := 0.0
	for spec in _control_specs():
		w += _tw(spec[1], fs) + h * 0.6
	return w + 8.0 * 3

func _top_controls(x_right: float, y: float, h: float, fs: int) -> void:
	var x := x_right - _top_controls_width(h, fs)
	ui["top_controls_left"] = x
	for spec in _control_specs():
		var w := _tw(spec[1], fs) + h * 0.6
		_btn(spec[0], Rect2(x, y, w, h), spec[1], spec[2], fs)
		x += w + 8.0

# =====================================================================
# 料理畫面
# =====================================================================
func _action_buttons() -> Array:
	var d: String = S.dish
	var list := []
	match d:
		"egg":
			list = [["oil", "倒油", Color("c0392b"), not S.oil], ["egg_in", "打蛋", Color("d4a017"), not S.food]]
		"steak":
			list = [["flip", "翻面", Color("2e8b3a"), true], ["butter", "下奶油", Color("2266b3"), not S.butter]]
		"scramble":
			list = [["oil", "倒油", Color("c0392b"), not S.oil], ["scramble_in", "下蛋液", Color("d4a017"), not S.food], ["stir", "翻炒", Color("2e8b3a"), S.food]]
		"greens":
			list = [["oil", "倒油", Color("8a6d1a"), not S.oil], ["garlic", "爆香蒜頭", Color("c0392b"), not S.garlic], ["greens_in", "下青菜", Color("d4a017"), S.garlic and not S.greens], ["stir", "翻炒收汁", Color("2e8b3a"), S.greens]]
		"chicken":
			list = [["chicken_in", "下油鍋", Color("c0392b"), not S.food], ["turn", "翻動雞腿", Color("2e8b3a"), S.food]]
	if d == "salmon":
		list = [["oil", "倒油", Color("c0392b"), not S.oil], ["salmon_in", "下鮭魚", Color("d4a017"), not S.food], ["flip", "翻面", Color("2e8b3a"), S.food], ["baste", "淋奶油", Color("2266b3"), S.food and not S.butter]]
	elif d == "gyoza":
		list = [["oil", "倒油", Color("c0392b"), not S.oil], ["gyoza_in", "排鍋貼", Color("d4a017"), not S.food], ["water", "粉水蓋鍋", Color("2266b3"), S.food and not S.watered], ["uncover", "開蓋", Color("2e8b3a"), S.covered]]
	if DishesNew.has(d):
		return DishesNew.actions(S)
	if DishesPlus.has(d):
		return DishesPlus.actions(S)
	if d == "chicken":
		list.append(["serve", "撈起瀝油", Color("b5651d"), true])
	else:
		list.append(["serve", "起鍋", Color("b5651d"), true])
	return list

func _draw_play() -> void:
	var W := VS.x
	var H := VS.y
	var port := layout_kind == "port"
	# square layout: audio buttons on row 2, title between back and pause
	var stacked := layout_kind != "land"
	var base: float = minf(W, H)
	var acts := _action_buttons()
	var cm := _console_metrics(acts.size())
	var bottom_h: float = cm.h
	var top_h := 60.0 if stacked else clampf(base * 0.085, 54, 68)
	var top_fs := 31 if stacked else int(clampf(top_h * 0.44, 24, 30))
	var y_top := 8.0
	var back_w := top_h * 1.5
	var pause_w := top_h * 1.7
	var mode_name: String = {"tutorial": "教學", "battle": "實戰", "timeattack": "限時"}[mode]
	var title: String = tr_(DISHES[dish_idx].name) + "・" + tr_(mode_name)
	var nav_h := top_h
	if stacked:
		back_w = minf(back_w, maxf(76.0, _tw(tr_("返回"), top_fs) + 20.0))
		pause_w = minf(pause_w, maxf(76.0, _tw(tr_("暫停"), top_fs) + 20.0))
		top_h = _port_title_height(_port_title_layout(title, W - back_w - pause_w - 32))
	var nav_y := y_top + (top_h - nav_h) * 0.5
	_btn("back", Rect2(8, nav_y, back_w, nav_h), "返回", Color("4a3a30"), top_fs)
	_btn("pause", Rect2(W - 8 - pause_w, nav_y, pause_w, nav_h), "暫停", Color("2f5d8a"), top_fs)
	var content_top := y_top + top_h + 8
	if stacked:
		_title_capsule_port(title, Rect2(back_w + 16, y_top, W - back_w - pause_w - 32, top_h), 30)
		_controls_equal(8, content_top, W - 16, 62, 31)
		content_top += 58 + 10
	else:
		_top_controls(W - 16 - pause_w, y_top, top_h, top_fs)
		var nl: float = 8 + back_w + 8
		_title_capsule(title, Rect2(nl, y_top, ui["top_controls_left"] - 8 - nl, top_h), int(clampf(top_h * 0.48, 26, 34)))
	if mode == "tutorial":
		var hw := W - 20
		var hfs := 28 if port else int(clampf(H * 0.04, 26, 32))
		var lines := wrap_lines(hint_text, hfs, hw - 40)
		while lines.size() > 2 and hfs > 22:
			hfs -= 1
			lines = wrap_lines(hint_text, hfs, hw - 40)
		var lh := hfs * 1.22
		var hint_h := maxf(54.0, lh * lines.size() + 18)
		if port:
			hint_h = maxf(hint_h, hfs * 1.22 * 2 + 18)   # 固定兩行高度，畫面不跳動
		var hr := Rect2(10, content_top, hw, hint_h)
		_ticker_frame(hr)
		var yy := hr.position.y + (hint_h - lh * lines.size()) * 0.5 + hfs * 0.98
		for ln in lines:
			txt(ln, Vector2(hr.position.x, yy), hfs, Color("eaffea"), hw, HORIZONTAL_ALIGNMENT_CENTER, 4)
			yy += lh
		ui["hint"] = hr
		content_top += hint_h + 8
	var content_bottom := H - bottom_h
	var ch_h := content_bottom - content_top
	var stage := Rect2()
	var chef_r := Rect2()
	var bub_r := Rect2()
	var gauge_r := Rect2()
	if layout_kind == "land":
		var gw := clampf(W * 0.12, 132, 176)
		if lang == "en":
			gw = maxf(gw, 156.0)
		gauge_r = Rect2(10, content_top + 2, gw, ch_h - 8)
		var chw := clampf(W * 0.22, 220, 310)
		var bw_ := clampf(W * 0.29, 300, 400)
		var bh_ := clampf(ch_h * 0.34, 108, 190)
		bub_r = Rect2(W - bw_ - 10, content_top + 2, bw_, bh_)
		chef_r = Rect2(W - chw - 8, content_top + bh_ + 14, chw, ch_h - bh_ - 16)
		stage = Rect2(gauge_r.end.x + 6, content_top, W - chw - gauge_r.end.x - 14, ch_h)
	else:
		# Non-landscape: horizontal temperature strip, full-width centered pan
		var band_h := clampf(ch_h * 0.22, 88, 230)
		if layout_kind == "square":
			band_h = clampf(ch_h * 0.14, 108, 150)
		elif H >= 1050.0:
			band_h = clampf(ch_h * 0.27, 130, 280)
		var chw := W * 0.30 if layout_kind == "square" else W * 0.37
		chef_r = Rect2(W - chw, content_top, chw, band_h - 8.0)
		var bw_ := W - chw - 8
		var nl_: int = wrap_lines(bubble_text if bubble_text != "" else "好了沒？", 28, bw_ - 28).size()
		var bh_ := clampf(nl_ * 34.0 + 34.0, minf(110.0, band_h - 8), band_h - 8)
		bub_r = Rect2(6, content_top + (band_h - 8 - bh_) * 0.5, bw_, bh_)
		# Long chef lines: use the empty space beside the chef without shrinking the pan
		if bubble_text != "" and str(save.get("persona", "toxic")) != "mute":
			var bf := _bubble_lines(bubble_text, bub_r.size, true)
			if not bf.fits or int(bf.fs) < 25:
				var ratio := 0.0
				for mood_ in [fx.chef_cur, fx.chef_prev if fx.chef_mix < 1.0 else fx.chef_cur]:
					var ct_: Texture2D = chef_texture_for(str(mood_))
					if ct_ != null:
						ratio = maxf(ratio, float(ct_.get_width()) / float(ct_.get_height()))
				if ratio <= 0.0:
					ratio = 1.0
				var narrow := minf(chw, ceilf((band_h - 8.0) * ratio + 8.0))
				var wide_w := maxf(bw_, W - narrow - 12.0)
				var wide_h := band_h - 8.0
				var wf := _bubble_lines(bubble_text, Vector2(wide_w, wide_h), true)
				if not wf.fits:
					var required := 0.0
					var low_lines := wrap_lines(bubble_text, 22, wide_w - 28)
					required = ceilf(low_lines.size() * 22.0 * 1.22 + 18.0)
					band_h = maxf(band_h, required + 8.0)
					wide_h = band_h - 8.0
					narrow = minf(chw, ceilf(wide_h * ratio + 8.0))
					wide_w = maxf(W - narrow - 12.0, bw_)
					# Recheck at the new width; keep the extra height if still needed
					var again := _bubble_lines(bubble_text, Vector2(wide_w, wide_h), true)
					if not again.fits:
						var more := wrap_lines(bubble_text, 22, wide_w - 28)
						band_h = ceilf(more.size() * 22.0 * 1.22 + 18.0) + 8.0
						wide_h = band_h - 8.0
				# Prefer a larger font: use full height only as needed
				var compact_h := minf(wide_h, float(wf.fs) * 1.22 * (wf.lines as Array).size() + 20.0)
				compact_h = maxf(compact_h, minf(bh_, wide_h))
				var hf := _bubble_lines(bubble_text, Vector2(wide_w, compact_h), true)
				if not hf.fits or int(hf.fs) < int(wf.fs):
					compact_h = wide_h
				chef_r = Rect2(W - narrow, content_top, narrow, band_h - 8.0)
				bub_r = Rect2(6, content_top + (band_h - 8.0 - compact_h) * 0.5, wide_w, compact_h)
		var gh := 66.0 if H < 1000.0 else 76.0
		gauge_r = Rect2(6, content_top + band_h + 2, W - 12, gh)
		var py := gauge_r.end.y + 4.0
		stage = Rect2(4, py, W - 8, maxf(content_bottom - py - 4.0, 40.0))
	stage_full_w = 0.0
	ui["stage"] = stage
	ui["chef"] = chef_r
	ui["gauge"] = gauge_r
	_draw_stage(stage)
	_draw_gauge(gauge_r)
	_draw_chef(chef_r, bub_r)
	_draw_console(acts, cm)
	V24.draw_play(self)
	if mode == "timeattack":
		_draw_ta_hud(stage)

func _draw_ta_hud(stage: Rect2) -> void:
	var warn := ta_left < 10.0
	var fs := 34
	var s := tr_("剩餘 %d 秒" % int(ceil(ta_left)))   # 先代入秒數再翻譯，英文才會對到「N sec left」
	fs = 30
	var w := clampf(_tw(s, fs) + 44.0, 170.0, stage.size.x - 20.0)
	var r := Rect2(stage.get_center().x - w * 0.5, stage.position.y + 2, w, 56)
	var pulse := 0.5 + 0.5 * sin(t_anim * 10.0)
	if warn:
		_glow(r.grow(20), Color("ff3b2a"), 0.5 + 0.5 * pulse)
	rr(r, Color(0.12, 0.02, 0.18, 0.9) if not warn else Color(0.35, 0.02, 0.02, 0.92), 14, Color("ffd23a"), 3)
	var frac := clampf(ta_left / float(TA_LIMIT.get(S.dish, 90)), 0.0, 1.0)
	rr(Rect2(r.position.x + 8, r.end.y - 11, (r.size.x - 16) * frac, 6), Color("ff5a3a") if warn else Color("5affb0"), 3)
	var tfs := _fit(s, int(fs * (1.0 + (0.12 * pulse if warn else 0.0))), w - 20.0, 22)
	txt_center(s, Rect2(r.position.x, r.position.y - 2, r.size.x, 48), tfs, Color.WHITE, 8)
	ui["ta"] = r
	if combo > 0:
		txt_center("COMBO ×%d" % combo, Rect2(r.position.x - 40, r.end.y + 2, r.size.x + 80, 34), 26, Color("ffe14a"), 8)

# ---------- 鍋子與食材 ----------
func _chain(names: Array, v: float) -> Array:
	# 多階段圖鏈：v 為 0..(n-1) 的連續值，回傳相鄰兩張與平滑混合比例
	var n := names.size()
	v = clampf(v, 0.0, float(n - 1))
	var i := mini(int(floor(v)), n - 2)
	return [names[i], names[i + 1], _smooth(v - i)]

func _stage_images() -> Array:
	# 回傳 [圖名, 下一張圖名, 混合比例]；階段：生 → 半熟 → 完美金黃 → 微焦 → 焦黑
	var d: String = S.dish
	var out: Array
	if DishesNew.has(d):
		return DishesNew.images(S)
	if DishesPlus.has(d):
		return DishesPlus.images(S)
	match d:
		"egg":
			if not S.food:
				return ["", "", 0.0]
			var burn := maxf(float(S.bottom), 0.8 if S.broken else 0.0)
			if burn > 0.3:
				out = _chain(["egg_2", "egg_light", "egg_3"], (burn - 0.3) / 0.7 * 2.0)
			else:
				out = _chain(["egg_0", "egg_1", "egg_2"], float(S.white) * 2.0)
		"steak":
			var mx: float = maxf(S.side_a, S.side_b)
			# 畫面看到的是「朝上的那一面」：翻面後才看得到剛煎好的焦痕
			var up: float = S.side_b if int(S.face) == 0 else S.side_a
			if mx > 1.25:
				out = _chain(["steak_2", "steak_light", "steak_3"], (mx - 1.0) / 0.35 * 2.0)
			elif up > 1.0:
				out = _chain(["steak_2", "steak_light"], (up - 1.0) / 0.25)
			elif S.flips == 0:
				out = _chain(["steak_0", "steak_1"], clampf(float(S.side_a) / 0.55, 0, 1) * 0.6)
			else:
				out = _chain(["steak_0", "steak_2"], clampf(up / 0.55, 0, 1))
			# 下奶油後：隨融化程度平滑換成奶油蒜頭融化態（焦掉時不換）
			if S.butter:
				var bm: float = _smooth(clampf(float(S.butter_melt) * 1.3 + 0.15, 0, 1))
				var buttered := _chain(["steak_butter", "steak_light_butter", "steak_3"], (mx - 1.05) / 0.35 * 2.0)
				out = [out, buttered, bm]
		"scramble":
			if not S.food:
				return ["", "", 0.0]
			var bad := maxf(float(S.dry) / 0.6, float(S.bottom) / 0.8)
			if S.dry > 0.25 or S.bottom > 0.35:
				out = _chain(["scramble_2", "scramble_light", "scramble_3"], clampf(bad, 0, 1) * 2.0)
			else:
				out = _chain(["scramble_0", "scramble_1", "scramble_2"], float(S.set) / 0.9 * 2.0)
		"greens":
			if not S.greens:
				return ["", "", 0.0]
			if S.burn > 0.25:
				out = _chain(["greens_1", "greens_light", "greens_3"], clampf(float(S.burn) / 0.6, 0, 1) * 2.0)
			elif S.water > 0.35:
				out = _chain(["greens_1", "greens_2"], clampf((float(S.water) - 0.35) / 0.4, 0, 1))
			else:
				out = _chain(["greens_0", "greens_1"], clampf(float(S.green) / 0.9, 0, 1))
		"salmon":
			if not S.food:
				return ["", "", 0.0]
			if int(S.face) == 0:
				# 皮朝下：看到魚肉由下往上變熟
				out = _chain(["salmon_0", "salmon_1"], clampf(maxf(float(S.skin) / 0.85, (float(S.core) - 25.0) / 22.0), 0, 1))
			elif S.skin > 1.15 or S.flesh > 0.95:
				out = _chain(["salmon_2", "salmon_light", "salmon_3"], clampf((maxf(float(S.skin), float(S.flesh) + 0.2) - 1.1) / 0.25, 0, 1) * 2.0)
			elif S.skin < 0.75:
				out = _chain(["salmon_soft", "salmon_2"], clampf((float(S.skin) - 0.45) / 0.3, 0, 1))
			else:
				out = _chain(["salmon_2", "salmon_butter"], clampf(float(S.butter_melt) * 2.0 + 0.3, 0, 1) if S.butter else 0.0)
		"gyoza":
			if not S.food:
				return ["", "", 0.0]
			if S.covered:
				out = ["gyoza_lid", "gyoza_lid", 0.0]
			elif S.crust > 1.15 or S.bottom > 1.4:
				out = _chain(["gyoza_2", "gyoza_light", "gyoza_3"], clampf((maxf(float(S.crust), float(S.bottom) - 0.25) - 1.1) / 0.3, 0, 1) * 2.0)
			elif S.watered and S.water > 0.03:
				out = _chain(["gyoza_wet", "gyoza_water"], clampf((float(S.water) - 0.1) / 0.4, 0, 1))
			elif S.watered:
				# 水收乾：由濕軟漸漸長出金黃冰花
				out = _chain(["gyoza_wet", "gyoza_1", "gyoza_2"], clampf(float(S.crust) / 0.8, 0, 1) * 2.0)
			else:
				out = _chain(["gyoza_0", "gyoza_1"], clampf(float(S.bottom) / 0.45, 0, 1))
		_:
			if not S.food:
				return ["", "", 0.0]
			var sf: float = S.surf
			if sf > 1.0:
				out = _chain(["chicken_2", "chicken_light", "chicken_3"], (sf - 1.0) / 0.35 * 2.0)
			elif sf < 0.35:
				out = _chain(["chicken_0", "chicken_1"], sf / 0.35)
			else:
				out = _chain(["chicken_1", "chicken_2"], (sf - 0.35) / 0.5)
	return out

func _skin_pan() -> String:
	if S.is_empty() or S.dish == "chicken":
		return ""
	var id := Progress.equipped(save)
	return "" if id == "cast_iron" else Progress.pan_tex(save, id)

func _food_tex(n: String) -> Texture2D:
	if _skin_pan() != "" and tex.has(n + "_f") and tex[n + "_f"] != null:
		return tex[n + "_f"]
	# 沒有鍋具外觀版本的圖（例如鍋貼的鍋蓋）或尚未載入時，改用原本的圖，避免畫出空貼圖
	return tex[n]

func _draw_food_layers(imgs: Array, r: Rect2, mod: Color, rot_center := false) -> void:
	# 支援巢狀疊加：imgs 可能是 [a, b, m] 或 [[a,b,m], [c,d,m2], blend]
	if imgs[0] is Array:
		_draw_food_layers(imgs[0], r, mod, rot_center)
		var bl: float = imgs[2]
		if bl > 0.005:
			_draw_food_layers(imgs[1], r, Color(mod.r, mod.g, mod.b, mod.a * bl), rot_center)
		return
	var a1: Texture2D = _food_tex(imgs[0])
	var a2: Texture2D = _food_tex(imgs[1])
	var m: float = imgs[2]
	draw_texture_rect(a1, r, false, mod)
	if m > 0.003 and imgs[1] != imgs[0]:
		# 雙層交叉淡入＋細微色澤過渡（混合中段略提暖色）
		var warm := sin(m * PI) * 0.06
		draw_texture_rect(a2, r, false, Color(minf(1.0, mod.r + warm), minf(1.0, mod.g + warm * 0.5), mod.b, mod.a * m))

func _draw_stage(stage: Rect2) -> void:
	var d: String = S.dish
	var imgs := _stage_images()
	var has_food: bool = not imgs.is_empty() and (imgs[0] is Array or imgs[0] != "")
	var round_pan := d != "chicken"
	var pan_name := "pot_deep" if d == "chicken" else "pan_skillet"
	var ref: Texture2D
	if has_food:
		var first = imgs[0]
		while first is Array:
			first = first[0]
		ref = tex["pan_skillet" if d != "chicken" else first]
	else:
		ref = tex[pan_name]
	var shake := Vector2(sin(t_anim * 60.0), cos(t_anim * 47.0)) * 6.0 * float(anim.shake)
	shake.x += sin(float(anim.stir) * PI * 4.0) * 10.0 * float(anim.stir)
	if anim.flip <= 0.0 and float(fx.land) > 0.0:
		shake.y += sin(float(fx.land) * PI * 3.0) * 7.0 * float(fx.land)
	var avail := stage.grow(-4)
	var ts := ref.get_size()
	var pan_cx := stage.get_center().x
	var height_fit := 0.86 if layout_kind == "land" else 0.94
	if layout_kind == "square":
		height_fit = 0.98
	pan_cx = VS.x * 0.5
	var sc: float = minf(avail.size.x * 0.95 / ts.x, avail.size.y * height_fit / ts.y)
	var psz := ts * sc
	var pan_rect := Rect2(Vector2(pan_cx - psz.x * 0.5, stage.get_center().y - psz.y * 0.5 - stage.size.y * 0.02) + shake, psz)
	pan_qa = {"cx": pan_rect.get_center().x, "w": psz.x, "h": psz.y, "screen_cx": VS.x * 0.5}
	var empty_pot := not has_food and d == "chicken"
	var body_cx := pan_rect.position.x + psz.x * (0.40 if empty_pot else 0.5)
	flame_p = {"c": Vector2(body_cx, pan_rect.end.y), "w": psz.x * (0.82 if empty_pot else 1.0), "h": psz.y}
	var center := Vector2(body_cx, pan_rect.position.y + psz.y * (0.59 if round_pan else 0.50))
	var flip: float = anim.flip
	var fp := 1.0 - flip
	var sq := 1.0
	var lift := 0.0
	if flip > 0.0:
		sq = maxf(absf(cos(fp * PI)), 0.08)
		lift = sin(fp * PI) * psz.y * 0.38
	var soft_drop := d in ["salmon", "gyoza"] or DishesNew.has(d) or DishesPlus.has(d)
	var drop: float = 0.0 if soft_drop else float(anim.drop)
	if soft_drop:
		shake.y += sin(float(anim.drop) * PI * 3.0) * 8.0 * float(anim.drop)
		pan_rect.position.y += sin(float(anim.drop) * PI * 3.0) * 8.0 * float(anim.drop)
	var dp := 1.0 - drop
	var drop_off := 0.0
	var drop_scale := 1.0
	if drop > 0.0:
		drop_off = -(1.0 - _ease_out_cubic(minf(dp / 0.7, 1.0))) * psz.y * 0.9
		if dp > 0.7:
			var q := (dp - 0.7) / 0.3
			drop_scale = 1.0 + sin(q * PI) * 0.08
	if not has_food:
		V23.hide_overlays(self)
	var skin := _skin_pan()
	var pan_tx: Texture2D = tex[skin] if skin != "" else ref
	_draw_golden_ring(center, psz)
	if skin != "":
		draw_texture_rect(pan_tx, pan_rect, false)
		_draw_pan_shine(skin, pan_rect, center, psz)
	if not has_food:
		if skin == "":
			draw_texture_rect(ref, pan_rect, false)
		if d != "chicken" and float(fx.oil) > 0.01:
			_draw_oil_sheen(center, psz.x * 0.32, psz.y * 0.25, float(fx.oil))
		if d == "greens" and S.get("garlic", false):
			var gz := psz.x * 0.34
			draw_texture_rect(tex["icon_garlic"], Rect2(center - Vector2(gz, gz) * 0.5 + Vector2(0, drop_off), Vector2(gz, gz)), false)
	else:
		var mod := Color.WHITE
		if d == "chicken" and S.absorb > 0.3:
			mod = Color(0.86, 0.80, 0.64)
		if S.stuck:
			mod = Color(0.82, 0.74, 0.64)
		var hh := psz.y * sq
		var ww := psz.x * drop_scale
		var mid_y := pan_rect.position.y + psz.y * 0.5 - lift + drop_off
		var r := Rect2(pan_rect.position.x + psz.x * 0.5 - ww * 0.5, mid_y - hh * 0.5 * drop_scale + hh * 0.5 * (drop_scale - 1.0), ww, hh * drop_scale)
		if flip > 0.0:
			var sh := lift / (psz.y * 0.38)
			draw_set_transform(Vector2(center.x, pan_rect.end.y - psz.y * 0.18), 0.0, Vector2(1.0, 0.25))
			draw_circle(Vector2.ZERO, psz.x * 0.36 * (1.0 - sh * 0.3), Color(0, 0, 0, 0.25 * sh))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var rot := sin(fp * PI) * 0.14 if flip > 0.0 else 0.0
		if d == "chicken" and anim.stir > 0.0 and flip > 0.0:
			rot = sin(fp * PI * 2.0) * 0.10
		if img_fade < 1.0 and not img_prev.is_empty():
			_draw_food_layers(img_prev, r, mod)
		var fm := Color(mod.r, mod.g, mod.b, mod.a * _smooth(img_fade))
		if absf(rot) > 0.0001:
			draw_set_transform(r.get_center(), rot, Vector2.ONE)
			_draw_food_layers(imgs, Rect2(-r.size * 0.5, r.size), fm)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_draw_food_layers(imgs, r, fm)
		V23.draw_food_overlay(self, imgs, r, rot)
		if d == "teriyaki" and float(anim.pour) > 0.0:
			_draw_pour(center, psz, Color(0.36, 0.16, 0.05))
		elif d == "sanbei" and float(anim.pour) > 0.0:
			_draw_pour(center, psz, Color(0.45, 0.22, 0.06))
		ui["food"] = r
		if d == "gyoza":
			# 蓋鍋：鍋蓋由上落下；開蓋：鍋蓋掀起飛出淡出
			var lt: Texture2D = tex["gyoza_lid_top"]
			if anim.lid > 0.0 and S.covered:
				draw_texture_rect(lt, Rect2(r.position - Vector2(0, psz.y * 0.55 * float(anim.lid)), r.size), false, Color(1, 1, 1, 1.0 - float(anim.lid) * 0.5))
			elif anim.lidoff > 0.0:
				var q: float = 1.0 - float(anim.lidoff)
				draw_texture_rect(lt, Rect2(r.position + Vector2(psz.x * 0.25 * q, -psz.y * 0.6 * q), r.size), false, Color(1, 1, 1, float(anim.lidoff)))
		var sw := 0.0
		if flip > 0.0:
			sw = fp
		elif anim.stir > 0.0:
			sw = 1.0 - float(anim.stir)
		if sw > 0.0:
			_draw_spatula_sweep(center, psz, sw, flip > 0.0)
	_draw_heat_surface(center, psz)
	_draw_particles(center - Vector2(0, lift * 0.3), psz, stage.position.y)
	V23.draw_fx(self, center - Vector2(0, lift * 0.3), psz, stage.position.y)
	var kr := clampf(minf(stage.size.x, stage.size.y) * 0.065, 22, 40)
	_draw_knob(Vector2(stage.end.x - kr - 8, stage.end.y - kr - 8), kr)

func _draw_golden_ring(c: Vector2, psz: Vector2) -> void:
	# 黃金時機：鍋緣脈衝金環（教學較明顯，實戰俐落街機感）
	if golden_id == "":
		return
	var strong := mode == "tutorial"
	var pl := 0.5 + 0.5 * sin(t_anim * 7.0)
	var rx := psz.x * 0.47
	var ry := psz.y * 0.41
	for k in range(2):
		var ph := fmod(t_anim * 1.4 + k * 0.5, 1.0)
		var g := 1.0 + 0.13 * ph
		var pts := PackedVector2Array()
		for i in range(65):
			var a := i / 64.0 * TAU
			pts.append(c + Vector2(cos(a) * rx * g, sin(a) * ry * g))
		draw_polyline(pts, Color(1.0, 0.82, 0.2, (1.0 - ph) * (0.9 if strong else 0.7)), (9.0 if strong else 6.0) * (1.0 - ph) + 1.5, true)
	_glow(Rect2(c - Vector2(rx, ry) * 1.35, Vector2(rx, ry) * 2.7), Color("ffc21a"), (0.35 if strong else 0.22) + 0.2 * pl)

func _draw_pan_shine(skin: String, r: Rect2, c: Vector2, psz: Vector2) -> void:
	# 黃金神鍋：斜向金光掃描；十年老鍋：鍋氣微光與火星
	if skin == "pan_gold":
		var ph := fmod(t_anim * 0.42, 1.6)
		if ph < 1.0:
			var a := sin(ph * PI)
			for i in range(14):
				var u := i / 14.0
				var p := c + Vector2((ph - 0.5) * psz.x * 1.0 + (u - 0.5) * psz.x * 0.22, (u - 0.5) * -psz.y * 0.66)
				var fall := 1.0 - absf(u - 0.5) * 1.6
				_glow(Rect2(p - Vector2(22, 22), Vector2(44, 44)), Color("fff2b0"), 0.34 * a * fall)
		for i in range(3):
			var tw := fmod(t_anim * 0.7 + i * 0.37, 1.0)
			var sp: Vector2 = c + [Vector2(-0.40, -0.05), Vector2(0.20, 0.34), Vector2(0.36, -0.42)][i] * psz
			var sa := pow(sin(tw * PI), 4.0)
			draw_line(sp - Vector2(10 * sa, 0), sp + Vector2(10 * sa, 0), Color(1, 1, 0.85, sa), 2.0)
			draw_line(sp - Vector2(0, 10 * sa), sp + Vector2(0, 10 * sa), Color(1, 1, 0.85, sa), 2.0)
	elif skin == "pan_iron3":
		var hf: float = clampf((float(S.pan) - 100.0) / 100.0, 0.0, 1.0)
		if hf > 0.0:
			_glow(Rect2(c - psz * 0.55, psz * 1.1), Color("ff9a2a"), 0.16 * hf + 0.05 * sin(t_anim * 4.0))
			for i in range(16):
				var h := fmod(float(i) * 0.6180339, 1.0)
				var life := fmod(t_anim * (0.5 + h * 0.6) + h * 3.0, 1.0)
				var ang := h * TAU + i
				var p := c + Vector2(cos(ang) * psz.x * 0.40, sin(ang) * psz.y * 0.30) + Vector2(sin(t_anim * 5.0 + i) * 6.0, -life * psz.y * 0.34)
				draw_circle(p, 2.6 * (1.0 - life) + 0.6, Color(1.0, 0.72 + 0.2 * h, 0.25, (1.0 - life) * hf))

func _draw_pour(c: Vector2, psz: Vector2, col: Color) -> void:
	var k := float(anim.pour)
	var a := minf(1.0, sin(k * PI) * 1.6)
	var top := c + Vector2(psz.x * 0.08, -psz.y * 0.75)
	var pts := PackedVector2Array()
	for i in range(16):
		var u := i / 15.0
		pts.append(top.lerp(c, u) + Vector2(sin(u * 9.0 + t_anim * 18.0) * 3.0 * u - (1.0 - u) * (1.0 - u) * -30.0, 0))
	draw_polyline(pts, Color(col.r, col.g, col.b, a), 13.0, true)
	draw_polyline(pts, Color(1.0, 0.8, 0.45, a * 0.7), 3.0, true)
	draw_circle(c, 16.0 * a, Color(col.r, col.g, col.b, a * 0.8))

func _draw_heat_surface(c: Vector2, psz: Vector2) -> void:
	# 油紋隨油溫：冷油靜止反光 → 熱油細密波紋 → 過熱冒煙警告
	if not (S.get("oil", false) or ((DishesNew.has(S.dish) or (DishesPlus.has(S.dish) and S.dish != "brulee")) and S.food)) or S.dish == "chicken":
		return
	var pan: float = S.pan
	var hot: float = clampf((pan - 80.0) / 110.0, 0.0, 1.0)
	var rx := psz.x * 0.33
	var ry := psz.y * 0.27
	var n := int(3 + hot * 26)
	for i in range(n):
		var h := fmod(float(i) * 0.6180339, 1.0)
		var h2 := fmod(float(i) * 0.7548776, 1.0)
		var ph := fmod(t_anim * (0.4 + hot * 1.8) + h2, 1.0)
		var p := c + Vector2(cos(h * TAU) * rx * sqrt(h2), sin(h * TAU) * ry * sqrt(h2) + psz.y * 0.03)
		var rad := 3.0 + ph * (10.0 + 6.0 * (1.0 - hot))
		draw_arc(p, rad, 0.0, TAU, 14, Color(1.0, 0.93, 0.62, (1.0 - ph) * (0.16 + 0.34 * hot)), 1.5)
	if pan > 212.0:
		var fl := 0.5 + 0.5 * sin(t_anim * 12.0)
		var w := Vector2(c.x, c.y - psz.y * 0.34)
		draw_cpoly(PackedVector2Array([w + Vector2(0, -26), w + Vector2(26, 20), w + Vector2(-26, 20)]), Color(1.0, 0.35 + 0.35 * fl, 0.1, 0.95))
		txt_center("!", Rect2(w.x - 20, w.y - 18, 40, 38), 32, Color.WHITE, 6)

func _draw_particles(center: Vector2, psz: Vector2, ceil_y: float) -> void:
	var smoke: Texture2D = tex["fx_smoke"]
	for p in particles:
		var pp := center + Vector2(p.x * psz.x, p.y * psz.y - psz.y * 0.05)
		var life: float = p.life
		var age: float = p.get("age", 1.0)
		var fin := clampf(age * 2.5, 0.0, 1.0)
		match p.k:
			"steam", "smoke":
				var is_smoke: bool = p.k == "smoke"
				var sz: float = psz.x * (0.30 if is_smoke else 0.22) * p.s * (1.8 - life * 0.8)
				pp.x += sin(age * 2.4 + p.s * 7.0) * psz.x * 0.03
				# 煙霧往上淡出，永遠不蓋到上方標題與教學提示
				var head := clampf((pp.y - sz * 0.5 - ceil_y) / (psz.y * 0.22), 0.0, 1.0)
				var col := Color(1, 1, 1)
				var a := 0.26
				if is_smoke:
					var dk: float = p.get("dk", 0.5)
					col = Color(0.86, 0.86, 0.86).lerp(Color(0.22, 0.20, 0.19), dk)
					a = 0.34
				col.a = a * minf(life * 1.5, 1.0) * fin * head
				if col.a < 0.01:
					continue
				draw_set_transform(pp, p.s * 9.0 + age * (0.35 if p.s > 0.8 else -0.35), Vector2.ONE)
				draw_texture_rect(smoke, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, col)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"oil":
				draw_circle(pp, psz.x * 0.007 * p.s, Color(1.0, 0.85, 0.35, 0.9 * life))
			"bubble":
				var ba := 0.75 * minf(life * 2.0, 1.0) * fin
				draw_circle(pp, psz.x * 0.009 * p.s, Color(1.0, 0.95, 0.7, ba))
				draw_circle(pp + Vector2(-psz.x * 0.003, -psz.x * 0.003), psz.x * 0.003 * p.s, Color(1, 1, 1, ba))
			"butter":
				draw_circle(pp, psz.x * 0.010 * p.s, Color(1.0, 0.95, 0.65, 0.7 * life * fin))

func _draw_knob(c: Vector2, r: float) -> void:
	var ang := -2.35 + float(fx.knob) / 4.0 * 4.7
	draw_circle(c + Vector2(0, 3), r, Color(0, 0, 0, 0.35))
	draw_circle(c, r, Color(0.18, 0.17, 0.17))
	draw_circle(c, r * 0.86, Color(0.32, 0.31, 0.33))
	draw_circle(c, r * 0.70, Color(0.12, 0.12, 0.13))
	# 刻度
	for i in range(5):
		var a := -2.35 + i / 4.0 * 4.7
		var p1 := c + Vector2(cos(a), sin(a)) * r * 0.90
		var p2 := c + Vector2(cos(a), sin(a)) * r * 1.0
		draw_line(p1, p2, Color(1, 0.9, 0.6, 0.9), 2.0)
	var d := Vector2(cos(ang), sin(ang))
	draw_line(c + d * r * 0.15, c + d * r * 0.66, Color(1.0, 0.82, 0.25), r * 0.16)
	draw_circle(c, r * 0.14, Color(0.85, 0.7, 0.3))

func _ease_out_cubic(x: float) -> float:
	var u := 1.0 - clampf(x, 0.0, 1.0)
	return 1.0 - u * u * u

func _draw_spatula_sweep(center: Vector2, psz: Vector2, sw: float, flipping: bool) -> void:
	var t: Texture2D = tex["icon_spatula"]
	var vis := sin(clampf(sw, 0.0, 1.0) * PI)
	var slide := (1.0 - _ease_out_cubic(minf(sw * 2.0, 1.0))) * psz.x * 0.6
	var back := maxf(sw * 2.0 - 1.0, 0.0) * psz.x * 0.7
	var pos := center + Vector2(psz.x * 0.30 + slide + back, psz.y * (0.22 - (sin(sw * PI) * 0.18 if flipping else 0.05)))
	var size := psz.x * 0.34
	var tsz := t.get_size()
	var s2 := size / maxf(tsz.x, tsz.y)
	var ang := -0.35 + sin(sw * PI) * 0.45 - (0.25 if flipping else 0.0)
	draw_set_transform(pos, ang, Vector2.ONE)
	draw_texture_rect(t, Rect2(-tsz * s2 * 0.5, tsz * s2), false, Color(1, 1, 1, clampf(vis * 1.4, 0, 1)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_spatula(c: Vector2, L: float, flip: float) -> void:
	var ang := -0.5 - sin(flip * PI) * 0.5
	var dir := Vector2(cos(ang), sin(ang))
	var n := Vector2(-dir.y, dir.x)
	var head := c - dir * L * 0.1
	var pts := PackedVector2Array([head + n * L * 0.16, head - n * L * 0.16, head - dir * L * 0.34 - n * L * 0.13, head - dir * L * 0.34 + n * L * 0.13])
	draw_cpoly(pts, Color(0.75, 0.76, 0.80, 0.95))
	draw_line(head + dir * L * 0.05, head + dir * L * 0.9, Color(0.25, 0.15, 0.10), L * 0.06)

func _draw_oil_sheen(c: Vector2, rx: float, ry: float, pouring: float) -> void:
	var p := _smooth(pouring)
	var grow := 0.55 + 0.45 * p
	var pts := PackedVector2Array()
	for i in range(48):
		var a := i / 48.0 * TAU
		var wob := 1.0 + 0.035 * sin(a * 3.0 + t_anim * 2.2) + 0.02 * sin(a * 5.0 - t_anim * 3.1)
		pts.append(c + Vector2(cos(a) * rx * grow * wob, sin(a) * ry * grow * wob))
	draw_radial(c, pts, Color(1.0, 0.86, 0.35, 0.30 * p))
	# 流動高光
	var hp := PackedVector2Array()
	var hc := c + Vector2(-rx * 0.3 + sin(t_anim * 1.3) * rx * 0.06, -ry * 0.35)
	for i in range(24):
		var a := i / 24.0 * TAU
		hp.append(hc + Vector2(cos(a) * rx * 0.35, sin(a) * ry * 0.22))
	draw_radial(hc, hp, Color(1, 1, 0.9, 0.30 * p))
	# 細小波紋圈
	for k in range(2):
		var ph := fmod(t_anim * 0.45 + k * 0.5, 1.0)
		var ring := PackedVector2Array()
		for i in range(40):
			var a := i / 40.0 * TAU
			ring.append(c + Vector2(cos(a) * rx * grow * ph, sin(a) * ry * grow * ph))
		draw_polyline(ring, Color(1, 1, 0.85, 0.22 * p * (1.0 - ph)), 2.0, true)

func _draw_butter(c: Vector2, s: float, melt: float) -> void:
	var h := s * 0.7 * (1.0 - melt * 0.75)
	var w := s * (1.0 + melt * 1.2)
	rr(Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h), Color(1.0, 0.92, 0.55, 0.95 - melt * 0.35), h * 0.3, Color(0.85, 0.7, 0.3, 0.8), 2)

func _draw_bg_layer() -> void:
	if screen != "play" or S.is_empty():
		return
	var t: Texture2D = tex["bg_kitchen_stove"]
	var ts := t.get_size()
	var sc: float = maxf(VS.x / ts.x, VS.y / ts.y)
	bg_layer.draw_texture_rect(t, Rect2((VS - ts * sc) * 0.5, ts * sc), false)
	if flame_p.is_empty():
		return
	var c: Vector2 = flame_p.c
	var w: float = flame_p.w
	var h: float = flame_p.h
	# 鍋底陰影與爐座，讓藍焰在淺色流理台上也清楚
	var g: Texture2D = tex["fx_glow"]
	bg_layer.draw_texture_rect(g, Rect2(c.x - w * 0.70, c.y - h * 0.36, w * 1.40, h * 0.60), false, Color(0, 0, 0, 0.72))
	_draw_flames(bg_layer, false)

func _draw_glow_layer() -> void:
	if screen != "play" or S.is_empty() or flame_p.is_empty():
		return
	_draw_flames(glow_layer, true)

func _draw_flames(ci: CanvasItem, additive: bool) -> void:
	var fl: float = fx.flame
	if fl < 0.02:
		return
	var sizes := [0.0, 0.55, 0.75, 0.98, 1.3]
	var i0 := clampi(int(floor(fl)), 0, 4)
	var i1 := mini(i0 + 1, 4)
	var size: float = lerpf(sizes[i0], sizes[i1], fl - i0)
	var alpha := clampf(fl * 1.5, 0.0, 1.0)
	var c: Vector2 = flame_p.c
	var w: float = flame_p.w
	var h: float = flame_p.h
	if additive:
		var pulse := 0.92 + 0.08 * sin(t_anim * 13.0)
		ci.draw_texture_rect(tex["fx_glow"], Rect2(c.x - w * 0.62, c.y - h * 0.28, w * 1.24, h * 0.46), false, Color(0.10, 0.28, 0.85, 0.42 * alpha * pulse * minf(size, 1.0)))
	var tongue: Texture2D = tex["fx_flame_core" if additive else "fx_flame"]
	var n := 17
	for i in range(n):
		var u := float(i) / (n - 1)
		var ang := lerpf(-0.10, PI + 0.10, u)
		var base := c + Vector2(cos(ang) * w * 0.43, sin(ang) * h * 0.17 - h * 0.10)
		var flick := 0.86 + 0.11 * sin(t_anim * 11.0 + i * 1.7) + 0.06 * sin(t_anim * 23.0 + i * 2.9) + 0.04 * sin(t_anim * 37.0 + i * 0.7)
		var fh := h * 0.21 * size * flick
		var fw := w * 0.092 * (0.75 + 0.35 * size) * (0.95 + 0.05 * sin(t_anim * 17.0 + i))
		var lean := cos(ang) * 0.38 + sin(t_anim * 6.0 + i * 1.3) * 0.08
		ci.draw_set_transform(base, lean, Vector2.ONE)
		ci.draw_texture_rect(tongue, Rect2(-fw * 0.5, -fh, fw, fh * 1.14), false, Color(1, 1, 1, (0.85 if additive else 0.95) * alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)



# ---------- 溫度計 ----------
func _temp_range() -> Array:
	return [20.0, 250.0]

func _safe_zone() -> Array:
	# 教學模式標示的最佳鍋溫／油溫區間
	if DishesNew.has(S.dish):
		return DishesNew.zone(S)
	if DishesPlus.has(S.dish):
		return DishesPlus.zone(S)
	match S.dish:
		"egg": return [125.0, 175.0]
		"steak":
			if S.flips == 0 or not S.butter: return [195.0, 220.0] if not S.butter else [150.0, 185.0]
			return [145.0, 180.0]
		"scramble": return [120.0, 165.0]
		"greens": return [170.0, 210.0]
		"chicken":
			if S.food and S.core > 70.0: return [183.0, 197.0]
			return [155.0, 175.0]
		"salmon": return [140.0, 170.0]
		"gyoza":
			if S.water > 0.03: return [100.0, 118.0]
			return [165.0, 200.0]
	return [140.0, 180.0]

func _gauge_status(zone: Array) -> Dictionary:
	var lo_z := float(zone[0])
	var hi_z := float(zone[1])
	var danger_t := hi_z + 10.0
	var burning := false
	if DishesNew.has(S.dish):
		var c := DishesNew.cur(S)
		if not c.is_empty():
			danger_t = minf(float(c.burn), hi_z + 12.0)
		burning = DishesNew.danger(S)
	elif DishesPlus.has(S.dish):
		if S.dish == "brulee":
			danger_t = hi_z + 8.0
		else:
			danger_t = minf(215.0, hi_z + 10.0)
		burning = DishesPlus.danger(S)
	else:
		var cap := 225.0 if S.dish == "steak" else 210.0
		danger_t = minf(cap, hi_z + 10.0)
		var lv := V23.levels(S)
		burning = lv.size() > 2 and float(lv[2]) >= 0.55
	# The inclusive upper end of the safe zone is still safe (e.g. greens at 210 C).
	if danger_t <= hi_z:
		danger_t = minf(hi_z + 5.0, 250.0)
	# Already burning food above its safe zone is dangerous on both text and bar.
	if burning:
		danger_t = hi_z + 0.0001
	var status := ""
	var scol := Color.WHITE
	if S.pan >= danger_t or (burning and S.pan > hi_z):
		status = "危險"; scol = Color("ff5a4a")
	elif S.pan >= lo_z and S.pan <= hi_z:
		status = "安全"; scol = Color("6dff7f")
	elif S.pan < lo_z:
		status = "偏低"; scol = Color("8fd0ff")
	else:
		status = "偏高"; scol = Color("ffb04a")
	var over: bool = status == "危險"
	if mode != "tutorial" and not over:
		status = HEAT_NAMES[S.heat]
		scol = Color.WHITE
	return {"status": status, "scol": scol, "over": over, "danger_t": danger_t}

func _draw_horizontal_gauge(r: Rect2) -> void:
	_steel(r, 0.6)
	var title := "油溫" if S.dish == "chicken" else "鍋溫"
	var zone := _safe_zone()
	var gs := _gauge_status(zone)
	var status: String = gs.status
	var scol: Color = gs.scol
	var inner := r.size.x - 28.0
	var fs := 26 if r.size.y < 72.0 else 30
	var left := Rect2(r.position.x + 14, r.position.y + 3, inner * 0.38, r.size.y * 0.54)
	var mid := Rect2(left.end.x, left.position.y, inner * 0.24, left.size.y)
	var right := Rect2(mid.end.x, left.position.y, inner * 0.38, left.size.y)
	var tf := _fit(tr_(title), fs, left.size.x - 10, 14)
	txt_center(title, left, tf, Color.WHITE, 4)
	var value := "%d°C" % int(round(S.pan))
	txt_center(value, mid, _fit(value, fs, mid.size.x - 10, 14), Color("ffe08a"), 4)
	var status_text := tr_(status)
	if mode == "tutorial":
		status_text += "  " + tr_(HEAT_NAMES[S.heat])
	var sf := _fit(status_text, fs, right.size.x - 10, 14)
	txt_center(status_text, right, sf, scol, 4)
	var bar := Rect2(r.position.x + 18, r.position.y + r.size.y * 0.62, r.size.x - 36, maxf(12.0, r.size.y * 0.24))
	var segs := 32
	for i in range(segs):
		draw_rect(Rect2(bar.position.x + bar.size.x * float(i) / segs, bar.position.y, bar.size.x / segs + 1, bar.size.y), _temp_color_at(lerpf(20.0, 250.0, (float(i) + 0.5) / segs), zone, float(gs.danger_t)))
	draw_rect(bar, Color(1,1,1,0.7), false, 2)
	var lo: float = _temp_range()[0]
	var hi: float = _temp_range()[1]
	var z0 := bar.position.x + bar.size.x * clampf((zone[0] - lo) / (hi - lo), 0, 1)
	var z1 := bar.position.x + bar.size.x * clampf((zone[1] - lo) / (hi - lo), 0, 1)
	draw_rect(Rect2(z0, bar.position.y - 2, z1 - z0, bar.size.y + 4), Color("ffe27a"), false, 3)
	var mx := bar.position.x + bar.size.x * clampf((S.pan - lo) / (hi - lo), 0, 1)
	draw_line(Vector2(mx, bar.position.y - 5), Vector2(mx, bar.end.y + 5), Color.BLACK, 8)
	draw_line(Vector2(mx, bar.position.y - 5), Vector2(mx, bar.end.y + 5), Color.WHITE, 4)
	var over: bool = gs.over
	if over:
		var pulse := 0.5 + 0.5 * sin(t_anim * 6.0)
		rr(r.grow(-3), Color(1.0, 0.3, 0.05, 0.10 + 0.15 * pulse), 16, Color(1.0, 0.45 * pulse + 0.15, 0.05, 0.95), 5)
	var labels := [[tr_(title), tf, left.size.x], [value, fs, mid.size.x], [status_text, sf, right.size.x]]
	var worst := 0.0
	var worst_w := 0.0
	var worst_avail := left.size.x
	for l in labels:
		var lw := _tw(str(l[0]), int(l[1])) + 8.0
		if lw - float(l[2]) >= worst or worst_w == 0.0:
			worst = lw - float(l[2])
			worst_w = lw
			worst_avail = float(l[2])
	gauge_qa = {"rect": [r.position.x, r.position.y, r.size.x, r.size.y], "label": tr_(title),
		"label_w": _tw(tr_(title), tf) + 8.0, "label_fs": tf, "bar_h": bar.size.y, "bar": true,
		"compact": true, "horizontal": true, "status": status, "color": scol.to_html(false),
		"over": over, "pan": S.pan, "zone": zone, "danger_t": float(gs.danger_t),
		"all_labels_fit": worst <= 0.5, "worst_w": worst_w, "worst_avail": worst_avail}

func _draw_gauge(r: Rect2) -> void:
	if r.size.x <= 0:
		return
	if r.size.x > r.size.y * 2.0:
		_draw_horizontal_gauge(r)
		return
	var port := layout_kind == "port"
	_steel(r, 0.6)
	var title := "油溫" if S.dish == "chicken" else "鍋溫"
	var tfs := int(clampf(r.size.x * 0.32, 26, 34))
	# 標題（含描邊）必須留在面板內：英文「Pan Temp」「Oil Temp」較長，放不下就縮小字級
	var label_w := r.size.x - 14.0
	tfs = _fit(tr_(title), tfs, label_w, 14)
	var vfs := int(clampf(r.size.x * 0.28, 26, 32))
	var sfs := int(clampf(r.size.x * 0.28, 27, 32))
	# Short panel (many action buttons): use a compact layout so the bar and status stay visible
	var compact := r.size.y < tfs * 1.4 + vfs * 1.5 + vfs * 2.6 + 64.0
	var title_h := tfs * 1.3
	var val_h := vfs * 1.3
	var title_y := r.position.y + 4.0
	var val_y := r.position.y + tfs * 1.4
	var top := r.position.y + tfs * 1.4 + vfs * 1.5
	var bot := r.end.y - vfs * 2.6
	if compact:
		tfs = mini(tfs, 24)
		tfs = _fit(tr_(title), tfs, label_w, 14)
		vfs = mini(vfs, 24)
		sfs = 22
		title_h = tfs * 1.15
		val_h = vfs * 1.15
		title_y = r.position.y + 2.0
		val_y = title_y + title_h
		top = val_y + val_h + 6.0
		bot = r.end.y - (sfs * 1.2 + 6.0)
	txt_center(title, Rect2(r.position.x, title_y, r.size.x, title_h), tfs, Color.WHITE, 4)
	txt_center("%d°C" % int(round(S.pan)), Rect2(r.position.x, val_y, r.size.x, val_h), vfs, Color("ffe08a"), 5)
	var bw := clampf(r.size.x * 0.26, 18, 40)
	var bx := r.position.x + r.size.x * (0.30 if not port else 0.5) - bw * 0.5
	var bh := bot - top
	gauge_qa = {"rect": [r.position.x, r.position.y, r.size.x, r.size.y], "label": tr_(title),
		"label_w": _tw(tr_(title), tfs) + 8.0, "label_fs": tfs, "bar_h": bh, "bar": bh >= 30.0, "compact": compact, "status": ""}
	if bh < 30:
		return
	var zone := _safe_zone()
	var gs := _gauge_status(zone)
	var segs := 24
	for i in range(segs):
		var f := 1.0 - (float(i) + 0.5) / segs
		var col := _temp_color_at(lerpf(20.0, 250.0, f), zone, float(gs.danger_t))
		draw_rect(Rect2(bx, top + bh * float(i) / segs, bw, bh / segs + 1), col)
	draw_rect(Rect2(bx, top, bw, bh), Color(1, 1, 1, 0.7), false, 2)
	var lo: float = _temp_range()[0]
	var hi: float = _temp_range()[1]
	var frac := clampf((S.pan - lo) / (hi - lo), 0, 1)
	var my := bot - bh * frac
	# 安全區
	var zpl := 0.5 + 0.5 * sin(t_anim * 6.0)
	var over: bool = gs.over
	if over:
		rr(r.grow(-3), Color(1.0, 0.3 + 0.25 * zpl, 0.05, 0.10 + 0.22 * zpl), 16, Color(1.0, 0.45 * zpl + 0.15, 0.05, 0.95), 5)
	var zz1 := bot - bh * clampf((zone[1] - lo) / (hi - lo), 0, 1)
	var zz0 := bot - bh * clampf((zone[0] - lo) / (hi - lo), 0, 1)
	_glow(Rect2(bx - 30, zz1 - 16, bw + 60, zz0 - zz1 + 32), Color("ffc21a"), 0.30 + 0.35 * zpl)
	draw_rect(Rect2(bx - 8, zz1 - 2, bw + 16, zz0 - zz1 + 4), Color(1.0, 0.85, 0.25, 0.6 + 0.4 * zpl), false, 3)
	if mode == "tutorial":
		var z1 := bot - bh * clampf((zone[1] - lo) / (hi - lo), 0, 1)
		var z0 := bot - bh * clampf((zone[0] - lo) / (hi - lo), 0, 1)
		draw_rect(Rect2(bx - 6, z1, bw + 12, z0 - z1), Color(0.3, 1.0, 0.4, 0.28))
		draw_rect(Rect2(bx - 6, z1, bw + 12, z0 - z1), Color("ffe27a"), false, 2)
	# 指針
	var px := bx + bw + 4
	draw_cpoly(PackedVector2Array([Vector2(px, my - 10), Vector2(px + 16, my), Vector2(px, my + 10)]), Color.WHITE)
	draw_line(Vector2(bx - 6, my), Vector2(bx + bw + 4, my), Color.WHITE, 4)
	# 狀態字
	var status: String = gs.status
	var scol: Color = gs.scol
	gauge_qa["status"] = status
	gauge_qa["color"] = scol.to_html(false)
	gauge_qa["over"] = over
	gauge_qa["pan"] = S.pan
	gauge_qa["zone"] = zone
	gauge_qa["danger_t"] = float(gs.danger_t)
	if compact:
		var cfs := _fit(tr_(status), sfs, label_w, 14)
		txt_center(status, Rect2(r.position.x, r.end.y - sfs * 1.2 - 4.0, r.size.x, sfs * 1.2), cfs, scol, 4)
	else:
		txt_center(status, Rect2(r.position.x, r.end.y - sfs * 2.3, r.size.x, sfs * 1.3), sfs, scol, 5)
		txt_center(HEAT_NAMES[S.heat] if mode == "tutorial" else "", Rect2(r.position.x, r.end.y - sfs * 1.15, r.size.x, sfs * 1.1), maxi(int(sfs * 0.85), 24), Color("ffe9b0"), 4)

# Colour each part of the bar for this dish and phase.
func _temp_color_at(temp: float, zone: Array, danger_t: float) -> Color:
	if temp >= danger_t:
		return Color("f02a1a")
	if temp < float(zone[0]):
		return Color("3a9be0")
	if temp <= float(zone[1]):
		return Color("35c46a")
	return Color("ffb04a")

func _temp_color(f: float) -> Color:
	if f < 0.25: return Color("3a7bff").lerp(Color("35c46a"), f / 0.25)
	if f < 0.5: return Color("35c46a").lerp(Color("f2d23a"), (f - 0.25) / 0.25)
	if f < 0.75: return Color("f2d23a").lerp(Color("ff8a2a"), (f - 0.5) / 0.25)
	return Color("ff8a2a").lerp(Color("f02a1a"), (f - 0.75) / 0.25)

# ---------- 大廚與氣泡 ----------
func _bubble_lines(text: String, size: Vector2, padded := false) -> Dictionary:
	var fs := int(clampf(minf(size.x, size.y) * 0.25, 28, 36))
	var lines := wrap_lines(text, fs, size.x - 28)
	var pad := 18.0 if padded else 10.0
	while lines.size() * fs * 1.22 > size.y - pad and fs > 22:
		fs -= 1
		lines = wrap_lines(text, fs, size.x - 28)
	return {"fs": fs, "lines": lines, "fits": lines.size() * fs * 1.22 <= size.y - pad}

func _draw_chef(cr: Rect2, br: Rect2) -> void:
	var breath := sin(t_anim * 1.8)
	var sp: float = fx.speak
	var talk_bounce := absf(sin(t_anim * 9.0)) * 6.0 * sp
	var bob := breath * 4.0 - talk_bounce
	var scl := Vector2(1.0 + breath * 0.008, 1.0 + breath * 0.016 + sp * 0.012 * absf(sin(t_anim * 9.0)))
	var mix: float = fx.chef_mix
	var e := _ease_out_back(mix)
	var pivot := Vector2(cr.get_center().x, cr.end.y)
	var base_off := Vector2(0, bob)
	# 舊表情淡出
	if mix < 1.0 and fx.chef_prev != "":
		var k_old := 1.0 - _smooth(mix)
		draw_set_transform(pivot + base_off + Vector2(0, V24.chef_bob(self)), V24.chef_rot(self), scl * (1.0 + 0.03 * _smooth(mix)))
		draw_tex_fit(chef_texture_for(fx.chef_prev), Rect2(cr.position - pivot, cr.size), Color(1, 1, 1, k_old))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var pop := 0.94 + 0.06 * e if mix < 1.0 else 1.0
	draw_set_transform(pivot + base_off + Vector2(0, V24.chef_bob(self)), V24.chef_rot(self), scl * pop)
	draw_tex_fit(chef_texture_for(fx.chef_cur), Rect2(cr.position - pivot, cr.size), Color(1, 1, 1, _smooth(minf(mix * 1.6, 1.0)) if mix < 1.0 else 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var persona: String = save.get("persona", "toxic")
	if persona == "mute" or bubble_text == "" or (bubble_t <= 0.0 and screen != "result"):
		return
	ui["bubble"] = br
	var bi: float = fx.bubble_in
	var bs := 0.6 + 0.4 * _ease_out_back(bi) if bi < 1.0 else 1.0
	var fade_out := 1.0
	if screen != "result" and bubble_t < 0.35:
		fade_out = clampf(bubble_t / 0.35, 0.0, 1.0)
		bs *= 0.92 + 0.08 * fade_out
	var banchor := Vector2(br.end.x - br.size.x * 0.18, br.end.y)
	draw_set_transform(banchor, 0.0, Vector2(bs, bs))
	var lb := Rect2(br.position - banchor, br.size)
	var al := clampf(bi * 2.0, 0.0, 1.0) * fade_out
	rr(Rect2(lb.position + Vector2(0, 5), lb.size), Color(0, 0, 0, 0.3 * al), 26)
	rr(lb, Color(1, 1, 1, 0.96 * al), 26, Color(0.227, 0.165, 0.102, al), 4)
	var tail_x := lb.end.x - lb.size.x * 0.18
	# Keep the speech tail off the horizontal temperature strip; point it toward the chef instead
	if screen == "play" and layout_kind != "land" and ui.has("gauge") and br.end.y + 24.0 > (ui["gauge"] as Rect2).position.y:
		var mid := lb.get_center().y
		var reach := clampf(cr.position.x - br.end.x + 2.0, 6.0, 16.0)
		draw_cpoly(PackedVector2Array([Vector2(lb.end.x - 3, mid - 10), Vector2(lb.end.x - 3, mid + 10), Vector2(lb.end.x + reach, mid + 2)]), Color(1, 1, 1, 0.96 * al))
	elif screen == "result" and cr.get_center().x > br.end.x:
		# 結算畫面的對話框指向右側大廚，避免蓋住下方按鈕
		var mid := lb.get_center().y
		draw_cpoly(PackedVector2Array([Vector2(lb.end.x - 3, mid - 12), Vector2(lb.end.x - 3, mid + 12), Vector2(lb.end.x + 16, mid + 2)]), Color(1, 1, 1, 0.96 * al))
	else:
		draw_cpoly(PackedVector2Array([Vector2(tail_x, lb.end.y - 2), Vector2(tail_x + 26, lb.end.y - 2), Vector2(tail_x + 30, lb.end.y + 24)]), Color(1, 1, 1, 0.96 * al))
	var padded := screen == "play" and layout_kind != "land"
	var bl := _bubble_lines(bubble_text, br.size, padded)
	var fs: int = bl.fs
	var lines: Array = bl.lines
	bubble_qa = {"fs": fs, "lines": lines, "fits": bl.fits, "width": br.size.x, "height": br.size.y}
	var lh := fs * 1.22
	var yy := lb.position.y + (lb.size.y - lh * lines.size()) * 0.5 + fs * 0.95
	for ln in lines:
		txt(ln, Vector2(lb.position.x + 14, yy), fs, Color(0.1, 0.1, 0.1, al), br.size.x - 28, HORIZONTAL_ALIGNMENT_CENTER)
		yy += lh
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# =====================================================================
# 結算畫面
# =====================================================================
func _result_image() -> Texture2D:
	if result.has("img"):
		return tex[result.img]
	var d: String = result.dish
	var v: String = result.visual
	var rs := " ".join(result.reasons)
	if v == "perfect":
		return tex["plated_" + d]
	if d == "steak":
		if "外焦內生" in rs:
			return tex["plated_steak_outraw"]
		if v == "burnt" or "焦黑" in rs or result.look_text == "表面焦黑":
			return tex["plated_steak_burnt"]
		if v == "raw":
			return tex["plated_steak_rare"]
		return tex["steak_light_butter" if not "奶油蒜頭都沒下" in rs else "steak_light"]
	if d == "salmon":
		if "外焦內生" in rs:
			return tex["plated_salmon_outraw"]
		if v == "burnt":
			return tex["plated_salmon_burnt"]
		if float(result.get("core", 100.0)) < 50.0:
			return tex["plated_salmon_raw"]
		if float(result.get("skin", 1.0)) < 0.75:
			return tex["plated_salmon_soggy"]
		if float(result.get("core", 0.0)) > 63.0:
			return tex["plated_salmon_dry"]
		return tex["plated_salmon"]
	if d == "gyoza":
		if v == "burnt":
			return tex["plated_gyoza_burnt"]
		if float(result.get("filling", 1.0)) < 0.9:
			return tex["plated_gyoza_raw"]
		if result.look_text == "濕軟沒冰花" or result.look_text == "黏鍋破皮":
			return tex["plated_gyoza_soggy"]
		if result.look_text == "冰花偏深":
			return tex["plated_gyoza_dark"]
		return tex["plated_gyoza_soft"]
	if d == "chicken":
		# 切面必須和熟度一致：只有內部真的沒熟（core < 70）才給帶粉紅的切面
		var raw_inside := float(result.get("core", 100.0)) < 70.0
		if "外焦內生" in rs:
			return tex["plated_chicken_outraw"]
		if v == "burnt":
			return tex["plated_chicken_burnt"]
		if "吸油" in rs:
			return tex["plated_chicken_soggyraw" if raw_inside else "plated_chicken_soggy"]
		if raw_inside:
			return tex["plated_chicken_raw"]
		if v == "raw":
			return tex["plated_chicken_pale"]   # 已熟透，只是外皮偏淡
		return tex["chicken_light"]
	if v == "raw":
		return tex["plated_" + d + "_raw"]
	if v == "burnt":
		return tex["plated_" + d + "_burnt"]
	# over
	if d == "greens" and "出水" in rs:
		return tex["greens_2"]
	return tex[d + "_light"]

func _score_row(label: String, stars: int, lx: float, y: float, lw: float, cfs: int, paint: bool) -> float:
	# 窄螢幕（iPhone SE）放不下時，先縮小星星、再縮字級，維持單行不換行
	var sr := cfs * 0.46
	var fs := cfs
	var tw := _tw(label, fs)
	if tw + sr * 10.4 + 16 > lw:
		sr = cfs * 0.36
		while fs > 18 and tw + sr * 10.4 + 10 > lw:
			fs -= 1
			tw = _tw(label, fs)
	var star_w := sr * 10.4
	if tw + star_w + 10 <= lw:
		if paint:
			txt(label, Vector2(lx, y + cfs), fs, Color("1a1a1a"))
			_draw_stars(Vector2(lx + lw - star_w + sr, y + cfs * 0.62), sr, stars)
		return y + cfs * 1.45
	var lines := wrap_lines(label, cfs, lw)
	for ln in lines:
		if paint:
			txt(ln, Vector2(lx, y + cfs), cfs, Color("1a1a1a"))
		y += cfs * 1.22
	if paint:
		_draw_stars(Vector2(lx + lw - star_w + sr, y + sr), sr, stars)
	return y + sr * 2 + 8

# 料理評價卡：paint=false 時只量高度，回傳卡片需要的高度
func _result_card(card: Rect2, cfs: int, paint: bool) -> float:
	var grade: String = result.grade
	if paint:
		rr(Rect2(card.position + Vector2(0, 6), card.size), Color(0, 0, 0, 0.35), 28)
		rr(card.grow(5), Color("7a140c"), 32, Color("ffd66e"), 4)
		rr(card, Color(0.98, 0.95, 0.88, 0.98), 26, Color("c9a25a"), 4)
	var badge_r := cfs * (1.25 if layout_kind == "port" else 1.45)
	var bc := Vector2(card.position.x + badge_r + 16, card.position.y + badge_r + 10)
	if paint:
		var gcol: Color = {"S": Color("f2b81a"), "A": Color("d8d8e0"), "B": Color("c98a4b"), "失敗": Color("8a8a8a")}[grade]
		draw_circle(bc, badge_r, Color("6b4a12"))
		draw_circle(bc, badge_r * 0.86, gcol)
		txt_center(grade, Rect2(bc.x - badge_r, bc.y - badge_r, badge_r * 2, badge_r * 2), int(badge_r * (1.25 if grade != "失敗" else 0.68)), Color("4a2c00") if grade != "失敗" else Color.WHITE, 0)
		txt("◆ 料理評價 ◆", Vector2(bc.x + badge_r + 8, bc.y + cfs * 0.45), int(cfs * 1.25), Color("5a3a10"), card.end.x - bc.x - badge_r - 20, HORIZONTAL_ALIGNMENT_CENTER)
	var y := card.position.y + badge_r * 2 + 18
	var lx := card.position.x + 18
	var lw := card.size.x - 36
	for ln in wrap_lines("熟度：%s / %d%%" % [result.done_text, int(round(result.doneness))], cfs, lw):
		if paint:
			txt(ln, Vector2(lx, y + cfs), cfs, Color("1a1a1a"))
		y += cfs * 1.3
	y += 4
	if paint:
		var bar := Rect2(lx, y, lw, cfs * 0.5)
		rr(bar, Color(0, 0, 0, 0.18), bar.size.y * 0.5)
		rr(Rect2(bar.position, Vector2(maxf(bar.size.x * result.doneness / 100.0, bar.size.y), bar.size.y)), Color("3fbf4a"), bar.size.y * 0.5)
	y += cfs * 0.5 + 8
	y = _score_row("火候控制：%s" % _score_word(result.heat), int(result.stars_heat), lx, y, lw, cfs, paint)
	y = _score_row("外觀色澤：%s" % result.look_text, int(result.stars_look), lx, y, lw, cfs, paint)
	var dfs := maxi(int(cfs * 0.9), 22)
	var col := Color("1f6b2a") if grade in ["S", "A"] else Color("a3201a")
	var shown := 0
	for rs in result.reasons:
		if shown >= 4:
			break
		shown += 1
		for ln in wrap_lines("・" + str(rs), dfs, lw):
			if paint:
				txt(ln, Vector2(lx, y + dfs), dfs, col)
			y += dfs * 1.22
	return y - card.position.y + 14

func _draw_result_photo(full_r: Rect2) -> void:
	var img_r := V24.photo_rect(self, full_r)
	var it := _result_image()
	var rt: float = clampf(float(fx.result_t) / 0.55, 0.0, 1.0)
	var rsc := (0.7 + 0.3 * _ease_out_back(rt)) * V23.result_zoom(self)   # v2.3 擺盤特寫
	var ptx: Transform2D = V24.plate_transform(self, img_r, it, rsc)
	rsc = ptx.x.x
	var ts := it.get_size() if it != null else img_r.size
	var fit_sc := minf(img_r.size.x / maxf(ts.x, 1.0), img_r.size.y / maxf(ts.y, 1.0)) * rsc
	var dw := ts.x * fit_sc
	var dh := ts.y * fit_sc
	var shown := Rect2(ptx.origin.x - dw * 0.5, clampf(ptx.origin.y - dh * 0.5, img_r.position.y, img_r.end.y - dh), dw, dh)
	ui["dish_photo_rect"] = shown
	V24.draw_plate_back(self, img_r, shown)
	if it != null:
		draw_texture_rect(it, shown, false)
	if result.visual == "perfect":
		var smoke: Texture2D = tex["fx_smoke"]
		for i in range(3):
			var ph := fmod(t_anim * 0.35 + i * 0.33, 1.0)
			var sz := shown.size.x * (0.18 + 0.12 * ph)
			var pp := Vector2(shown.position.x + shown.size.x * (0.33 + 0.16 * i), shown.position.y + shown.size.y * (0.40 - 0.28 * ph))
			draw_texture_rect(smoke, Rect2(pp - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, 0.30 * sin(ph * PI)))

func _draw_result() -> void:
	draw_bg("bg_serving_table")
	draw_rect(Rect2(Vector2.ZERO, VS), Color(0.05, 0.02, 0.0, 0.25))
	var W := VS.x
	var H := VS.y
	var base: float = minf(W, H)
	var port := layout_kind == "port"
	var short_port := port and H < 1260.0
	var top_h := (54.0 if short_port else 60.0) if port else clampf(base * 0.085, 54, 68)
	var top_fs := (28 if short_port else 30) if port else int(clampf(top_h * 0.44, 24, 30))
	_btn("back", Rect2(8, 8, 84 if port else top_h * 1.5, top_h), "返回", Color("4a3a30"), top_fs + (3 if port else 0))
	var row2_h := 52.0 if short_port else 60.0
	if port:
		_controls_equal(8, 8 + top_h + (6.0 if short_port else 8.0), W - 16, row2_h, 29 if short_port else 31)   # 第二列：按鈕夠寬，大字不截斷
	else:
		_top_controls(W - 8, 8, top_h, top_fs)
	var bh := (78.0 if short_port else 92.0) if port else clampf(base * 0.12, 80, 100)
	var btn_y := H - bh - (10.0 if short_port else 12.0)
	var top := top_h + (14.0 if short_port else 18.0) + ((row2_h + (6.0 if short_port else 8.0)) if port else 0.0)
	var avail := btn_y - top - 8
	var img_r := Rect2()
	var card := Rect2()
	var chef_r := Rect2()
	var bub_r := Rect2()
	var cfs := 30
	var short_land := layout_kind == "land" and H < 640.0
	if port:
		# 上：成品圖；中：緊湊大字評價卡；下：大廚＋氣泡與大按鈕
		var cw := W - 16
		var need := _result_card(Rect2(8, top, cw, 0), cfs, false)
		var min_rest := 560.0 if short_port else 280.0
		var min_cfs := 22 if short_port else 24
		while need + min_rest > avail and cfs > min_cfs:
			cfs -= 1
			need = _result_card(Rect2(8, top, cw, 0), cfs, false)
		var rest := maxf(avail - need - 12, 220.0)
		var chef_h := clampf(rest * (0.41 if short_port else 0.44), 195 if short_port else 126, 310)
		if not short_port and result.has("order") and rest < 560.0:
			chef_h = maxf(126.0, chef_h - 24.0)
		var img_h := clampf(rest - chef_h, 220 if short_port else 120, 390)
		var spare := maxf(rest - chef_h - img_h, 0.0)
		img_r = Rect2(8, top + spare * 0.3, cw, img_h)
		card = Rect2(8, img_r.end.y + 6 + spare * 0.2, cw, need)
		var cy := card.end.y + 6
		var band := btn_y - cy - 6
		var chef_x := W * (0.56 if short_port else 0.60)
		chef_r = Rect2(chef_x, cy, W - chef_x - 4, band)
		bub_r = Rect2(8, cy + maxf(band - 190, 0) * 0.3, chef_x - 12, minf(band - 6, 190))
	else:
		var cx := W * 0.50
		var cw := W * 0.48
		if layout_kind == "square":
			cx = W * 0.43
			cw = W * 0.55
		elif short_land:
			cx = W * 0.31
			cw = W * 0.45
		var limit := avail if short_land else avail * 0.72
		var need := _result_card(Rect2(cx, top, cw, 0), cfs, false)
		while need > limit and cfs > 23:
			cfs -= 1
			need = _result_card(Rect2(cx, top, cw, 0), cfs, false)
		card = Rect2(cx, top, cw, need)
		if short_land:
			img_r = Rect2(8, top, cx - 18, avail)
			var rx := card.end.x + 10
			var rw := W - rx - 8
			bub_r = Rect2(rx, top, rw, avail * 0.46)
			chef_r = Rect2(rx, bub_r.end.y + 8, rw, avail - bub_r.size.y - 6)
		elif layout_kind == "square":
			img_r = Rect2(W * 0.01, top, cx - W * 0.02, avail * 0.6)
			var cy := maxf(card.end.y, img_r.end.y) + 10
			bub_r = Rect2(W * 0.03, cy, W * 0.64, minf(btn_y - cy - 12, 180))
			chef_r = Rect2(W * 0.70, card.end.y + 4, W * 0.28, btn_y - card.end.y - 8)
		else:
			img_r = Rect2(W * 0.02, top, W * 0.46, avail)
			var cy := card.end.y + 8
			bub_r = Rect2(W * 0.50, cy + 6, W * 0.27, minf(btn_y - cy - 20, 180))
			chef_r = Rect2(W * 0.78, cy, W * 0.20, btn_y - cy - 6)
	ui["result_img"] = img_r
	ui["result_card"] = card
	ui["chef"] = chef_r
	_draw_result_photo(img_r)
	_result_card(card, cfs, true)
	_draw_chef(chef_r, bub_r)
	var bw := clampf(W * 0.34, 236, 360)
	var bfs := 32
	_btn("retry", Rect2(W * 0.5 - bw - 8, btn_y, bw, bh), "再做一次", Color("e08a1e"), bfs)
	_btn("next", Rect2(W * 0.5 + 8, btn_y, bw, bh), "下一道料理", Color("2e8b3a"), bfs)
	_draw_result_extras(img_r)
	V24.draw_result(self)

func _draw_result_extras(img_r: Rect2) -> void:
	# 金星彈出＋限時分數＋解鎖／進階慶祝橫幅
	var got := Progress.dish_stars({"best": {result.dish + "_x": ""}}, result.dish)
	got = Progress.grade_stars(result.grade)
	var star_area := V24.photo_rect(self, img_r)
	var sr := clampf(minf(star_area.size.x, star_area.size.y) * 0.075, 14.0, 30.0)
	# 分享按鈕左側放金星；空間不足時整組往左移，避免互相遮蓋
	var star_center := img_r.get_center().x
	if layout_kind != "land":
		var share_bw := clampf(img_r.size.x * 0.26, 118.0, 154.0) if layout_kind == "port" else clampf(img_r.size.x * 0.34, 110.0, 170.0)
		var share_left := img_r.end.x - share_bw - 4.0
		var half := sr * 3.5 + 4.0
		if star_center + half > share_left - 8.0:
			var avail_w := share_left - 8.0 - img_r.position.x
			sr = minf(sr, maxf(10.0, (avail_w - 8.0) / 7.0))
			if layout_kind == "port":
				star_center = img_r.position.x + avail_w * 0.5
			else:
				star_center = share_left - 8.0 - (sr * 3.5 + 4.0)
	for k in range(3):
		var t: float = clampf((float(fx.result_t) - 0.35 - k * 0.22) / 0.35, 0.0, 1.0)
		var c := Vector2(star_center + (k - 1) * sr * 2.5, img_r.position.y + sr + 6 - (4.0 if k == 1 else 0.0))
		Menu.gold_star(self, c, sr, false)
		if k < got and t > 0.0:
			Menu.gold_star(self, c, sr * _ease_out_back(t), true)
	var y := img_r.end.y - 8.0
	if result.has("ta_score"):
		var s: String = tr_("限時得分 %d・用時 %d 秒") % [int(result.ta_score), int(result.ta_time)]
		if result.get("ta_new", false):
			s = tr_("新紀錄！") + " " + s
		var f := _fit(s, 26, img_r.size.x - 24, 16)
		y -= f * 1.8
		rr(Rect2(img_r.position.x + 6, y, img_r.size.x - 12, f * 1.7), Color(0.2, 0.03, 0.3, 0.92), 12, Color("ffd23a"), 2)
		txt_center(s, Rect2(img_r.position.x + 6, y, img_r.size.x - 12, f * 1.7), f, Color("ffe6ff"), 5)
		y -= 6
	var list: Array = result.get("celebrate", [])
	var i := 0
	for key in list:
		var title := ""
		var sub := ""
		if key == "hidden":
			title = "隱藏料理解鎖！"; sub = "主廚秘製脆皮豬五花"
		elif str(key).begins_with("wok"):
			title = "養鍋進階！"; sub = Progress.WOK_STAGES[int(str(key).substr(3)) - 1]
		else:
			title = "新鍋具解鎖！"; sub = Progress.pan_name(save, key)
		var t2: float = clampf((float(fx.result_t) - 0.9 - i * 0.35) / 0.45, 0.0, 1.0)
		i += 1
		if t2 <= 0.0 or y < img_r.position.y + 40:
			continue
		var h := 66.0
		y -= h + 6
		var e := _ease_out_back(t2)
		var r := Rect2(img_r.position.x + 6 + (1.0 - e) * img_r.size.x * 0.4, y, img_r.size.x - 12, h)
		_glow(r.grow(20), Color("ffd23a"), 0.55 + 0.25 * sin(t_anim * 6.0))
		rr(r, Color(0.45, 0.08, 0.05, 0.95 * t2), 14, Color("ffe27a"), 4)
		var thumb := ""
		if key == "hidden":
			thumb = "hero_pork_belly"
		elif str(key).begins_with("wok"):
			thumb = "th_iron%s" % str(key).substr(3)
		else:
			thumb = Progress.pan_thumb(save, key)
		draw_tex_fit(tex[thumb], Rect2(r.position.x + 6, r.position.y + 5, h - 10, h - 10), Color(1, 1, 1, t2))
		var tx := Rect2(r.position.x + h, r.position.y + 2, r.size.x - h - 8, h * 0.5)
		var f1 := _fit(tr_(title), 28, tx.size.x, 16)
		txt_center(title, tx, f1, Color(1, 0.9, 0.35, t2), 6)
		var f2 := _fit(tr_(sub), 22, tx.size.x, 13)
		txt_center(sub, Rect2(tx.position.x, r.position.y + h * 0.5, tx.size.x, h * 0.46), f2, Color(1, 1, 1, t2), 4)
	if not list.is_empty() and float(fx.result_t) > 0.9 and not result.get("unlock_played", false):
		result["unlock_played"] = true
		play_sfx("unlock", 1.0, -2.0)

func _score_word(x: float) -> String:
	if x >= 90: return "完美"
	if x >= 75: return "不錯"
	if x >= 55: return "普通"
	return "失控"

func _draw_stars(p: Vector2, r: float, n: int) -> void:
	for i in range(5):
		star(p + Vector2(i * r * 2.3, 0), r, Color("f2b81a") if i < n else Color(0, 0, 0, 0.2))

# =====================================================================
# 網頁測試介面 window.__ch
# =====================================================================
func _setup_js() -> void:
	if not OS.has_feature("web"):
		return
	_js_cb = JavaScriptBridge.create_callback(_js_call)
	var w = JavaScriptBridge.get_interface("window")
	w.__chCall = _js_cb
	JavaScriptBridge.eval("""
	window.__ch = {
	  gauge_sweep: function(){ window.__chCall('gauge_sweep'); return JSON.parse(window.__chGaugeSweep || '[]'); },
  state: function(){ window.__chCall('state'); return JSON.parse(window.__chState || '{}'); },
	  press: function(id){ window.__chCall('press:' + id); },
	  step: function(sec){ window.__chCall('step:' + sec); },
	  qa: function(o){ window.__chCall('qa:' + JSON.stringify(o)); },
	  finale: function(t){ window.__chCall('fin:' + t); },
	  ta: function(t){ window.__chCall('ta:' + t); },
	  buttons: function(){ window.__chCall('buttons'); return JSON.parse(window.__chButtons || '[]'); },
	  gesture: function(kind, pts, hold){ window.__chCall('gest:' + kind + ':' + JSON.stringify(pts || []) + ':' + (hold || 0)); }
	};
	""", true)

func _qa_gauge_sweep() -> Array:
	var saved_s: Dictionary = S
	var saved_mode = mode
	var rows := []
	for md in ["tutorial", "battle", "timeattack"]:
		mode = md
		for d in DISHES:
			var id: String = d.id
			var variants: Array = [{}]
			if id == "steak":
				variants = [{"flips": 0, "butter": false}, {"flips": 1, "butter": false}, {"flips": 1, "butter": true}, {"flips": 1, "butter": false, "face": 1, "side_b": 1.4}]
			elif id == "chicken":
				variants = [{"food": false, "core": 20.0}, {"food": true, "core": 75.0}]
			elif id == "gyoza":
				variants = [{"water": 0.0}, {"water": 0.5}]
			elif id == "ribs":
				variants = [{"sauced": false}, {"sauced": true}]
			elif id == "brulee":
				variants = []
				for stg in [0, 1, 2, 3, 4, 5, 7]:
					variants.append({"stage": stg})
			elif DishesNew.has(id):
				variants = []
				for stp in range(DishesNew.DEF[id].phases.size() + 1):
					variants.append({"step": stp})
			for vi in range(variants.size()):
				S = {"dish": id, "heat": 2, "pan": 20.0, "oil": false, "food": false, "burn": 0.0, "prog": 0.0,
					"surf": 0.0, "flips": 0, "butter": false, "face": 0, "side_a": 0.0, "side_b": 0.0, "core": 20.0, "water": 0.0, "step": 0, "sauced": false, "stage": 0, "curdle": 0.0, "caramel": 0.0}
				S.merge(variants[vi], true)
				var zone := _safe_zone()
				var temps := [20.0, float(zone[0]) - 1.0, float(zone[0]), (float(zone[0]) + float(zone[1])) * 0.5, float(zone[1]), float(zone[1]) + 1.0, float(zone[1]) + 12.0, 210.0, 220.0, 225.0, 232.0, 250.0]
				var burn_at := -1.0
				if DishesNew.has(id) and not DishesNew.cur(S).is_empty():
					burn_at = float(DishesNew.cur(S).burn)
					temps.append(burn_at + 0.5)
				for temp in temps:
					S.pan = temp
					var g := _gauge_status(zone)
					rows.append({"dish": id, "mode": md, "variant": vi, "pan": temp, "zone": zone, "burn": burn_at,
						"status": g.status, "color": (g.scol as Color).to_html(false), "over": g.over,
						"bar": _temp_color_at(temp, zone, float(g.danger_t)).to_html(false), "text": tr_(str(g.status))})
	S = saved_s
	mode = saved_mode
	return rows

func _js_call(args: Array) -> void:
	var cmd := str(args[0])
	if cmd == "gauge_sweep":
		JavaScriptBridge.eval("window.__chGaugeSweep = %s;" % JSON.stringify(JSON.stringify(_qa_gauge_sweep())), true)
		return
	if cmd.begins_with("press:"):
		unlock_audio()
		_press(cmd.substr(6))
	elif cmd.begins_with("qa:"):
		# 測試用：合併寫入存檔欄位（驗證解鎖門檻、舊檔遷移、過場）
		var d = JSON.parse_string(cmd.substr(3))
		if typeof(d) == TYPE_DICTIONARY:
			for k in d.keys():
				if k == "now_date":
					qa_now_date = str(d[k])
					notice_page = 0
				else:
					save[k] = d[k]
			if save.has("lang"):
				lang = "en" if str(save.lang) == "en" else "zh"
				I18n.lang = lang
			_write_save()
	elif cmd.begins_with("fin:"):
		if screen != "finale":
			start_finale()
		finale_t = float(cmd.substr(4))
	elif cmd.begins_with("ta:"):
		ta_left = float(cmd.substr(3))
	elif cmd.begins_with("gest:"):
		# 測試用：直接送入手勢路徑（畫布座標），與真實觸控走同一套辨識
		var parts := cmd.split(":", true, 3)
		var gp = JSON.parse_string(parts[2]) if parts.size() > 2 else []
		if typeof(gp) == TYPE_ARRAY and gp.size() > 0:
			var to_screen := func(q) -> Vector2:
				return get_viewport().get_canvas_transform() * Vector2(float(q[0]), float(q[1]))
			v23["gest_dom"] = false
			V23.pointer_down(self, to_screen.call(gp[0]))
			for i in range(1, gp.size()):
				V23.pointer_move(self, to_screen.call(gp[i]))
			var hold := float(parts[3]) if parts.size() > 3 else 0.0
			if hold > 0.0:
				v23["gest_t"] = hold
				V23._hold_check(self)
			V23.pointer_up(self, to_screen.call(gp[-1]))
			V24.check_swipe_down(self)
	elif cmd.begins_with("step:"):
		var sec := float(cmd.substr(5))
		var n := int(ceil(sec / 0.05))
		for i in range(n):
			if screen == "play":
				_physics(0.05)
	var st := _state_dict()
	JavaScriptBridge.eval("window.__chState = %s;" % JSON.stringify(JSON.stringify(st)), true)
	var bl := []
	for b in buttons:
		var r: Rect2 = b.rect
		bl.append({"id": b.id, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "enabled": b.enabled})
	JavaScriptBridge.eval("window.__chButtons = %s;" % JSON.stringify(JSON.stringify(bl)), true)

func _state_dict() -> Dictionary:
	var out := {"sel": sel, "hover": hover_id, "held": held_id, "hint": hint_text, "css": [_css_size().x, _css_size().y], "stage_imgs": (str(_stage_images()) if screen == "play" else ""), "screen": screen, "mode": mode, "layout": layout_kind, "vw": VS.x, "vh": VS.y,
		"persona": save.get("persona", "toxic"), "muted": save.get("muted", false), "volume": save.get("volume", 0.8),
		"audio_pref_v2": save.get("audio_pref_v2", false), "best": save.get("best", {}),
		"audio_unlocked": audio_unlocked, "ambient_playing": ambient.playing, "voice_playing": voice.playing,
		"sizzle_db": _db(sizzle), "sizzle_pitch": sizzle.pitch_scale, "fry_db": _db(fryp),
		"bubble": bubble_text, "chef": chef_mood, "dish": dish_idx, "dish_id": DISHES[dish_idx].id,
		"dish_ids": DISHES.map(func(x): return x.id),
		"music_off": bool(save.get("music_off", false)), "bgm_track": bgm_track,
		"bgm_db": (_db(bgm[bgm_active]) if not bgm.is_empty() else -99.0),
		"bgm_playing": (bgm[bgm_active].playing if not bgm.is_empty() else false),
		"bgm_duck_db": bgm_duck_db, "danger_gain": danger_gain,
		"danger_db": (_db(bgm_danger) if bgm_danger else -99.0),
		"jingle_playing": (jingle.playing if jingle else false),
		"music_bus_mute": _group_muted(jingle),
		"sfx_bus_mute": _group_muted(voice)}
	if not S.is_empty():
		for k in S.keys():
			if k != "flags" and k != "said":
				out["s_" + k] = S[k]
	out["gauge_qa"] = gauge_qa; out["pan_qa"] = pan_qa
	out["notice_qa"] = notice_qa; out["notice_page"] = notice_page; out["notice_open"] = notice_open; out["notice_version"] = Notice.version(self); out["notice_seen"] = str(save.get("notice_seen", "")); out["notice_tab"] = notice_tab
	out["paused"] = paused; out["confirm_quit"] = confirm_quit; out["save_panel"] = save_panel; out["save_msg"] = save_msg; out["import_pending"] = not import_pending.is_empty(); out["extra"] = extra_state
	out["lang"] = lang; out["chapter"] = chapter; out["golden"] = golden_id; out["combo"] = combo; out["ta_left"] = ta_left
	out["pan"] = Progress.equipped(save); out["pan_tex"] = _skin_pan(); out["wok_clears"] = int(save.get("wok_clears", 0))
	out["stars"] = Progress.total_stars(save); out["hidden"] = Progress.hidden_unlocked(save); out["ta"] = save.get("ta", {})
	out["finale_t"] = finale_t; out["finale_seen"] = bool(save.get("finale_seen", false)); out["fps"] = Engine.get_frames_per_second()
	out["i18n_missing"] = I18n.missing.keys()
	out["v24"] = V24.state(self)
	out["v23"] = {"brown": v23.get("brown", 0.0), "crisp": v23.get("crisp", 0.0), "burn": v23.get("burn", 0.0),
		"steam": v23.get("steam", 0.0), "bubbles": v23.get("bubbles", 0.0), "smoke": v23.get("smoke", 0.0),
		"gest_last": v23.get("gest_last", ""), "gest_pts": (v23.get("gest_pts", []) as Array).size(), "gest_down": v23.get("gest_down", false), "gest_count": v23.get("gest_count", 0),
		"vib_supported": v23.get("vib_supported", false), "vib_calls": v23.get("vib_calls", 0), "vib_last": v23.get("vib_last", ""),
		"burn_mix": v23.get("burn_mix", 0.0), "burn_db": (_db(burnp) if burnp else -99.0),
		"ambient_db": _db(ambient), "ambient_muted": _group_muted(ambient), "cam": v23.get("cam", 0.0), "serve_zoom": v23.get("serve_zoom", 0.0),
		"save_v23": bool(save.get("v23", false))}
	if screen == "play" and not S.is_empty():
		var lv := V23.levels(S)
		out["v23"]["lv"] = lv
		out["v23"]["gestures"] = V23.GESTURES.get(S.dish, {}).keys()
	if screen == "play":
		out["caps"] = cap_info
		out["bubble_qa"] = bubble_qa if ui.has("bubble") else {}
		out["title_qa"] = title_qa if layout_kind != "land" else title_qa
		out["thint"] = _tutorial_hint()  # QA：實戰模式不顯示提示，僅供自動化驗證
	if not result.is_empty():
		out["result"] = result
		var shown := _result_image()
		for k in tex.keys():
			if tex[k] == shown:
				out["result_img"] = k
				break
	var rects := {}
	for k in ui.keys():
		var r: Rect2 = ui[k]
		rects[k] = [r.position.x, r.position.y, r.size.x, r.size.y]
	out["ui"] = rects
	return out

var _deferred := false   # 網頁版：其他菜色的圖在 extra.pck，啟動時先不載入

func _lt(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path)

func _reload_deferred_textures() -> void:
	_deferred = false
	_ready_textures_only = true
	var keep := tex.duplicate()
	_ready()
	_ready_textures_only = false
	for k in keep.keys():
		if keep[k] != null and tex.get(k) == null:
			tex[k] = keep[k]
