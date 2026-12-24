extends Node2D
## 《火候大師：廚房實戰》主程式
## 畫面（標題／選關、料理、結算）、料理物理模擬、碎念大廚、音效與配音、存檔。

const Lines = preload("res://scripts/lines.gd")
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
	{"id": "egg", "name": "完美荷包蛋", "stars": 1, "desc": "控油溫・中小火慢煎\n不黏鍋・不破黃", "img": "egg_2"},
	{"id": "steak", "name": "香煎厚切牛排", "stars": 3, "desc": "大火封邊・翻面時機\n奶油蒜頭・五分熟", "img": "steak_2"},
	{"id": "scramble", "name": "滑嫩炒蛋", "stars": 2, "desc": "火候與翻炒節奏\n不炒老・不焦底", "img": "scramble_2"},
	{"id": "greens", "name": "蒜香炒青菜", "stars": 2, "desc": "倒油爆香・大火快炒\n收汁剛好就起鍋", "img": "greens_1"},
	{"id": "chicken", "name": "香脆炸雞腿", "stars": 3, "desc": "中小火炸熟內部\n最後高溫搶酥逼油", "img": "chicken_2"},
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
	"waiting": "impatient", "need_flip": "impatient", "stir_need": "impatient", "chicken_turn": "impatient", "crisp_time": "impatient",
	"burn_warn": "shocked", "garlic_burn": "shocked", "oil_hot": "shocked",
	"heat_high": "disgust", "heat_low": "disgust", "no_oil": "disgust", "no_oil_greens": "disgust", "oil_cold": "disgust", "watery": "disgust",
	"oil_too_hot": "shocked", "oil_too_low": "disgust", "butter_early": "disgust", "overstir": "disgust", "raw_warn": "worried",
	"good": "amazed", "stir_good": "thumbsup", "flipped": "thumbsup", "butter_ok": "amazed", "reduce_ok": "amazed", "crisp_ok": "amazed",
}
var idle_t := 0.0
var anim := {"flip": 0.0, "shake": 0.0, "stir": 0.0, "drop": 0.0, "oil": 0.0}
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

func _ready() -> void:
	font = load(FONT_PATH)
	for n in ["bg_kitchen_stove", "bg_serving_table", "bg_menu"]:
		tex[n] = load(IMG + n + ".webp")
	for n in ["pan_skillet", "pot_deep", "chef_normal", "chef_worried", "chef_thumbsup", "chef_laugh", "chef_fail", "chef_shocked", "chef_impatient", "chef_disgust", "chef_amazed", "chef_eating", "chef_facepalm"]:
		tex[n] = load(IMG + n + ".png")
	for d in ["egg", "steak", "scramble", "greens", "chicken"]:
		for k in range(4):
			tex["%s_%d" % [d, k]] = load(IMG + "%s_%d.png" % [d, k])
		tex["plated_" + d] = load(IMG + "plated_%s.webp" % d)
	for n in ["egg_light", "scramble_light", "greens_light", "chicken_light", "steak_light", "steak_butter", "steak_light_butter", "fx_flame", "fx_flame_core", "fx_glow", "fx_smoke"]:
		tex[n] = load(IMG + n + ".png")
	for n in ["icon_oil", "icon_egg", "icon_spatula", "icon_butter", "icon_garlic", "icon_greens", "icon_chicken", "icon_plate", "icon_flame", "icon_hat"]:
		tex[n] = load(IMG + n + ".png")
	for d in ["egg", "steak", "scramble", "greens", "chicken"]:
		tex["hero_" + d] = load(IMG + "hero_%s.webp" % d)
	for n in ["chef_hero", "ic_flip", "ic_stir", "ic_serve", "ic_fryer", "logo_h", "logo_v", "panel_steel9", "flame_ico",
			"btn_round_bezel", "btn_round_cap", "btn_round_gloss", "btn_rect_bezel", "btn_rect_cap", "btn_rect_gloss"]:
		tex[n] = load(IMG + n + ".png")
	tex["menu_bg"] = load(IMG + "menu_bg.webp")
	_setup_skins()
	for n in ["plated_chicken_burnt", "plated_chicken_raw", "plated_chicken_soggy", "plated_chicken_pale", "plated_chicken_outraw", "plated_chicken_soggyraw", "plated_egg_burnt", "plated_egg_raw", "plated_greens_burnt", "plated_greens_raw", "plated_scramble_burnt", "plated_scramble_raw", "plated_steak_burnt", "plated_steak_outraw", "plated_steak_rare"]:
		tex[n] = load(IMG + n + ".webp")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_load_save()   # 先讀存檔，音訊初始化時才能套用上次的音樂／音效開關
	sel = clampi(int(save.get("last_dish", 1)), 0, DISHES.size() - 1)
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
	if not FileAccess.file_exists(SAVE_PATH):
		save["audio_pref_v2"] = true   # 新玩家直接用預設：音樂開、音效開、音量大
		return
	var txt := FileAccess.get_file_as_string(SAVE_PATH)
	var d = JSON.parse_string(txt)
	if typeof(d) != TYPE_DICTIONARY:
		return
	for k in d.keys():
		save[k] = d[k]
	if not save.has("best") or typeof(save["best"]) != TYPE_DICTIONARY:
		save["best"] = {}
	save["version"] = max(int(save.get("version", 1)), SAVE_VERSION)
	_migrate_audio_pref(d)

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
		f.store_string(JSON.stringify(save, "\t"))
		f.close()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{FS.syncfs(false,function(){})}catch(e){}", true)

# =====================================================================
# 音訊
# =====================================================================
func _setup_audio() -> void:
	for n in ["ignite", "click", "oil", "crack", "flip", "butter", "stir", "plate", "drop", "grade_s", "grade_a", "grade_b", "grade_fail", "tap", "arcade", "coin_start"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/audio/%s.ogg" % n)
		add_child(p)
		sfx[n] = p
	sizzle = _loop_player("sizzle")
	fryp = _loop_player("fry")
	ambient = _loop_player("ambient")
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
	return bool(save.get("music_off", false)) if p in _music_players else bool(save.get("muted", false))

func _set_db(p: AudioStreamPlayer, db: float) -> void:
	_base_db[p] = db
	p.volume_db = SILENT_DB if _group_muted(p) else db

func _db(p: AudioStreamPlayer) -> float:
	return _base_db.get(p, p.volume_db)

func _apply_volume() -> void:
	var v := float(save.get("volume", 0.8))
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(v, 0.0001, 1.0)) + HEADROOM_DB)
	# 「音效」開關只控制音效／環境音／配音；配樂由「音樂」開關獨立控制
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
	var path := "res://assets/voice/%s_%s.ogg" % [persona, key]
	if not ResourceLoader.exists(path):
		path = "res://assets/voice/%s_%s.ogg" % [persona, key.split("_2")[0] if key.ends_with("_2") else (key.substr(0, key.length() - 2) if (key.ends_with("_3")) else key)]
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
	if screen == "play":
		want = "bgm_cooking_upbeat" if mode == "battle" else "bgm_bistro_chill"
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
	var duck_target := -7.0 if voice.playing else 0.0
	bgm_duck_db = move_toward(bgm_duck_db, duck_target, dt * (18.0 if duck_target < bgm_duck_db else 7.0))
	for i in range(2):
		var bp: AudioStreamPlayer = bgm[i]
		var g: float = bgm_gain[i]
		_set_db(bp, BGM_DB + linear_to_db(maxf(g, 0.0005)) + bgm_duck_db)
		if g <= 0.001 and target_stopped(i):
			bp.stop()
	# 高溫危險張力層：進入危險區平滑淡入、解除平滑淡出；與實戰配樂同步起播
	var danger := false
	if screen == "play" and mode == "battle" and not S.is_empty() and not S.get("done", false):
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
		if not danger and S.pan > 215.0 and d != "chicken":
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
			if S.dish != "chicken" and S.dish != "steak" and not S.oil:
				cook_amt *= 0.45
		elif S.dish == "chicken" and not S.food and S.pan > 120.0:
			cook_amt = 0.15
	var target_db := -60.0
	if cook_amt > 0.01:
		target_db = lerpf(-30.0, -5.0, cook_amt)
	var p := fryp if fry_mode else sizzle
	var other := sizzle if fry_mode else fryp
	_set_db(p, lerpf(_db(p), target_db, clampf(dt * 4.0, 0, 1)))
	_set_db(other, lerpf(_db(other), -60.0, clampf(dt * 4.0, 0, 1)))
	# 鍋溫越高，滋滋聲頻率（音高）越高
	var pitch := clampf(0.78 + (temp - 90.0) / 200.0, 0.7, 1.45)
	p.pitch_scale = lerpf(p.pitch_scale, pitch, clampf(dt * 3.0, 0, 1))
	if screen != "play":
		_set_db(sizzle, lerpf(_db(sizzle), -60.0, dt * 4.0))
		_set_db(fryp, lerpf(_db(fryp), -60.0, dt * 4.0))

# =====================================================================
# 開始料理／重置
# =====================================================================
func start_dish(idx: int) -> void:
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
	particles.clear()
	sel = idx
	result = {}
	chef_mood = "normal"
	bubble_text = ""
	bubble_t = 0.0
	idle_t = 0.0
	last_say.clear()
	screen = "play"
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
	idle_t = 0.0
	var d: String = S.dish
	if id.begins_with("heat"):
		set_heat(int(id.substr(4)))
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
	var pan: float = S.pan
	match S.dish:
		"egg": _sim_egg(dt, pan)
		"steak": _sim_steak(dt, pan)
		"scramble": _sim_scramble(dt, pan)
		"greens": _sim_greens(dt, pan)
		"chicken": _sim_chicken(dt, pan)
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
	# 奶油融化泡泡
	if S.dish == "steak" and S.butter and pan > 90.0 and randf() < dt * 16.0 * (1.0 - S.butter_melt * 0.5):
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
			var near := _near_miss(d)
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
	if r.has("core"):
		result["core"] = r["core"]
	# 最佳紀錄
	var order := {"失敗": 0, "B": 1, "A": 2, "S": 3}
	var key := d + "_" + mode
	var best: Dictionary = save.best
	if not best.has(key) or order[grade] > order.get(best[key], 0):
		best[key] = grade
		save["best"] = best
	_write_save()
	screen = "result"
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
	if over:
		return ["熟度稍過", "多煮了幾秒，口感稍微老了一點，下次早一點起鍋。"]
	if under:
		return ["熟度稍嫩", "火候還差一點點，下次多等幾秒再起鍋。"]
	return ["", "整體不錯，但火力控制還不夠穩，離滿分只差一步。"]

func _fail_voice_key(d: String, reasons: Array) -> String:
	var txt := " ".join(reasons)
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
	var pan: float = S.pan
	# 已經煎過頭時，提示改成補救動作
	if d == "egg" and S.food and (S.bottom > 0.5 or S.broken): return "底部開始焦了，快按「起鍋」！"
	if d == "scramble" and S.food and (S.bottom > 0.35 or S.dry > 0.25): return "炒過頭了，快按「起鍋」！"
	if d == "greens" and S.greens and S.burn > 0.25: return "快燒焦了，快按「起鍋」！"
	if d == "steak" and maxf(S.side_a, S.side_b) > 1.18: return "表面快焦黑了，快按「起鍋」！"
	if d == "chicken" and S.food and S.surf > 1.08: return "外皮快焦了，按「撈起瀝油」！"
	match d:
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
	t_anim += dt
	if screen == "play":
		_physics(dt)
		hint_text = _tutorial_hint() if mode == "tutorial" else ""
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
	_update_fx(dt)
	queue_redraw()
	bg_layer.queue_redraw()
	glow_layer.queue_redraw()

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
		if can_hover and event.button_mask == 0:
			hover_id = _button_at(event.position)
			if screen == "title" and layout_kind != "port" and hover_id.begins_with("dish"):
				var hi := int(hover_id.substr(4))
				if hi != sel:
					sel = hi
					play_sfx("click", 1.6, -12.0)
		return
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if not event.pressed:
		held_id = ""
		return
	unlock_audio()
	var id := _button_at(event.position)
	if id == "":
		return
	held_id = id
	fx.press_id = id
	fx.press_t = 0.0
	get_viewport().set_input_as_handled()
	# 橫向版面有大預覽：第一下移動游標、再點一次（或按「開火上場」）才開火
	if screen == "title" and layout_kind != "port" and id.begins_with("dish") and int(id.substr(4)) != sel:
		sel = int(id.substr(4))
		play_sfx("arcade", 1.15, -5.0)
		return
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

func _press(id: String) -> void:
	if id != "mute" and id != "vol" and id != "music" and not id.begins_with("heat"):
		play_sfx("arcade", 1.0, -6.0)
	match id:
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
		"back":
			screen = "title"; S = {}; voice.stop(); hover_id = ""
		"go":
			_press("dish%d" % sel)
		"retry":
			start_dish(dish_idx)
		"next":
			start_dish((dish_idx + 1) % DISHES.size())
		_:
			if id.begins_with("dish"):
				sel = int(id.substr(4))
				save["last_dish"] = sel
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

func txt(s: String, pos: Vector2, size: int, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0, ocol := Color(0, 0, 0, 0.85)) -> void:
	if outline > 0:
		draw_string_outline(font, pos, s, align, width, size, outline, ocol)
	draw_string(font, pos, s, align, width, size, col)

func txt_center(s: String, rect: Rect2, size: int, col: Color, outline := 0) -> void:
	var asc := font.get_ascent(size)
	var desc := font.get_descent(size)
	var y := rect.position.y + rect.size.y * 0.5 + (asc - desc) * 0.5
	txt(s, Vector2(rect.position.x, y), size, col, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER, outline)

func wrap_lines(s: String, size: int, width: float) -> Array:
	# 以「詞塊」換行：數字／英文／°C 不拆開，標點不落在行首
	var out := []
	for para in s.split("\n"):
		var tokens := []
		for ch in para:
			if tokens.is_empty():
				tokens.append(ch)
				continue
			var last: String = tokens[-1]
			var tail := last.substr(last.length() - 1)
			if "，。！？；：、）」』…％".contains(ch) or "（「『".contains(tail) or (_is_latin(ch) and _is_latin(tail)):
				tokens[-1] = last + ch
			else:
				tokens.append(ch)
		var cur := ""
		for tk in tokens:
			var test: String = cur + str(tk)
			if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and cur != "":
				out.append(cur)
				cur = str(tk).strip_edges(true, false)
			else:
				cur = test
		out.append(cur)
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

func star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var ang := -PI / 2 + i * PI / 5
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, col)

# =====================================================================
# 繪製
# =====================================================================
func _draw() -> void:
	buttons.clear()
	ui.clear()
	match screen:
		"title": _draw_title()
		"play": _draw_play()
		"result": _draw_result()
	_draw_wipe()

const BTN_ICONS := {
	"oil": "icon_oil", "egg_in": "icon_egg", "scramble_in": "icon_egg", "flip": "ic_flip", "stir": "ic_stir",
	"turn": "ic_fryer", "butter": "icon_butter", "garlic": "icon_garlic", "greens_in": "icon_greens",
	"chicken_in": "icon_chicken", "serve": "ic_serve", "retry": "icon_flame", "next": "ic_serve",
}
# 操作鍵按鈕帽顏色（亮面壓克力）
const CAP_COLORS := {
	"oil": Color("e8382c"), "egg_in": Color("ffb411"), "scramble_in": Color("ffb411"), "flip": Color("22b04a"),
	"stir": Color("22b04a"), "turn": Color("22b04a"), "butter": Color("2a7fe0"), "garlic": Color("e8382c"),
	"greens_in": Color("ffb411"), "chicken_in": Color("e8382c"), "serve": Color("f26a12"),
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
		var f2 := _fit(label, fs, face.size.x - 8.0)
		txt_center(label, face, f2, tc, 7)

# 圓形 Sanwa 式街機鍵：圖示在按鈕帽上，名稱在下方銘牌
func _round_btn(id: String, c: Vector2, dia: float, hit: Rect2, label: String, fs: int, col: Color, enabled: bool) -> void:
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
	if icon_name != "":
		var isz := dia * 0.68
		var ir := Rect2(c + off - Vector2(isz, isz) * 0.5, Vector2(isz, isz))
		draw_texture_rect(tex[icon_name], Rect2(ir.position + Vector2(0, 3), ir.size), false, Color(0, 0, 0, 0.35))
		draw_texture_rect(tex[icon_name], ir, false, Color.WHITE if enabled else Color(0.68, 0.64, 0.6, 0.85))
	draw_texture_rect(tex["btn_round_gloss"], Rect2(r.position + off, r.size), false, Color(1, 1, 1, 0.75 if enabled else 0.2))
	_press_ring(id, r, col, dia * 0.5)
	# 銘牌
	var f := _fit(label, fs, hit.size.x - 6.0, 20)
	var pw := minf(_tw(label, f) + 16.0, hit.size.x - 1.0)
	var ph := f * 1.28
	var plate := Rect2(c.x - pw * 0.5, hit.end.y - ph - 2.0, pw, ph)
	rr(plate, Color(0.05, 0.03, 0.02, 0.92), 8, col if enabled else Color(0.35, 0.33, 0.3), 2)
	txt_center(label, plate, f, Color.WHITE if enabled else Color(0.66, 0.64, 0.6), 4)

# ---------- 爐台操作台 ----------
func _console_metrics() -> Dictionary:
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
	var slot := (act_r.size.x - 8.0) / n
	var lfs := 26 if VS.y >= 700.0 else 24
	var dia := clampf(minf(slot - 6.0, act_r.size.y - lfs * 1.28 - 8.0), 56.0, 112.0)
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
	draw_colored_polygon(sh, Color(0, 0, 0, 0.5))
	draw_colored_polygon(p, col)
	draw_colored_polygon(PackedVector2Array([p[0], p[1], p[1].lerp(p[2], 0.42), p[0].lerp(p[3], 0.42)]), Color(1, 1, 1, 0.14))
	draw_polyline(_closed(p), Color("ffd66e"), 3.0, true)

func _title_capsule(s_: String, rect: Rect2, fs: int) -> void:
	fs = _fit(s_, fs, rect.size.x - 44.0, 20)
	var w := minf(_tw(s_, fs) + 60.0, rect.size.x)
	var cap := Rect2(rect.get_center().x - w * 0.5, rect.position.y + 4, w, rect.size.y - 8)
	_plate(cap, Color("a5160f"), 14.0)
	txt_center(s_, cap, fs, Color("fff1c9"), 7)
	ui["title_cap"] = cap

func _ticker_frame(hr: Rect2) -> void:
	rr(Rect2(hr.position + Vector2(0, 5), hr.size), Color(0, 0, 0, 0.4), 14)
	rr(hr, Color(0.07, 0.05, 0.04, 0.94), 14, Color("ffd66e"), 3)
	for side in [hr.position.x + 8.0, hr.end.x - 24.0]:
		var y := hr.position.y + 7.0
		while y < hr.end.y - 16.0:
			var lit := int(t_anim * 4.0 + (y - hr.position.y) / 14.0) % 2 == 0
			draw_colored_polygon(PackedVector2Array([Vector2(side, y), Vector2(side + 16, y + 6), Vector2(side, y + 12)]) if side < hr.get_center().x else PackedVector2Array([Vector2(side + 16, y), Vector2(side, y + 6), Vector2(side + 16, y + 12)]), Color("ffb411") if lit else Color("6b4a0c"))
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
	draw_polygon(pts, cols, uvs, t)

func _grad_poly(pts: PackedVector2Array, cols: Array) -> void:
	draw_polygon(pts, PackedColorArray(cols))

func _medal(c: Vector2, d: float, grade: String, tag: String) -> void:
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
	var tfs := int(clampf(d * 0.36, 17.0, 22.0))
	var tr := Rect2(c.x - tfs * 0.8, c.y + d * 0.26, tfs * 1.6, tfs * 1.18)
	rr(tr, Color("a5160f") if tag == "戰" else Color("1d7a32"), 6, Color(1, 1, 1, 0.8), 1)
	txt_center(tag, tr, tfs, Color.WHITE, 3)

func _medals(id: String, right: float, cy: float, d: float) -> void:
	var b: Dictionary = save.best
	_medal(Vector2(right - d * 1.62, cy), d, str(b.get(id + "_tutorial", "")), "教")
	_medal(Vector2(right - d * 0.5, cy), d, str(b.get(id + "_battle", "")), "戰")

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
		draw_colored_polygon(PackedVector2Array([Vector2(x + H * 0.55, 0), Vector2(x + H * 0.55 + 34, 0), Vector2(x + 34, H), Vector2(x, H)]), Color(1.0, 0.36, 0.08, 0.075))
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
	_btn("mode_battle", Rect2(x + w + gap, y, w, h), "實戰模式", Color("e0301f") if mode == "battle" else Color("66504c"), fs, true, mode == "battle")

func _draw_title() -> void:
	_menu_backdrop()
	if layout_kind == "port":
		_title_port()
	else:
		_title_wide()

func _title_wide() -> void:
	var W := VS.x
	var H := VS.y
	var square := layout_kind == "square"
	var th := clampf(H * 0.135, 76.0, 112.0)
	var d: Dictionary = DISHES[sel]
	var xt := W * (0.555 if square else 0.575)
	var xb := W * (0.445 if square else 0.470)
	var lx := func(y: float) -> float: return lerpf(xt, xb, clampf((y - th) / (H - th), 0.0, 1.0))
	# 左：選中料理滿版英雄圖
	var hero := PackedVector2Array([Vector2(0, th), Vector2(xt, th), Vector2(xb, H), Vector2(0, H)])
	ui["hero"] = Rect2(0, th, xt, H - th)
	var zoom := 1.04 + 0.025 * sin(t_anim * 0.7)
	_poly_tex(tex["hero_" + d.id], hero, Color.WHITE, Vector2(0.62, 0.35), zoom)
	_grad_poly(PackedVector2Array([Vector2(0, th + (H - th) * 0.42), Vector2(lx.call(th + (H - th) * 0.42), th + (H - th) * 0.42), Vector2(xb, H), Vector2(0, H)]), [Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.08, 0.02, 0, 0.88), Color(0.08, 0.02, 0, 0.88)])
	_grad_poly(PackedVector2Array([Vector2(0, th), Vector2(W * 0.24, th), Vector2(W * 0.14, H), Vector2(0, H)]), [Color(0.05, 0.01, 0, 0.72), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.05, 0.01, 0, 0.72)])
	draw_line(Vector2(xt, th), Vector2(xb, H), Color("120704"), 18.0, true)
	draw_line(Vector2(xt, th), Vector2(xb, H), Color("ff3b21"), 10.0, true)
	draw_line(Vector2(xt, th), Vector2(xb, H), Color("ffe08a"), 3.0, true)
	# 料理名牌＋開火上場
	var bh := clampf(H * 0.20, 112.0, 158.0)
	var gw := clampf(W * 0.185, 196.0, 252.0)
	var gh := clampf(H * 0.135, 76.0, 106.0)
	var banner: Rect2
	var go: Rect2
	if square:
		go = Rect2(16, H - gh - 14, xb - 44, gh)
		banner = Rect2(10, go.position.y - bh - 4, lx.call(go.position.y - bh * 0.5) - 30, bh)
	else:
		go = Rect2(lx.call(H - gh * 0.5) - gw - 22, H - gh - 14, gw, gh)
		banner = Rect2(10, H - bh - 10, go.position.x - 24, bh)
	# 熱血主廚立繪（腰部收在名牌後面）
	var chef: Texture2D = tex["chef_hero"]
	var cbot := banner.position.y + bh * 0.45
	var chh := minf(cbot - (th + clampf(H * 0.095, 62.0, 76.0) * 0.6), (H - th) * 0.72)
	var chw := chh * chef.get_width() / chef.get_height()
	var bob := sin(t_anim * 2.0) * 4.0
	var cx0 := -chw * 0.06
	if square:
		cx0 = xb - chw + 6.0
	draw_texture_rect(chef, Rect2(cx0, cbot - chh + bob, chw, chh), false)
	_plate(banner, Color(0.10, 0.03, 0.02, 0.90), 22.0)
	var nfs := _fit(d.name, int(clampf(H * 0.078, 40.0, 62.0)), banner.size.x - 56.0, 30)
	txt(d.name, Vector2(banner.position.x + 30, banner.position.y + bh * 0.46), nfs, Color("ffe27a"), -1, HORIZONTAL_ALIGNMENT_LEFT, 10, Color("5a1204"))
	var md := clampf(bh * 0.36, 40.0, 56.0)
	_diff_stars(banner.position.x + 30, banner.position.y + bh * 0.74, clampf(bh * 0.10, 11.0, 16.0), d.stars)
	_medals(d.id, banner.end.x - 36, banner.position.y + bh * 0.72, md)
	ui["banner"] = banner
	# 模式切換
	var mh := clampf(H * 0.095, 62.0, 76.0)
	var mw := clampf(W * 0.135, 154.0, 188.0)
	var mfs := int(clampf(mh * 0.42, 27.0, 31.0))
	_mode_buttons(12, th + 14, mw, mh, 8.0, mfs)
	_btn("go", go, "開火上場", Color("f5460f"), int(clampf(gh * 0.40, 32.0, 42.0)), true, true)
	# 右：斜切階梯選關
	var gap := 9.0
	var top := th + 12.0
	var sh := (H - 10.0 - top - gap * 4) / 5.0
	for pass_ in range(2):
		for i in range(5):
			if (i == sel) != (pass_ == 1):
				continue
			var y0 := top + i * (sh + gap)
			var y1 := y0 + sh
			var picked := i == sel
			var ex := -26.0 if picked else 16.0
			var pts := PackedVector2Array([Vector2(lx.call(y0) + ex, y0), Vector2(W - 10, y0), Vector2(W - 10, y1), Vector2(lx.call(y1) + ex, y1)])
			_dish_tile(i, pts, picked, sh)
	# 招牌列
	draw_rect(Rect2(0, 0, W, th), Color(0.07, 0.02, 0.01, 0.95))
	draw_rect(Rect2(0, th - 8, W, 8), Color("b51f14"))
	draw_rect(Rect2(0, th - 9, W, 2), Color("ffd66e"))
	var bhh := clampf(th * 0.62, 52.0, 64.0)
	var cfs := 24
	_top_controls(W - 10, (th - 8 - bhh) * 0.5, bhh, cfs)
	var room: float = ui["top_controls_left"] - 18.0
	var logo: Texture2D = tex["logo_h"]
	var ls := minf(room / logo.get_width(), (th - 10.0) / logo.get_height())
	var lsz := logo.get_size() * ls
	var lr := Rect2(8.0 + maxf(0.0, room - lsz.x) * 0.15, (th - 8 - lsz.y) * 0.5, lsz.x, lsz.y)
	draw_texture_rect(logo, lr, false)
	ui["logo"] = lr
	_bulbs(th - 4, 12.0, W)

func _dish_tile(i: int, pts: PackedVector2Array, picked: bool, sh: float) -> void:
	var d: Dictionary = DISHES[i]
	var hit := Rect2(pts[0], Vector2.ZERO)
	for v in pts:
		hit = hit.expand(v)
	var down := _is_down("dish%d" % i)
	if down:
		for k in range(pts.size()):
			pts[k] += Vector2(0, 4)
	var shp := PackedVector2Array()
	for v in pts:
		shp.append(v + Vector2(0, 7))
	draw_colored_polygon(shp, Color(0, 0, 0, 0.55))
	if picked:
		for w_ in [20.0, 14.0]:
			draw_polyline(_closed(pts), Color(1.0, 0.66, 0.1, 0.30 + 0.12 * sin(t_anim * 5.0)), w_, true)
	var bright := 1.12 if picked or hover_id == "dish%d" % i else 0.90
	_poly_tex(tex["hero_" + d.id], pts, Color(bright, bright, bright), Vector2(0.5, 0.52))
	var x0 := pts[0].x
	var x3 := pts[3].x
	var span := pts[1].x - x0
	_grad_poly(PackedVector2Array([pts[0], Vector2(x0 + span * 0.72, pts[0].y), Vector2(x3 + span * 0.72, pts[3].y), pts[3]]), [Color(0.07, 0.02, 0, 0.90), Color(0.07, 0.02, 0, 0.0), Color(0.07, 0.02, 0, 0.0), Color(0.07, 0.02, 0, 0.90)])
	if picked:
		# 掃光
		var sw := fmod(t_anim * 0.55, 1.6)
		if sw < 1.0:
			var sx := x0 + span * sw
			if sx > maxf(x0, x3) and sx + 60 < pts[1].x:
				draw_colored_polygon(PackedVector2Array([Vector2(sx + 26, pts[0].y), Vector2(sx + 56, pts[0].y), Vector2(sx + 30, pts[3].y), Vector2(sx, pts[3].y)]), Color(1, 1, 1, 0.16))
	draw_polyline(_closed(pts), Color("140805"), 9.0 if picked else 7.0, true)
	draw_polyline(_closed(pts), Color("ffe36a") if picked else Color("c9822a"), 5.0 if picked else 3.0, true)
	var h := pts[3].y - pts[0].y
	var tx := maxf(x0, x3) + 16.0
	var md := clampf(h * 0.48, 38.0, 58.0)
	var mw := md * 2.3
	var nfs := _fit(d.name, int(clampf(h * 0.36, 28.0, 46.0)), pts[1].x - tx - mw - 18.0, 24)
	txt(d.name, Vector2(tx, pts[0].y + h * 0.52), nfs, Color("fff27a") if picked else Color.WHITE, -1, HORIZONTAL_ALIGNMENT_LEFT, 10, Color("200a02"))
	_diff_stars(tx + 2, pts[0].y + h * 0.77, clampf(h * 0.10, 8.5, 13.0), d.stars)
	_medals(d.id, pts[1].x - 10.0, pts[0].y + h * 0.50, md)
	if picked:
		var tfs := int(clampf(h * 0.20, 20.0, 24.0))
		var tag_s := "▶ 再點開火" if not can_hover else "▶ 1P"
		var tag := Rect2(pts[1].x - mw - _tw(tag_s, tfs) - 46.0, pts[3].y - tfs * 1.5 - 8.0, _tw(tag_s, tfs) + 24.0, tfs * 1.35)
		if tag.position.x > tx + clampf(h * 0.10, 8.5, 13.0) * 6.9 + 8.0 and int(t_anim * 2.5) % 4 != 3:
			_plate(tag, Color("e0301f"), 8.0)
			txt_center(tag_s, tag, tfs, Color.WHITE, 4)
	buttons.append({"rect": hit, "id": "dish%d" % i, "enabled": true})
	ui["card_%d" % i] = hit

func _title_port() -> void:
	var W := VS.x
	var H := VS.y
	var d: Dictionary = DISHES[sel]
	var hh := clampf(H * 0.245, 224.0, 330.0)
	var hero := PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, hh - 34), Vector2(0, hh)])
	ui["hero"] = Rect2(0, 0, W, hh)
	_poly_tex(tex["hero_" + d.id], hero, Color(0.72, 0.66, 0.62), Vector2(0.5, 0.4))
	_grad_poly(PackedVector2Array([Vector2(0, 0), Vector2(W * 0.8, 0), Vector2(W * 0.6, hh - 26), Vector2(0, hh)]), [Color(0.05, 0.01, 0, 0.85), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.05, 0.01, 0, 0.85)])
	var chef: Texture2D = tex["chef_hero"]
	var chh := hh - 30.0
	var chw := chh * chef.get_width() / chef.get_height()
	draw_texture_rect(chef, Rect2(W - chw - 2, 3 + sin(t_anim * 2.0) * 3.0, chw, chh), false)
	draw_line(Vector2(0, hh), Vector2(W, hh - 34), Color("120704"), 16.0, true)
	draw_line(Vector2(0, hh), Vector2(W, hh - 34), Color("ff3b21"), 9.0, true)
	draw_line(Vector2(0, hh), Vector2(W, hh - 34), Color("ffe08a"), 3.0, true)
	var logo: Texture2D = tex["logo_v"]
	var lw := minf(W - chw + 46.0, W * 0.66)
	var lsz := logo.get_size() * (lw / logo.get_width())
	var lr := Rect2(8, maxf(8.0, (hh - 30.0 - lsz.y) * 0.45), lsz.x, lsz.y)
	draw_texture_rect(logo, lr, false)
	ui["logo"] = lr
	var y := hh + 8.0
	var mh := 72.0 if H > 1000 else 66.0
	_mode_buttons(8, y, (W - 24) * 0.5, mh, 8.0, 31)
	y += mh + 10.0
	var sbh := 56.0 if H > 1000 else 52.0
	_controls_equal(8, y, W - 16, sbh, 23)
	y += sbh + 16.0
	# 料理橫幅：選中的那道放大成焦點卡
	var gap := 8.0
	var unit := (H - 10.0 - y - gap * 4) / 5.5
	var sk := 7.0
	for i in range(5):
		var h := unit * (1.5 if i == sel else 1.0)
		var pts := PackedVector2Array([Vector2(8, y + sk), Vector2(W - 8, y - sk), Vector2(W - 8, y + h - sk), Vector2(8, y + h + sk)])
		_port_tile(i, pts, i == sel, h)
		y += h + gap

func _port_tile(i: int, pts: PackedVector2Array, picked: bool, h: float) -> void:
	var d: Dictionary = DISHES[i]
	var id := "dish%d" % i
	var hit := Rect2(pts[0].x, pts[0].y - 7.0, pts[1].x - pts[0].x, h)
	if _is_down(id):
		for k in range(pts.size()):
			pts[k] += Vector2(0, 4)
	var shp := PackedVector2Array()
	for v in pts:
		shp.append(v + Vector2(0, 6))
	draw_colored_polygon(shp, Color(0, 0, 0, 0.55))
	if picked:
		draw_polyline(_closed(pts), Color(1.0, 0.66, 0.1, 0.34 + 0.12 * sin(t_anim * 5.0)), 16.0, true)
	_poly_tex(tex["hero_" + d.id], pts, Color(1.08, 1.08, 1.08) if picked else Color(0.95, 0.95, 0.95), Vector2(0.5, 0.52))
	_grad_poly(PackedVector2Array([pts[0], pts[0].lerp(pts[1], 0.74), pts[3].lerp(pts[2], 0.74), pts[3]]), [Color(0.07, 0.02, 0, 0.90), Color(0.07, 0.02, 0, 0.0), Color(0.07, 0.02, 0, 0.0), Color(0.07, 0.02, 0, 0.90)])
	draw_polyline(_closed(pts), Color("140805"), 8.0, true)
	draw_polyline(_closed(pts), Color("ffe36a") if picked else Color("c9822a"), 5.0 if picked else 3.0, true)
	var x0 := pts[0].x
	var y0 := pts[0].y - 5.0
	var md := clampf(unit_clamp(h) * 0.50, 40.0, 56.0)
	var nfs := _fit(d.name, int(clampf(h * 0.36, 32.0, 50.0)), pts[1].x - x0 - md * 2.3 - 40.0, 28)
	txt(d.name, Vector2(x0 + 18, y0 + h * 0.52), nfs, Color("fff27a") if picked else Color.WHITE, -1, HORIZONTAL_ALIGNMENT_LEFT, 10, Color("200a02"))
	_diff_stars(x0 + 20, y0 + h * 0.77, clampf(unit_clamp(h) * 0.11, 9.0, 13.0), d.stars)
	_medals(d.id, pts[1].x - 10.0, y0 + h * (0.42 if picked else 0.50), md)
	if picked:
		var tfs := 23
		var sr := clampf(unit_clamp(h) * 0.11, 9.0, 13.0)
		var tag := Rect2(x0 + 20.0 + sr * 6.9 + 18.0, y0 + h * 0.77 - tfs * 0.72, 112.0, tfs * 1.44)
		if tag.end.x < pts[1].x - md * 2.3 - 14.0:
			_plate(tag, Color("e0301f"), 9.0)
			txt_center("▶ 開火", tag, tfs, Color.WHITE, 4)
	buttons.append({"rect": hit, "id": id, "enabled": true})
	ui["card_%d" % i] = hit

func unit_clamp(h: float) -> float:
	return minf(h, 130.0)

func _tw(t: String, size: int) -> float:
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
	if d == "chicken":
		list.append(["serve", "撈起瀝油", Color("b5651d"), true])
	else:
		list.append(["serve", "起鍋", Color("b5651d"), true])
	return list

func _draw_play() -> void:
	var W := VS.x
	var H := VS.y
	var port := layout_kind == "port"
	var base: float = minf(W, H)
	var acts := _action_buttons()
	var cm := _console_metrics()
	var bottom_h: float = cm.h
	var top_h := 60.0 if port else clampf(base * 0.085, 54, 68)
	var top_fs := 26 if port else int(clampf(top_h * 0.44, 24, 30))
	var y_top := 8.0
	var back_w := top_h * 1.5
	_btn("back", Rect2(8, y_top, back_w, top_h), "返回", Color("4a3a30"), top_fs)
	var mode_name := "教學" if mode == "tutorial" else "實戰"
	var title := "%s・%s" % [DISHES[dish_idx].name, mode_name]
	var content_top := y_top + top_h + 8
	if port:
		_title_capsule(title, Rect2(back_w + 16, y_top, W - back_w - 24, top_h), 30)
		_controls_equal(8, content_top, W - 16, 58, 24)
		content_top += 58 + 10
	else:
		_top_controls(W - 8, y_top, top_h, top_fs)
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
		gauge_r = Rect2(10, content_top + 2, gw, ch_h - 8)
		var chw := clampf(W * 0.22, 220, 310)
		var bw_ := clampf(W * 0.29, 300, 400)
		var bh_ := clampf(ch_h * 0.34, 108, 190)
		bub_r = Rect2(W - bw_ - 10, content_top + 2, bw_, bh_)
		chef_r = Rect2(W - chw - 8, content_top + bh_ + 14, chw, ch_h - bh_ - 16)
		stage = Rect2(gauge_r.end.x + 6, content_top, W - chw - gauge_r.end.x - 14, ch_h)
	elif layout_kind == "square":
		var gw := clampf(W * 0.15, 132, 156)
		gauge_r = Rect2(10, content_top + 2, gw, ch_h * 0.80)
		var chw := clampf(W * 0.27, 200, 270)
		var bh_ := clampf(ch_h * 0.30, 130, 180)
		var bw_ := clampf(W * 0.34, 300, 370)
		bub_r = Rect2(W - bw_ - 10, content_top + 2, bw_, bh_)
		chef_r = Rect2(W - chw - 4, content_top + bh_ + 26, chw, ch_h - bh_ - 30)
		stage = Rect2(gauge_r.end.x + 4, content_top + 20, chef_r.position.x - gauge_r.end.x + 20, ch_h - 24)
	else:
		var band_h := clampf(ch_h * 0.29, 130, 280)
		var chw := W * 0.37
		chef_r = Rect2(W - chw, content_top, chw, band_h)
		var bw_ := W - chw - 8
		var nl_: int = wrap_lines(bubble_text if bubble_text != "" else "好了沒？", 28, bw_ - 28).size()
		var bh_ := clampf(nl_ * 34.0 + 34.0, minf(110.0, band_h - 8), band_h - 8)
		bub_r = Rect2(6, content_top + (band_h - 8 - bh_) * 0.5, bw_, bh_)
		var gw := 104.0
		gauge_r = Rect2(6, content_top + band_h + 4, gw, ch_h - band_h - 10)
		stage = Rect2(gw + 4, content_top + band_h, W - gw - 4, ch_h - band_h - 6)
	ui["stage"] = stage
	ui["chef"] = chef_r
	ui["gauge"] = gauge_r
	_draw_stage(stage)
	_draw_gauge(gauge_r)
	_draw_chef(chef_r, bub_r)
	_draw_console(acts, cm)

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

func _draw_food_layers(imgs: Array, r: Rect2, mod: Color, rot_center := false) -> void:
	# 支援巢狀疊加：imgs 可能是 [a, b, m] 或 [[a,b,m], [c,d,m2], blend]
	if imgs[0] is Array:
		_draw_food_layers(imgs[0], r, mod, rot_center)
		var bl: float = imgs[2]
		if bl > 0.005:
			_draw_food_layers(imgs[1], r, Color(mod.r, mod.g, mod.b, mod.a * bl), rot_center)
		return
	var a1: Texture2D = tex[imgs[0]]
	var a2: Texture2D = tex[imgs[1]]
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
	var round_pan := d in ["egg", "scramble", "greens"]
	var pan_name := "pot_deep" if d == "chicken" else "pan_skillet"
	var ref: Texture2D
	if has_food:
		var first = imgs[0]
		while first is Array:
			first = first[0]
		ref = tex[first]
	else:
		ref = tex[pan_name]
	var shake := Vector2(sin(t_anim * 60.0), cos(t_anim * 47.0)) * 6.0 * float(anim.shake)
	shake.x += sin(float(anim.stir) * PI * 4.0) * 10.0 * float(anim.stir)
	if anim.flip <= 0.0 and float(fx.land) > 0.0:
		shake.y += sin(float(fx.land) * PI * 3.0) * 7.0 * float(fx.land)
	var avail := stage.grow(-4)
	var ts := ref.get_size()
	var sc: float = minf(avail.size.x * 0.95 / ts.x, avail.size.y * 0.86 / ts.y)
	var psz := ts * sc
	var pan_rect := Rect2(Vector2(stage.get_center().x - psz.x * 0.5, stage.get_center().y - psz.y * 0.5 - stage.size.y * 0.02) + shake, psz)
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
	var drop: float = anim.drop
	var dp := 1.0 - drop
	var drop_off := 0.0
	var drop_scale := 1.0
	if drop > 0.0:
		drop_off = -(1.0 - _ease_out_cubic(minf(dp / 0.7, 1.0))) * psz.y * 0.9
		if dp > 0.7:
			var q := (dp - 0.7) / 0.3
			drop_scale = 1.0 + sin(q * PI) * 0.08
	if not has_food:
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
		if absf(rot) > 0.0001:
			draw_set_transform(r.get_center(), rot, Vector2.ONE)
			_draw_food_layers(imgs, Rect2(-r.size * 0.5, r.size), mod)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_draw_food_layers(imgs, r, mod)
		ui["food"] = r
		var sw := 0.0
		if flip > 0.0:
			sw = fp
		elif anim.stir > 0.0:
			sw = 1.0 - float(anim.stir)
		if sw > 0.0:
			_draw_spatula_sweep(center, psz, sw, flip > 0.0)
	_draw_particles(center - Vector2(0, lift * 0.3), psz, stage.position.y)
	var kr := clampf(minf(stage.size.x, stage.size.y) * 0.065, 22, 40)
	_draw_knob(Vector2(stage.end.x - kr - 8, stage.end.y - kr - 8), kr)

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
	draw_colored_polygon(pts, Color(0.75, 0.76, 0.80, 0.95))
	draw_line(head + dir * L * 0.05, head + dir * L * 0.9, Color(0.25, 0.15, 0.10), L * 0.06)

func _draw_oil_sheen(c: Vector2, rx: float, ry: float, pouring: float) -> void:
	var p := _smooth(pouring)
	var grow := 0.55 + 0.45 * p
	var pts := PackedVector2Array()
	for i in range(48):
		var a := i / 48.0 * TAU
		var wob := 1.0 + 0.035 * sin(a * 3.0 + t_anim * 2.2) + 0.02 * sin(a * 5.0 - t_anim * 3.1)
		pts.append(c + Vector2(cos(a) * rx * grow * wob, sin(a) * ry * grow * wob))
	draw_colored_polygon(pts, Color(1.0, 0.86, 0.35, 0.30 * p))
	# 流動高光
	var hp := PackedVector2Array()
	var hc := c + Vector2(-rx * 0.3 + sin(t_anim * 1.3) * rx * 0.06, -ry * 0.35)
	for i in range(24):
		var a := i / 24.0 * TAU
		hp.append(hc + Vector2(cos(a) * rx * 0.35, sin(a) * ry * 0.22))
	draw_colored_polygon(hp, Color(1, 1, 0.9, 0.30 * p))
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
	match S.dish:
		"egg": return [125.0, 175.0]
		"steak":
			if S.flips == 0 or not S.butter: return [195.0, 235.0] if not S.butter else [150.0, 185.0]
			return [145.0, 180.0]
		"scramble": return [120.0, 165.0]
		"greens": return [170.0, 210.0]
		"chicken":
			if S.food and S.core > 70.0: return [183.0, 197.0]
			return [155.0, 175.0]
	return [140.0, 180.0]

func _draw_gauge(r: Rect2) -> void:
	if r.size.x <= 0:
		return
	var port := layout_kind == "port"
	_steel(r, 0.6)
	var title := "油溫" if S.dish == "chicken" else "鍋溫"
	var tfs := int(clampf(r.size.x * 0.32, 26, 34))
	txt_center(title, Rect2(r.position.x, r.position.y + 4, r.size.x, tfs * 1.3), tfs, Color.WHITE, 4)
	var vfs := int(clampf(r.size.x * 0.28, 26, 32))
	txt_center("%d°C" % int(round(S.pan)), Rect2(r.position.x, r.position.y + tfs * 1.4, r.size.x, vfs * 1.3), vfs, Color("ffe08a"), 5)
	var top := r.position.y + tfs * 1.4 + vfs * 1.5
	var bot := r.end.y - vfs * 2.6
	var bw := clampf(r.size.x * 0.26, 18, 40)
	var bx := r.position.x + r.size.x * (0.30 if not port else 0.5) - bw * 0.5
	var bh := bot - top
	if bh < 30:
		return
	# 漸層：下藍→綠→黃→橘→紅
	var segs := 24
	for i in range(segs):
		var f := 1.0 - float(i) / segs
		var col := _temp_color(f)
		draw_rect(Rect2(bx, top + bh * float(i) / segs, bw, bh / segs + 1), col)
	draw_rect(Rect2(bx, top, bw, bh), Color(1, 1, 1, 0.7), false, 2)
	var lo: float = _temp_range()[0]
	var hi: float = _temp_range()[1]
	var frac := clampf((S.pan - lo) / (hi - lo), 0, 1)
	var my := bot - bh * frac
	# 安全區
	var zone := _safe_zone()
	if mode == "tutorial":
		var z1 := bot - bh * clampf((zone[1] - lo) / (hi - lo), 0, 1)
		var z0 := bot - bh * clampf((zone[0] - lo) / (hi - lo), 0, 1)
		draw_rect(Rect2(bx - 6, z1, bw + 12, z0 - z1), Color(0.3, 1.0, 0.4, 0.28))
		draw_rect(Rect2(bx - 6, z1, bw + 12, z0 - z1), Color("7dff8a"), false, 3)
	# 指針
	var px := bx + bw + 4
	draw_colored_polygon(PackedVector2Array([Vector2(px, my - 10), Vector2(px + 16, my), Vector2(px, my + 10)]), Color.WHITE)
	draw_line(Vector2(bx - 6, my), Vector2(bx + bw + 4, my), Color.WHITE, 4)
	# 狀態字
	var in_zone: bool = S.pan >= zone[0] and S.pan <= zone[1]
	var status := ""
	var scol := Color.WHITE
	if S.pan > 210.0 and S.dish != "steak":
		status = "危險"; scol = Color("ff5a4a")
	elif in_zone:
		status = "安全"; scol = Color("6dff7f")
	elif S.pan < zone[0]:
		status = "偏低"; scol = Color("8fd0ff")
	else:
		status = "偏高"; scol = Color("ffb04a")
	if mode == "battle" and status != "危險":
		status = HEAT_NAMES[S.heat]
		scol = Color.WHITE
	var sfs := int(clampf(r.size.x * 0.28, 27, 32))
	txt_center(status, Rect2(r.position.x, r.end.y - sfs * 2.3, r.size.x, sfs * 1.3), sfs, scol, 5)
	txt_center(HEAT_NAMES[S.heat] if mode == "tutorial" else "", Rect2(r.position.x, r.end.y - sfs * 1.15, r.size.x, sfs * 1.1), maxi(int(sfs * 0.85), 24), Color("ffe9b0"), 4)

func _temp_color(f: float) -> Color:
	if f < 0.25: return Color("3a7bff").lerp(Color("35c46a"), f / 0.25)
	if f < 0.5: return Color("35c46a").lerp(Color("f2d23a"), (f - 0.25) / 0.25)
	if f < 0.75: return Color("f2d23a").lerp(Color("ff8a2a"), (f - 0.5) / 0.25)
	return Color("ff8a2a").lerp(Color("f02a1a"), (f - 0.75) / 0.25)

# ---------- 大廚與氣泡 ----------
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
		draw_set_transform(pivot + base_off, 0.0, scl * (1.0 + 0.03 * _smooth(mix)))
		draw_tex_fit(chef_texture_for(fx.chef_prev), Rect2(cr.position - pivot, cr.size), Color(1, 1, 1, k_old))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var pop := 0.94 + 0.06 * e if mix < 1.0 else 1.0
	draw_set_transform(pivot + base_off, 0.0, scl * pop)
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
	draw_colored_polygon(PackedVector2Array([Vector2(tail_x, lb.end.y - 2), Vector2(tail_x + 26, lb.end.y - 2), Vector2(tail_x + 30, lb.end.y + 24)]), Color(1, 1, 1, 0.96 * al))
	var fs := int(clampf(minf(br.size.x, br.size.y) * 0.25, 28, 36))
	var lines := wrap_lines(bubble_text, fs, br.size.x - 28)
	while lines.size() * fs * 1.22 > br.size.y - 10 and fs > 22:
		fs -= 1
		lines = wrap_lines(bubble_text, fs, br.size.x - 28)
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

func _draw_result_photo(img_r: Rect2) -> void:
	var it := _result_image()
	var rt: float = clampf(float(fx.result_t) / 0.55, 0.0, 1.0)
	var rsc := 0.7 + 0.3 * _ease_out_back(rt)
	draw_set_transform(img_r.get_center(), 0.0, Vector2(rsc, rsc))
	var shown := draw_tex_fit(it, Rect2(-img_r.size * 0.5, img_r.size))
	shown = Rect2(img_r.get_center() + shown.position * rsc, shown.size * rsc)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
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
	var top_h := 60.0 if port else clampf(base * 0.085, 54, 68)
	var top_fs := 23 if port else int(clampf(top_h * 0.44, 24, 30))
	_btn("back", Rect2(8, 8, 84 if port else top_h * 1.5, top_h), "返回", Color("4a3a30"), top_fs + (3 if port else 0))
	if port:
		_controls_equal(100, 8, W - 108, top_h, top_fs)
	else:
		_top_controls(W - 8, 8, top_h, top_fs)
	var bh := 92.0 if port else clampf(base * 0.12, 80, 100)
	var btn_y := H - bh - 12
	var top := top_h + 18
	var avail := btn_y - top - 10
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
		while need + 280 > avail and cfs > 24:
			cfs -= 1
			need = _result_card(Rect2(8, top, cw, 0), cfs, false)
		var rest := maxf(avail - need - 12, 220.0)
		var chef_h := clampf(rest * 0.44, 126, 310)
		var img_h := clampf(rest - chef_h, 120, 390)
		var spare := maxf(rest - chef_h - img_h, 0.0)
		img_r = Rect2(8, top + spare * 0.3, cw, img_h)
		card = Rect2(8, img_r.end.y + 6 + spare * 0.2, cw, need)
		var cy := card.end.y + 6
		var band := btn_y - cy - 8
		chef_r = Rect2(W * 0.60, cy, W * 0.40 - 4, band)
		bub_r = Rect2(8, cy + maxf(band - 190, 0) * 0.3, W * 0.60 - 4, minf(band - 6, 190))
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
	_btn("retry", Rect2(W * 0.5 - bw - 8, btn_y, bw, bh), "再煎一次", Color("e08a1e"), bfs)
	_btn("next", Rect2(W * 0.5 + 8, btn_y, bw, bh), "下一道料理", Color("2e8b3a"), bfs)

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
	  state: function(){ window.__chCall('state'); return JSON.parse(window.__chState || '{}'); },
	  press: function(id){ window.__chCall('press:' + id); },
	  step: function(sec){ window.__chCall('step:' + sec); },
	  buttons: function(){ window.__chCall('buttons'); return JSON.parse(window.__chButtons || '[]'); }
	};
	""", true)

func _js_call(args: Array) -> void:
	var cmd := str(args[0])
	if cmd.begins_with("press:"):
		unlock_audio()
		_press(cmd.substr(6))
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
		"bubble": bubble_text, "chef": chef_mood, "dish": dish_idx,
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
