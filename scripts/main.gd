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
	{"id": "greens", "name": "蒜香炒青菜", "stars": 2, "desc": "爆香蒜頭・大火快炒\n收汁剛好就起鍋", "img": "greens_1"},
	{"id": "chicken", "name": "香脆炸雞腿", "stars": 3, "desc": "中小火炸熟內部\n最後高溫搶酥逼油", "img": "chicken_2"},
]
const PERSONAS := ["toxic", "gentle", "mute"]
const PERSONA_NAMES := {"toxic": "毒舌大廚", "gentle": "溫柔師父", "mute": "靜音"}

var font: Font
var tex := {}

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
	"heat_high": "disgust", "heat_low": "disgust", "no_oil": "disgust", "oil_cold": "disgust", "watery": "disgust",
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
const BGM_DB := -15.0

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
		tex["plated_" + d] = load(IMG + "plated_%s.png" % d)
	for n in ["egg_light", "scramble_light", "greens_light", "chicken_light", "steak_light", "steak_butter"]:
		tex[n] = load(IMG + n + ".png")
	for n in ["icon_oil", "icon_egg", "icon_spatula", "icon_butter", "icon_garlic", "icon_greens", "icon_chicken", "icon_plate", "icon_flame", "icon_hat"]:
		tex[n] = load(IMG + n + ".png")
	for n in ["plated_chicken_burnt", "plated_chicken_raw", "plated_chicken_soggy", "plated_egg_burnt", "plated_egg_raw", "plated_greens_burnt", "plated_greens_raw", "plated_scramble_burnt", "plated_scramble_raw", "plated_steak_burnt", "plated_steak_outraw", "plated_steak_rare"]:
		tex[n] = load(IMG + n + ".webp")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_load_save()   # 先讀存檔，音訊初始化時才能套用上次的音樂／音效開關
	_setup_audio()
	mode = save.get("mode", "tutorial")
	get_viewport().size_changed.connect(_on_resize)
	_setup_js()
	_on_resize()

func _on_resize() -> void:
	VS = get_viewport_rect().size
	var a := VS.x / maxf(VS.y, 1.0)
	if a >= 1.3:
		layout_kind = "land"
	elif a >= 0.8:
		layout_kind = "square"
	else:
		layout_kind = "port"
	queue_redraw()

# =====================================================================
# 存檔（版本化，永不刪除舊存檔；新版格式只做補欄位）
# =====================================================================
func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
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
	for n in ["ignite", "click", "oil", "crack", "flip", "butter", "stir", "plate", "drop", "grade_s", "grade_a", "grade_b", "grade_fail", "tap"]:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/audio/%s.ogg" % n)
		p.bus = "Master"
		add_child(p)
		sfx[n] = p
	sizzle = _loop_player("sizzle")
	fryp = _loop_player("fry")
	ambient = _loop_player("ambient")
	voice = AudioStreamPlayer.new()
	add_child(voice)
	_setup_music_buses()
	for i in range(2):
		var bp := AudioStreamPlayer.new()
		bp.bus = "Music"
		bp.volume_db = -60
		add_child(bp)
		bgm.append(bp)
	bgm_danger = AudioStreamPlayer.new()
	var dl: AudioStreamOggVorbis = load("res://assets/audio/bgm_danger_layer.ogg")
	dl.loop = true
	bgm_danger.stream = dl
	bgm_danger.bus = "Music"
	bgm_danger.volume_db = -60
	add_child(bgm_danger)
	jingle = AudioStreamPlayer.new()
	jingle.bus = "Music"
	jingle.volume_db = -9.0
	add_child(jingle)
	_apply_volume()

func _setup_music_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Music")
		AudioServer.set_bus_send(i, "Master")
	if AudioServer.get_bus_index("SFX") == -1:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "SFX")
		AudioServer.set_bus_send(i, "Master")
	for p in sfx.values():
		p.bus = "SFX"
	sizzle.bus = "SFX"
	fryp.bus = "SFX"
	ambient.bus = "SFX"
	voice.bus = "SFX"

func _loop_player(n: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var st: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n)
	st.loop = true
	p.stream = st
	p.volume_db = -60
	add_child(p)
	return p

func _apply_volume() -> void:
	var v := float(save.get("volume", 0.8))
	var muted := bool(save.get("muted", false))
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(v, 0.0001, 1.0)))
	# 「音效」開關只控制音效／環境音／配音；配樂由「音樂」開關獨立控制
	var si := AudioServer.get_bus_index("SFX")
	if si != -1:
		AudioServer.set_bus_mute(si, muted or v <= 0.0)
	var mi := AudioServer.get_bus_index("Music")
	if mi != -1:
		AudioServer.set_bus_mute(mi, bool(save.get("music_off", false)) or v <= 0.0)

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
	ambient.volume_db = -16.0
	_update_bgm(0.0)

func play_sfx(n: String, pitch := 1.0, vol_db := 0.0) -> void:
	if not sfx.has(n):
		return
	var p: AudioStreamPlayer = sfx[n]
	p.pitch_scale = pitch
	p.volume_db = vol_db
	p.play()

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
	voice.stream = load(path)
	voice.volume_db = 1.5
	voice.play()

func _bgm_stream(track: String) -> AudioStreamOggVorbis:
	var st: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % track)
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
		np_.volume_db = -60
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
		bp.volume_db = BGM_DB + linear_to_db(maxf(g, 0.0005)) + bgm_duck_db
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
	bgm_danger.volume_db = -17.0 + linear_to_db(maxf(danger_gain * upbeat_on, 0.0005)) + bgm_duck_db

func target_stopped(i: int) -> bool:
	return not (i == bgm_active and bgm_track != "")

func play_jingle(success: bool) -> void:
	if jingle == null:
		return
	jingle.stream = load("res://assets/audio/%s.ogg" % ("bgm_result_success" if success else "bgm_result_fail"))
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
	p.volume_db = lerpf(p.volume_db, target_db, clampf(dt * 4.0, 0, 1))
	other.volume_db = lerpf(other.volume_db, -60.0, clampf(dt * 4.0, 0, 1))
	# 鍋溫越高，滋滋聲頻率（音高）越高
	var pitch := clampf(0.78 + (temp - 90.0) / 200.0, 0.7, 1.45)
	p.pitch_scale = lerpf(p.pitch_scale, pitch, clampf(dt * 3.0, 0, 1))
	if screen != "play":
		sizzle.volume_db = lerpf(sizzle.volume_db, -60.0, dt * 4.0)
		fryp.volume_db = lerpf(fryp.volume_db, -60.0, dt * 4.0)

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
			say("garlic_in", "normal", 0.0, true)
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
	if S.stuck:
		S.bottom += 0.01 * dt

func _sim_steak(dt: float, pan: float) -> void:
	var contact := pan
	if not S.oil:
		contact = pan  # 牛排本身有油花
	# 中心溫度：熱傳導慢
	S.core += (contact - S.core) * (1.0 - exp(-dt * 0.015))
	# 表層梅納反應：只發生在接觸鍋面的那一面，高溫上升極快
	var sear := 0.0
	if pan > 140.0:
		sear = pow((pan - 140.0) / 70.0, 1.7) * 0.105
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
	if S.stuck:
		S.bottom += 0.025 * dt

func _sim_greens(dt: float, pan: float) -> void:
	if S.garlic and not S.greens:
		if pan > 120.0:
			S.garlic_brown += pow((pan - 120.0) / 80.0, 1.5) * 0.055 * dt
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

func _sim_chicken(dt: float, pan: float) -> void:
	if not S.food:
		return
	S.t_food += dt
	S.since_turn += dt
	# 中心熟度：熱傳導慢
	S.core += (pan - S.core) * (1.0 - exp(-dt * 0.028))
	# 外皮上色：油溫高時非常快
	if pan > 130.0:
		S.surf += pow((pan - 130.0) / 60.0, 2.6) * 0.105 * dt
	# 吸油：油溫太低
	if pan < 150.0:
		S.absorb += (150.0 - pan) / 50.0 * 0.060 * dt
		S.low_time += dt
	if pan > 198.0:
		S.hot_time += dt
	# 搶酥：內部熟了之後，高油溫讓外皮酥脆並逼出油
	if S.core > 70.0 and pan >= 180.0 and pan <= 200.0:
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
	if d == "steak" and S.core > 54.0 and S.core < 61.0 and S.side_a > 0.4 and S.side_b > 0.4:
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
				reasons.append("蛋白還沒完全凝固，再煎一下下會更好。"); heat_score -= 20; visual = "raw"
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
			done_text = "五分熟" if core >= 54.0 and core <= 65.0 else ("三分熟・偏生" if core < 54.0 else ("七分熟" if core <= 70.0 else "全熟"))
			if core < 45.0:
				fatal = true; reasons.append("太早起鍋，裡面還是生的，切開都在流血水！"); visual = "raw"
			elif core < 52.0:
				reasons.append("中心溫度不夠，比五分熟還生一些。"); visual = "raw"
			if smax > 1.25 and core < 54.0:
				fatal = true; reasons.append("大火一路催到底，外焦內生！外面焦黑裡面還是生的。"); visual = "burnt"
			elif smax > 1.25:
				reasons.append("表面煎到焦黑了，火候太猛。"); look -= 45; visual = "burnt"
			elif smax > 1.0:
				reasons.append("表面有點煎過頭，焦痕太深。"); look -= 20; visual = "over"
			if smin < 0.3:
				reasons.append("有一面幾乎沒有梅納焦痕，記得翻面並用大火封邊。" if S.flips > 0 else "完全沒翻面！只有一面有焦痕。")
				look -= 30
				if S.flips == 0 and visual == "perfect": visual = "raw"
			elif smin < 0.45:
				look -= 10
			if core > 70.0:
				reasons.append("煎太久，牛排已經全熟又柴了。"); visual = "over"; look -= 20
			if not S.butter:
				reasons.append("奶油蒜頭都沒下，少了香氣與光澤。"); look -= 15; heat_score -= 5
			if S.hot_time < 3.0:
				reasons.append("沒有用大火預熱封邊。"); heat_score -= 15
			look_text = "雙面金黃梅納焦痕" if look >= 85 else ("表面焦黑" if smax > 1.0 else ("焦痕不足" if smin < 0.3 else "色澤尚可"))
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
			if not S.garlic:
				reasons.append("沒有先爆香蒜頭，少了蒜香。"); look -= 15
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
			elif core < 62.0:
				if sf > 1.0:
					fatal = true; reasons.append("油溫太高，外焦內生！外面焦黑，裡面還是生肉。"); visual = "burnt"
				else:
					fatal = true; reasons.append("還沒炸熟，裡面還帶血水！"); visual = "raw"
			elif core < 70.0:
				reasons.append("內部還差一點熟，再炸一下。"); visual = "raw"
			if sf > 1.3:
				fatal = true; reasons.append("外皮炸到焦黑了！"); visual = "burnt"
			elif sf > 1.1:
				reasons.append("外皮顏色太深，偏焦。"); look -= 25; visual = "over"
			if sf > 1.3:
				look -= 60
			if S.absorb > 0.6:
				fatal = true; reasons.append("油溫太低，整支吸油軟爛，油膩膩的！"); visual = "over"
				look -= 40
			elif S.absorb > 0.3:
				reasons.append("油溫偏低，雞腿吸了一些油，不夠酥。"); look -= 20
			if S.crisp < 2.0 and not fatal:
				reasons.append("最後沒有拉高油溫搶酥逼油，外皮不夠酥脆。"); look -= 18
			elif S.crisp >= 2.0 and sf >= 0.5 and sf <= 1.1:
				look_text = "金黃酥脆・搶酥成功"
			if sf < 0.55 and not fatal and core >= 62.0:
				reasons.append("外皮還沒炸上色，顏色太淡，不夠金黃酥脆。"); look -= 20
				if visual == "perfect": visual = "raw"
			if core > 90.0:
				reasons.append("炸太久，肉變乾柴了。"); look -= 15
				if visual == "perfect": visual = "over"
			done_text = "內部全熟多汁" if core >= 70.0 and core <= 88.0 else ("內部未熟" if core < 70.0 else "過熟乾柴")
			if look_text == "":
				if visual == "burnt" or sf > 1.1:
					look_text = "外皮焦黑"
				elif S.absorb > 0.3:
					look_text = "吸油軟爛・外皮不酥"
				elif visual == "raw" or sf < 0.55:
					look_text = "外皮偏白・還沒上色"
				elif look >= 85:
					look_text = "金黃酥脆"
				else:
					look_text = "外皮偏白不夠酥"
			r["core"] = core
	doneness = _clamp_score(doneness)
	heat_score = _clamp_score(heat_score - (100.0 - doneness) * 0.25)
	look = _clamp_score(look)
	if fatal:
		look = minf(look, 30.0)   # 失敗的成品外觀不能還是滿分
	var total := doneness * 0.4 + heat_score * 0.3 + look * 0.3
	var grade := "B"
	if fatal or doneness < 45.0 or look < 35.0:
		grade = "失敗"
	elif total >= 88.0 and doneness >= 85.0:
		grade = "S"
		if visual != "perfect":
			grade = "A"   # 外觀不是完美狀態（例如外皮偏白、邊緣微焦）不給 S
	elif total >= 74.0:
		grade = "A"
	elif total >= 55.0:
		grade = "B"
	else:
		grade = "失敗"
	if reasons.is_empty():
		reasons.append("火候掌控完美，這道菜可以端上桌了！")
	result = {
		"grade": grade, "doneness": doneness, "heat": heat_score, "look": look, "total": total,
		"reasons": reasons, "done_text": done_text, "look_text": look_text, "visual": visual,
		"stars_heat": clampi(int(round(heat_score / 20.0)), 1, 5), "stars_look": clampi(int(round(look / 20.0)), 1, 5),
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
		chef_mood = "eating"
	elif grade == "失敗":
		chef_mood = "facepalm"
	fx.result_t = 0.0
	queue_redraw()

func _fail_voice_key(d: String, reasons: Array) -> String:
	var txt := " ".join(reasons)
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
				if a < 0.5: return "步驟 2：大火煎第一面，等底部出現金黃焦痕"
				return "步驟 3：第一面焦香了，按「翻面」！"
			if S.side_b < 0.45: return "步驟 4：繼續煎第二面，建立雙面梅納焦痕"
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
			if not S.garlic: return "步驟 2：鍋熱後按「爆香蒜頭」"
			if not S.greens:
				if S.garlic_brown < 0.35: return "步驟 3：蒜頭爆香中，聞到香味再按「下青菜」"
				return "步驟 3：蒜頭香了，快按「下青菜」！別讓蒜頭焦掉"
			if S.green < 0.85:
				if S.since_stir > 3.5: return "步驟 4：按「翻炒」！大火快炒保持翠綠"
				return "步驟 4：中大火快炒，記得翻炒，火太小會出水"
			return "步驟 5：收汁油亮時立刻按「起鍋」！"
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
	if screen == "result":
		fx.result_t = float(fx.result_t) + dt
	# 翻面落地回彈
	if anim.flip <= 0.0 and fx.land > 0.0:
		fx.land = maxf(0.0, float(fx.land) - dt * 3.0)

func _input(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	var pressed := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		pressed = true
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
		pressed = true
	if not pressed:
		return
	unlock_audio()
	# 轉成畫布座標
	var p: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * pos
	for b in buttons:
		if b.enabled and (b.rect as Rect2).has_point(p):
			fx.press_id = b.id
			fx.press_t = 0.0
			_press(b.id)
			get_viewport().set_input_as_handled()
			return

func _press(id: String) -> void:
	if id != "mute" and id != "vol" and id != "music" and not id.begins_with("heat"):
		play_sfx("tap", 1.0, -8.0)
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
			if v > 0.0:
				save["muted"] = false
			_apply_volume()
			_write_save()
		"mode_tutorial":
			mode = "tutorial"; save["mode"] = mode; _write_save()
		"mode_battle":
			mode = "battle"; save["mode"] = mode; _write_save()
		"back":
			screen = "title"; S = {}; voice.stop()
		"retry":
			start_dish(dish_idx)
		"next":
			start_dish((dish_idx + 1) % DISHES.size())
		_:
			if id.begins_with("dish"):
				start_dish(int(id.substr(4)))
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
	var out := []
	for para in s.split("\n"):
		var cur := ""
		for ch in para:
			var test: String = cur + ch
			if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and cur != "":
				out.append(cur)
				cur = ch
			else:
				cur = test
		out.append(cur)
	return out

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

const BTN_ICONS := {
	"oil": "icon_oil", "egg_in": "icon_egg", "scramble_in": "icon_egg", "flip": "icon_spatula", "stir": "icon_spatula",
	"turn": "icon_spatula", "butter": "icon_butter", "garlic": "icon_garlic", "greens_in": "icon_greens",
	"chicken_in": "icon_chicken", "serve": "icon_plate", "retry": "icon_flame", "next": "icon_plate",
}

func _press_scale(id: String) -> float:
	if fx.press_id != id:
		return 1.0
	var t: float = fx.press_t
	if t > 0.45:
		return 1.0
	if t < 0.08:
		return lerpf(1.0, 0.92, t / 0.08)
	var u := (t - 0.08) / 0.37
	return lerpf(0.92, 1.0, _ease_out_back(u))

func _btn(id: String, rect: Rect2, label: String, col: Color, fs: int, enabled := true, sub := "") -> void:
	buttons.append({"rect": rect, "id": id, "enabled": enabled})
	ui["btn_" + id] = rect
	var ps := _press_scale(id)
	var pushed := ps < 0.999
	if pushed:
		draw_set_transform(rect.get_center(), 0.0, Vector2(ps, ps))
		rect = Rect2(-rect.size * 0.5, rect.size)
	var c := col if enabled else col.darkened(0.55)
	rr(Rect2(rect.position + Vector2(0, 5), rect.size), Color(0, 0, 0, 0.35), rect.size.y * 0.32)
	rr(rect, c, rect.size.y * 0.32, Color(1, 1, 1, 0.55), 3)
	var gloss := Rect2(rect.position + Vector2(rect.size.x * 0.06, rect.size.y * 0.08), Vector2(rect.size.x * 0.88, rect.size.y * 0.36))
	rr(gloss, Color(1, 1, 1, 0.18 if enabled else 0.06), gloss.size.y * 0.5)
	var tc := Color.WHITE if enabled else Color(1, 1, 1, 0.6)
	var icon_name: String = BTN_ICONS.get(id, "")
	var text_rect := rect
	if icon_name != "":
		var ifs := fs
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, ifs).x
		var isz := rect.size.y * 0.50
		var gapx := rect.size.y * 0.12
		var padx := 16.0
		while ifs > 20 and isz + gapx + tw + padx > rect.size.x:
			ifs -= 1
			tw = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, ifs).x
		if isz + gapx + tw + padx <= rect.size.x:
			fs = ifs
			var gx := rect.position.x + (rect.size.x - (isz + gapx + tw)) * 0.5
			draw_texture_rect(tex[icon_name], Rect2(gx, rect.position.y + (rect.size.y - isz) * 0.5, isz, isz), false, Color(1, 1, 1, 1.0 if enabled else 0.5))
			text_rect = Rect2(gx + isz + gapx, rect.position.y, tw + 4, rect.size.y)
	if sub == "":
		txt_center(label, text_rect, fs, tc, 6)
	else:
		txt_center(label, Rect2(text_rect.position, Vector2(text_rect.size.x, text_rect.size.y * 0.62)), fs, tc, 6)
		txt_center(sub, Rect2(text_rect.position + Vector2(0, text_rect.size.y * 0.55), Vector2(text_rect.size.x, text_rect.size.y * 0.42)), int(fs * 0.62), Color(1, 1, 0.85), 4)
	if pushed:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _top_controls_width(h: float, fs: int) -> float:
	var gap := h * 0.18
	var mute_w := h * 1.75
	var vol_w := h * 1.25
	var per_label: String = PERSONA_NAMES[save.get("persona", "toxic")]
	var per_w: float = font.get_string_size(per_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + h * 0.9
	return mute_w * 2 + vol_w + per_w + gap * 3

func _top_controls(x_right: float, y: float, h: float, fs: int) -> void:
	# 由右至左：靜音、音量、大廚個性
	var gap := h * 0.18
	var mute_w := h * 1.75
	var vol_w := h * 1.25
	var per_label: String = PERSONA_NAMES[save.get("persona", "toxic")]
	var per_w: float = font.get_string_size(per_label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + h * 0.9
	var x := x_right - mute_w
	var muted := bool(save.get("muted", false))
	_btn("mute", Rect2(x, y, mute_w, h), "音效關" if muted else "音效開", Color("8b1e1e") if muted else Color("2f5d8a"), fs)
	# 音樂開關（獨立於音效）
	x -= gap + mute_w
	var moff := bool(save.get("music_off", false))
	_btn("music", Rect2(x, y, mute_w, h), "音樂關" if moff else "音樂開", Color("8b1e1e") if moff else Color("6a4a8a"), fs)
	x -= gap + vol_w
	var v := float(save.get("volume", 0.8))
	_btn("vol", Rect2(x, y, vol_w, h), "音量", Color("2f5d8a"), int(fs * 0.8), true, "大" if v > 0.6 else ("中" if v > 0.2 else "關"))
	x -= gap + per_w
	var pc: Color = {"toxic": Color("8a2f2f"), "gentle": Color("2f7a45"), "mute": Color("555555")}[save.get("persona", "toxic")]
	_btn("persona", Rect2(x, y, per_w, h), per_label, pc, fs)
	ui["top_controls_left"] = x

func _draw_sound_icons() -> void:
	pass

func _draw_title() -> void:
	draw_bg("bg_menu")
	draw_rect(Rect2(Vector2.ZERO, VS), Color(0.05, 0.02, 0.0, 0.30))
	var W := VS.x
	var H := VS.y
	var port := layout_kind == "port"
	var base: float = minf(W, H)
	# 標題
	var title_fs := int(clampf(base * 0.085, 34, 78))
	var top_h := title_fs * 1.35
	txt_center("火候大師：廚房實戰", Rect2(0, H * 0.012, W, top_h), title_fs, Color("ffe08a"), 10)
	# 控制列
	var ch := clampf(base * 0.075, 46, 70)
	var cfs := int(clampf(ch * 0.42, 22, 30))
	var ctrl_y := top_h + H * 0.012
	if port:
		ctrl_y = H * 0.012 + top_h + 6
	var tc_right := W - 12
	if port:
		# 直向：控制列置中排在標題下方，避免與標題重疊
		tc_right = W * 0.5 + _top_controls_width(ch, cfs) * 0.5
	_top_controls(tc_right, ctrl_y, ch, cfs)
	# 模式切換
	var mode_y := ctrl_y + ch + H * 0.012
	var mw := clampf(W * (0.42 if port else 0.2), 150, 300)
	var mh := clampf(base * 0.08, 52, 74)
	var mfs := int(clampf(mh * 0.44, 24, 34))
	var mx := W * 0.5 - mw - 8
	_btn("mode_tutorial", Rect2(mx, mode_y, mw, mh), "教學模式", Color("2e8b3a") if mode == "tutorial" else Color("3a4a3a"), mfs)
	_btn("mode_battle", Rect2(W * 0.5 + 8, mode_y, mw, mh), "實戰模式", Color("c0392b") if mode == "battle" else Color("4a3a3a"), mfs)
	if mode == "tutorial":
		rr(Rect2(mx, mode_y, mw, mh), Color(0, 0, 0, 0), mh * 0.32, Color("fff27a"), 5)
	else:
		rr(Rect2(W * 0.5 + 8, mode_y, mw, mh), Color(0, 0, 0, 0), mh * 0.32, Color("fff27a"), 5)
	# 料理卡片
	var area_top := mode_y + mh + H * 0.018
	var area_bottom := H - 10
	var n := DISHES.size()
	var cols := 5
	var rows := 1
	if layout_kind == "square":
		cols = 3; rows = 2
	elif port:
		cols = 1; rows = 5
	var gap := clampf(base * 0.02, 8, 20)
	var cw := (W - gap * (cols + 1)) / cols
	var chh := (area_bottom - area_top - gap * (rows - 1)) / rows
	if port:
		chh = minf(chh, cw * 0.42)
		cw = minf(cw, W - gap * 2)
	var total_h := chh * rows + gap * (rows - 1)
	var y0 := area_top + maxf(0.0, (area_bottom - area_top - total_h) * 0.5)
	for i in range(n):
		var cx := i % cols
		var cy := i / cols
		var in_row: int = cols if (cy < rows - 1 or n % cols == 0) else n % cols
		var row_w := in_row * cw + (in_row - 1) * gap
		var x := (W - row_w) * 0.5 + cx * (cw + gap)
		var y := y0 + cy * (chh + gap)
		_draw_card(i, Rect2(x, y, cw, chh))

func _draw_card(i: int, r: Rect2) -> void:
	var d: Dictionary = DISHES[i]
	rr(Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.4), 24)
	rr(r, Color(0.16, 0.10, 0.06, 0.90), 24, Color("f2c46b"), 4)
	var port := layout_kind == "port"
	var name_fs := int(clampf(minf(r.size.x, r.size.y) * (0.2 if port else 0.13), 24, 40))
	if port:
		name_fs = int(clampf(r.size.y * 0.30, 26, 40))
		var img_w := r.size.y * 1.25
		draw_tex_fit(tex[d.img], Rect2(r.position + Vector2(6, 4), Vector2(img_w, r.size.y - 8)))
		var tx := r.position.x + img_w + 8
		var tw := r.end.x - tx - 8
		txt(d.name, Vector2(tx, r.position.y + r.size.y * 0.40), name_fs, Color("fff4d6"), tw, HORIZONTAL_ALIGNMENT_LEFT, 5)
		var best := _best_text(d.id)
		txt(_stars(d.stars) + "  " + best, Vector2(tx, r.position.y + r.size.y * 0.78), int(name_fs * 0.72), Color("ffd24a"), tw, HORIZONTAL_ALIGNMENT_LEFT, 4)
	else:
		var img_h := r.size.y * 0.50
		draw_tex_fit(tex[d.img], Rect2(r.position + Vector2(8, 8), Vector2(r.size.x - 16, img_h)))
		txt_center(d.name, Rect2(r.position.x, r.position.y + img_h + 4, r.size.x, name_fs * 1.3), name_fs, Color("fff4d6"), 5)
		var dfs := int(clampf(name_fs * 0.62, 18, 26))
		var yy := r.position.y + img_h + name_fs * 1.45
		for ln in str(d.desc).split("\n"):
			txt(ln, Vector2(r.position.x, yy + dfs), dfs, Color.WHITE, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, 4)
			yy += dfs * 1.25
		txt_center(_stars(d.stars), Rect2(r.position.x, r.end.y - dfs * 2.7, r.size.x, dfs * 1.3), dfs, Color("ffd24a"), 4)
		txt_center(_best_text(d.id), Rect2(r.position.x, r.end.y - dfs * 1.45, r.size.x, dfs * 1.3), dfs, Color("9dffb0"), 4)
	buttons.append({"rect": r, "id": "dish%d" % i, "enabled": true})
	ui["card_%d" % i] = r

func _stars(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)

func _best_text(id: String) -> String:
	var b: Dictionary = save.best
	var a = b.get(id + "_tutorial", "－")
	var c = b.get(id + "_battle", "－")
	return "最佳 教%s／戰%s" % [a, c]

# =====================================================================
# 料理畫面
# =====================================================================
func _action_buttons() -> Array:
	var d: String = S.dish
	var heat_label: String = HEAT_NAMES[S.heat]
	var list := []
	match d:
		"egg":
			list = [["oil", "倒油", Color("c0392b"), not S.oil], ["egg_in", "打蛋", Color("d4a017"), not S.food]]
		"steak":
			list = [["flip", "翻面", Color("2e8b3a"), true], ["butter", "下奶油", Color("2266b3"), not S.butter]]
		"scramble":
			list = [["oil", "倒油", Color("c0392b"), not S.oil], ["scramble_in", "下蛋液", Color("d4a017"), not S.food], ["stir", "翻炒", Color("2e8b3a"), S.food]]
		"greens":
			list = [["garlic", "爆香蒜頭", Color("c0392b"), not S.garlic], ["greens_in", "下青菜", Color("d4a017"), S.garlic and not S.greens], ["stir", "翻炒收汁", Color("2e8b3a"), S.greens]]
		"chicken":
			list = [["chicken_in", "下油鍋", Color("c0392b"), not S.food], ["turn", "翻動雞腿", Color("2e8b3a"), S.food]]
	if d == "chicken":
		list.append(["serve", "撈起瀝油", Color("b5651d"), true])
	else:
		list.append(["serve", "起鍋", Color("b5651d"), true])
	return list

func _draw_play() -> void:
	draw_bg("bg_kitchen_stove")
	var W := VS.x
	var H := VS.y
	var base: float = minf(W, H)
	var d: String = S.dish
	# ---- 尺寸規劃 ----
	var top_h := clampf(base * 0.075, 46, 68)
	var top_fs := int(clampf(top_h * 0.42, 22, 30))
	var hint_h := clampf(base * 0.08, 50, 72) if mode == "tutorial" else 0.0
	var acts := _action_buttons()
	var n_act: int = acts.size()
	var heat_rows := 1
	var bottom_h := 0.0
	var port := layout_kind == "port"
	var btn_h := clampf(base * 0.12, 70, 110)
	if port:
		bottom_h = btn_h * 2 + 10 + 12
	else:
		bottom_h = btn_h + 14
	var y_top := 8.0
	# 頂列：返回 + 料理名 + 控制
	var back_w := top_h * 1.5
	_btn("back", Rect2(8, y_top, back_w, top_h), "返回", Color("4a3a30"), top_fs)
	_top_controls(W - 8, y_top, top_h, top_fs)
	var name_left: float = 8 + back_w + 8
	var name_right: float = ui["top_controls_left"] - 8
	var mode_name := "教學" if mode == "tutorial" else "實戰"
	if name_right - name_left > 120:
		txt_center("%s・%s" % [DISHES[dish_idx].name, mode_name], Rect2(name_left, y_top, name_right - name_left, top_h), int(clampf(top_h * 0.46, 22, 34)), Color("fff1c9"), 6)
	var content_top := y_top + top_h + 6
	# 教學提示
	if mode == "tutorial":
		var hw := W - 20
		var hr := Rect2(10, content_top, hw, hint_h)
		rr(hr, Color(0.05, 0.25, 0.10, 0.88), hint_h * 0.5, Color("8dff9e"), 4)
		var hfs := int(clampf(hint_h * 0.42, 22, 32))
		var lines := wrap_lines("◆ " + hint_text + " ◆", hfs, hw - 30)
		if lines.size() > 1:
			hfs = int(hfs * 0.86)
			lines = wrap_lines("◆ " + hint_text + " ◆", hfs, hw - 30)
		var lh := hfs * 1.2
		var yy := hr.position.y + (hint_h - lh * lines.size()) * 0.5 + hfs
		for ln in lines:
			txt(ln, Vector2(hr.position.x, yy), hfs, Color("eaffea"), hw, HORIZONTAL_ALIGNMENT_CENTER, 4)
			yy += lh
		ui["hint"] = hr
		content_top += hint_h + 6
	var content_bottom := H - bottom_h
	# ---- 各區塊 ----
	var stage := Rect2()
	var chef_r := Rect2()
	var bub_r := Rect2()
	var gauge_r := Rect2()
	if layout_kind == "land":
		var gw := clampf(W * 0.13, 120, 190)
		gauge_r = Rect2(12, content_top + 4, gw, content_bottom - content_top - 12)
		var chw := clampf(W * 0.22, 200, 320)
		chef_r = Rect2(W - chw - 8, content_top + (content_bottom - content_top) * 0.30, chw, (content_bottom - content_top) * 0.70)
		bub_r = Rect2(W - chw - clampf(W * 0.16, 160, 260) + 10, content_top + 4, chw + clampf(W * 0.16, 160, 260) - 30, (content_bottom - content_top) * 0.32)
		stage = Rect2(gauge_r.end.x + 6, content_top, chef_r.position.x - gauge_r.end.x - 6, content_bottom - content_top)
	elif layout_kind == "square":
		var gw := clampf(W * 0.15, 110, 160)
		gauge_r = Rect2(10, content_top + 4, gw, (content_bottom - content_top) * 0.72)
		var chw := clampf(W * 0.26, 170, 250)
		chef_r = Rect2(W - chw - 4, content_top + (content_bottom - content_top) * 0.34, chw, (content_bottom - content_top) * 0.66)
		bub_r = Rect2(gauge_r.end.x + 8, content_top + 2, W - gauge_r.end.x - 16, (content_bottom - content_top) * 0.30)
		stage = Rect2(gauge_r.end.x + 4, content_top + (content_bottom - content_top) * 0.28, chef_r.position.x - gauge_r.end.x, (content_bottom - content_top) * 0.72)
	else:
		# 直屏：大廚＋氣泡在上方，鍋子置中放大，溫度計在左
		var band_h := (content_bottom - content_top) * 0.30
		var chw := W * 0.40
		chef_r = Rect2(W - chw, content_top, chw, band_h)
		var bw_ := W - chw - 4
		var bfs := int(clampf(minf(bw_, band_h) * 0.24, 22, 38))
		var nl: int = wrap_lines(bubble_text if bubble_text != "" else "好了沒？", bfs, bw_ - 28).size()
		var bh_ := clampf(nl * bfs * 1.22 + bfs * 1.3, band_h * 0.42, band_h - 4)
		bub_r = Rect2(6, content_top + 2 + (band_h - 4 - bh_) * 0.5, bw_, bh_)
		var gw := clampf(W * 0.2, 64, 92)
		gauge_r = Rect2(6, content_top + band_h + 6, gw, (content_bottom - content_top - band_h) * 0.80)
		stage = Rect2(gw + 4, content_top + band_h, W - gw - 4, content_bottom - content_top - band_h)
	ui["stage"] = stage
	ui["chef"] = chef_r
	ui["gauge"] = gauge_r
	_draw_stage(stage)
	_draw_gauge(gauge_r)
	_draw_chef(chef_r, bub_r)
	_draw_bottom(acts, bottom_h, btn_h)

func _draw_bottom(acts: Array, bottom_h: float, btn_h: float) -> void:
	var W := VS.x
	var H := VS.y
	var port := layout_kind == "port"
	var fs := int(clampf(btn_h * 0.36, 24, 40))
	var y := H - bottom_h + 4
	var gap := 8.0
	if not port:
		# 一排：動作鈕 + 5 個火力鈕
		var n: int = acts.size() + 5
		var bw := (W - gap * (n + 1)) / n
		var x := gap
		for a in acts:
			_btn(a[0], Rect2(x, y, bw, btn_h), a[1], a[2], int(minf(fs, bw * 0.30)), a[3])
			x += bw + gap
		for h in range(5):
			_heat_btn(h, Rect2(x, y, bw, btn_h), int(minf(fs * 0.9, bw * 0.36)))
			x += bw + gap
	else:
		var n: int = acts.size()
		var bw := (W - gap * (n + 1)) / n
		var x := gap
		for a in acts:
			_btn(a[0], Rect2(x, y, bw, btn_h), a[1], a[2], int(minf(fs, bw * 0.34)), a[3])
			x += bw + gap
		y += btn_h + 10
		bw = (W - gap * 6) / 5
		x = gap
		for h in range(5):
			_heat_btn(h, Rect2(x, y, bw, btn_h), int(minf(fs * 0.86, bw * 0.40)))
			x += bw + gap

func _heat_btn(h: int, r: Rect2, fs: int) -> void:
	buttons.append({"rect": r, "id": "heat%d" % h, "enabled": true})
	ui["btn_heat%d" % h] = r
	var ps := _press_scale("heat%d" % h)
	if ps < 0.999:
		draw_set_transform(r.get_center(), 0.0, Vector2(ps, ps))
		r = Rect2(-r.size * 0.5, r.size)
	_heat_btn_draw(h, r, fs)
	if ps < 0.999:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _heat_btn_draw(h: int, r: Rect2, fs: int) -> void:
	var sel: bool = int(S.heat) == h
	var col: Color = HEAT_COLORS[h].darkened(0.25)
	if sel:
		col = HEAT_COLORS[h].lightened(0.05)
	rr(Rect2(r.position + Vector2(0, 5), r.size), Color(0, 0, 0, 0.35), 18)
	rr(r, col if (sel or S.heat != h) else col, 18, Color("fff27a") if sel else Color(1, 1, 1, 0.35), 6 if sel else 3)
	if sel:
		var pulse := 0.5 + 0.5 * sin(t_anim * 5.0)
		rr(r.grow(3), Color(0, 0, 0, 0), 20, Color(1, 0.95, 0.5, 0.4 + 0.5 * pulse), 4)
	txt_center(HEAT_NAMES[h], r, fs, Color.WHITE, 6)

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
			if mx > 1.0:
				out = _chain(["steak_2", "steak_light", "steak_3"], (mx - 1.0) / 0.35 * 2.0)
			elif S.flips == 0:
				out = _chain(["steak_0", "steak_2"], clampf(float(S.side_a) / 0.55, 0, 1) * 0.85)
			else:
				var both: float = minf(S.side_a, S.side_b)
				out = _chain(["steak_0", "steak_2"], clampf(both / 0.6, 0, 1))
			# 下奶油後：隨融化程度平滑換成奶油蒜頭融化態（焦掉時不換）
			if S.butter and mx <= 1.0:
				var bm: float = _smooth(clampf(float(S.butter_melt) * 1.3 + 0.15, 0, 1))
				out = [out, ["steak_butter", "steak_butter", 0.0], bm]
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
	var has_food: bool = not imgs.is_empty() and imgs[0] != ""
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
	# 翻面落地：平底鍋輕震回彈
	if anim.flip <= 0.0 and float(fx.land) > 0.0:
		shake.y += sin(float(fx.land) * PI * 3.0) * 7.0 * float(fx.land)
	var avail := stage.grow(-4)
	var ts := ref.get_size()
	var sc: float
	if has_food:
		sc = minf(avail.size.x * 0.92 / ts.x, avail.size.y * 0.92 / ts.y)
	else:
		var refw: float = tex[d + "_1"].get_size().x
		sc = minf(avail.size.x * 0.92 / refw, avail.size.y * 0.92 / refw)
	var psz := ts * sc
	var pan_rect := Rect2(Vector2(stage.get_center().x - psz.x * 0.5, stage.get_center().y - psz.y * 0.5 + stage.size.y * 0.03) + shake, psz)
	var body_cx := pan_rect.position.x + psz.x * (0.5 if (has_food or d == "chicken") else 0.40)
	_draw_flame(Vector2(body_cx, pan_rect.end.y + psz.y * 0.02), psz.x * 0.42)
	draw_set_transform(Vector2(body_cx, pan_rect.end.y - psz.y * 0.02), 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, psz.x * 0.42, Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var center := Vector2(body_cx, pan_rect.position.y + psz.y * 0.50)
	# 翻面：進度 0→1，拋物線弧度＋3D 壓扁翻轉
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
		# 食材從上方落入，落鍋時微微壓扁擴散再回彈
		drop_off = -(1.0 - _ease_out_cubic(minf(dp / 0.7, 1.0))) * psz.y * 0.9
		if dp > 0.7:
			var q := (dp - 0.7) / 0.3
			drop_scale = 1.0 + sin(q * PI) * 0.08
	if not has_food:
		draw_texture_rect(ref, pan_rect, false)
		if d != "chicken" and float(fx.oil) > 0.01:
			_draw_oil_sheen(center, psz.x * 0.33, psz.y * 0.30, float(fx.oil))
		elif d == "greens" and S.get("garlic", false):
			pass
	else:
		var mod := Color.WHITE
		if d == "chicken" and S.absorb > 0.3:
			mod = Color(0.86, 0.80, 0.64)
		if S.stuck:
			mod = Color(0.82, 0.74, 0.64)
		var hh := psz.y * sq
		var ww := psz.x * drop_scale
		var cy := center.y - lift + drop_off
		var r := Rect2(center.x - ww * 0.5 + (pan_rect.position.x + psz.x * 0.5 - center.x), cy - hh * 0.5 * drop_scale + hh * 0.5 * (drop_scale - 1.0), ww, hh * drop_scale)
		# 翻面空中陰影（離鍋越高陰影越小越淡）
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
		# 鍋鏟掃過：翻面／翻炒時從右側掃入再退出（使用精緻鍋鏟圖示）
		var sw := 0.0
		if flip > 0.0:
			sw = fp
		elif anim.stir > 0.0:
			sw = 1.0 - float(anim.stir)
		if sw > 0.0:
			_draw_spatula_sweep(center, psz, sw, flip > 0.0)
	# 粒子
	for p in particles:
		var pp := center + Vector2(p.x * psz.x, p.y * psz.y - psz.y * 0.05) - Vector2(0, lift * 0.3)
		var life: float = p.life
		var age: float = p.get("age", 1.0)
		var fin := clampf(age * 4.0, 0.0, 1.0)
		match p.k:
			"steam":
				pp.x += sin(age * 3.0 + p.s * 9.0) * psz.x * 0.02
				var sa := 0.30 * minf(life * 1.6, 1.0) * fin
				draw_circle(pp, psz.x * 0.035 * p.s * (1.7 - life * 0.7), Color(1, 1, 1, sa))
				draw_circle(pp + Vector2(psz.x * 0.012, -psz.x * 0.01), psz.x * 0.022 * p.s * (1.7 - life * 0.7), Color(1, 1, 1, sa * 0.7))
			"smoke":
				var dk: float = p.get("dk", 0.5)
				var c := Color(0.78, 0.78, 0.78).lerp(Color(0.12, 0.11, 0.10), dk)
				pp.x += sin(age * 2.4 + p.s * 7.0) * psz.x * 0.025
				draw_circle(pp, psz.x * 0.05 * p.s * (1.9 - life * 0.9), Color(c.r, c.g, c.b, 0.40 * minf(life * 1.5, 1.0) * fin))
			"oil":
				draw_circle(pp, psz.x * 0.008 * p.s, Color(1.0, 0.85, 0.35, 0.9 * life))
			"bubble":
				var ba := 0.75 * minf(life * 2.0, 1.0) * fin
				draw_circle(pp, psz.x * 0.009 * p.s, Color(1.0, 0.95, 0.7, ba))
				draw_circle(pp + Vector2(-psz.x * 0.003, -psz.x * 0.003), psz.x * 0.003 * p.s, Color(1, 1, 1, ba))
			"butter":
				draw_circle(pp, psz.x * 0.010 * p.s, Color(1.0, 0.95, 0.65, 0.7 * life * fin))
	# 瓦斯旋鈕（隨火力滑順旋轉）
	var kr := clampf(minf(stage.size.x, stage.size.y) * 0.075, 22.0, 40.0)
	_draw_knob(Vector2(stage.end.x - kr - 6.0, stage.end.y - kr - 6.0), kr)
	ui["pan"] = pan_rect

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

func _draw_flame(base: Vector2, width: float) -> void:
	var fl: float = fx.flame
	if fl < 0.02:
		return
	var sizes := [0.0, 0.45, 0.65, 0.85, 1.15]
	var i0 := clampi(int(floor(fl)), 0, 4)
	var i1 := mini(i0 + 1, 4)
	var size: float = lerpf(sizes[i0], sizes[i1], fl - i0)
	if i0 == 0:
		size = lerpf(0.0, 0.45, fl) * 1.0
	var alpha := clampf(fl * 1.5, 0.0, 1.0)
	var n := 11
	for i in range(n):
		var fx_ := base.x + (i - (n - 1) * 0.5) * width / n * 1.6
		var flick := 0.86 + 0.10 * sin(t_anim * 11.0 + i * 1.7) + 0.05 * sin(t_anim * 23.0 + i * 2.9) + 0.03 * sin(t_anim * 37.0 + i * 0.7)
		var fh := width * 0.55 * size * flick
		var fw := width / n * 0.9
		var sway := sin(t_anim * 6.0 + i * 1.3) * fw * 0.25
		_flame_shape(Vector2(fx_, base.y), fw * 1.15, fh * 1.08, Color(0.15, 0.35, 1.0, 0.28 * alpha), sway)
		_flame_shape(Vector2(fx_, base.y), fw, fh, Color(0.25, 0.55, 1.0, 0.72 * alpha), sway * 0.8)
		_flame_shape(Vector2(fx_, base.y), fw * 0.5, fh * 0.55, Color(0.70, 0.88, 1.0, 0.9 * alpha), sway * 0.5)

func _flame_shape(b: Vector2, w: float, h: float, col: Color, sway := 0.0) -> void:
	var pts := PackedVector2Array()
	var tip := sin(t_anim * 9.0 + b.x * 0.05) * w * 0.3 + sway
	pts.append(b + Vector2(-w, 0))
	pts.append(b + Vector2(-w * 0.75 + sway * 0.3, -h * 0.45))
	pts.append(b + Vector2(-w * 0.25 + sway * 0.7, -h * 0.8))
	pts.append(b + Vector2(tip, -h))
	pts.append(b + Vector2(w * 0.25 + sway * 0.7, -h * 0.8))
	pts.append(b + Vector2(w * 0.75 + sway * 0.3, -h * 0.45))
	pts.append(b + Vector2(w, 0))
	draw_colored_polygon(pts, col)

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
	rr(r, Color(0.12, 0.12, 0.14, 0.88), 18, Color(1, 1, 1, 0.25), 3)
	var title := "油溫" if S.dish == "chicken" else "鍋溫"
	var tfs := int(clampf(r.size.x * (0.30 if not port else 0.34), 20, 34))
	txt_center(title, Rect2(r.position.x, r.position.y + 4, r.size.x, tfs * 1.3), tfs, Color.WHITE, 4)
	var vfs := int(clampf(r.size.x * 0.26, 20, 32))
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
	var sfs := int(clampf(r.size.x * 0.28, 20, 32))
	txt_center(status, Rect2(r.position.x, r.end.y - sfs * 2.3, r.size.x, sfs * 1.3), sfs, scol, 5)
	txt_center(HEAT_NAMES[S.heat] if mode == "tutorial" else "", Rect2(r.position.x, r.end.y - sfs * 1.15, r.size.x, sfs * 1.1), int(sfs * 0.8), Color("ffe9b0"), 4)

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
	var fs := int(clampf(minf(br.size.x, br.size.y) * 0.24, 22, 38))
	var lines := wrap_lines(bubble_text, fs, br.size.x - 28)
	while lines.size() * fs * 1.22 > br.size.y - 12 and fs > 18:
		fs -= 2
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
		return tex["steak_light"]
	if d == "chicken":
		if "外焦內生" in rs or v == "burnt":
			return tex["plated_chicken_burnt"]
		if "吸油" in rs:
			return tex["plated_chicken_soggy"]
		if v == "raw":
			return tex["plated_chicken_raw"]
		return tex["chicken_light"]
	if v == "raw":
		return tex["plated_" + d + "_raw"]
	if v == "burnt":
		return tex["plated_" + d + "_burnt"]
	# over
	if d == "greens" and "出水" in rs:
		return tex["greens_2"]
	return tex[d + "_light"]

func _score_row(label: String, stars: int, lx: float, y: float, lw: float, cfs: int, row_h: float) -> float:
	var star_w := cfs * 5.2
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	if tw + star_w + 12 <= lw:
		txt(label, Vector2(lx, y + cfs), cfs, Color("1a1a1a"))
		_draw_stars(Vector2(lx + lw - star_w, y + cfs * 0.55), cfs * 0.5, stars)
		return y + row_h
	# 放不下：文字自動縮小或換行，星星獨立放在下一行靠右
	var fs := cfs
	while fs > 18 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > lw:
		fs -= 1
	var lines := wrap_lines(label, fs, lw)
	for ln in lines:
		txt(ln, Vector2(lx, y + fs), fs, Color("1a1a1a"))
		y += fs * 1.25
	_draw_stars(Vector2(lx + lw - star_w, y + cfs * 0.45), cfs * 0.5, stars)
	return y + cfs * 1.05

func _draw_result() -> void:
	draw_bg("bg_serving_table")
	draw_rect(Rect2(Vector2.ZERO, VS), Color(0.05, 0.02, 0.0, 0.25))
	var W := VS.x
	var H := VS.y
	var base: float = minf(W, H)
	var top_h := clampf(base * 0.075, 46, 68)
	var top_fs := int(clampf(top_h * 0.42, 22, 30))
	_btn("back", Rect2(8, 8, top_h * 1.5, top_h), "返回", Color("4a3a30"), top_fs)
	_top_controls(W - 8, 8, top_h, top_fs)
	var grade: String = result.grade
	var port := layout_kind == "port"
	var bh := clampf(base * 0.11, 66, 100)
	var btn_y := H - bh - 12
	# 版面
	var img_r := Rect2()
	var card := Rect2()
	var chef_r := Rect2()
	var bub_r := Rect2()
	var top := top_h + 16
	if layout_kind == "land":
		img_r = Rect2(W * 0.02, top + (btn_y - top) * 0.10, W * 0.46, (btn_y - top) * 0.86)
		card = Rect2(W * 0.50, top, W * 0.48, (btn_y - top) * 0.60)
		chef_r = Rect2(W * 0.76, card.end.y + 4, W * 0.22, btn_y - card.end.y - 6)
		bub_r = Rect2(W * 0.50, card.end.y + 8, W * 0.26, (btn_y - card.end.y) * 0.7)
	elif layout_kind == "square":
		img_r = Rect2(W * 0.02, top + (btn_y - top) * 0.05, W * 0.42, (btn_y - top) * 0.55)
		card = Rect2(W * 0.46, top, W * 0.52, (btn_y - top) * 0.62)
		chef_r = Rect2(W * 0.72, card.end.y, W * 0.26, btn_y - card.end.y)
		bub_r = Rect2(W * 0.03, img_r.end.y + 4, W * 0.66, btn_y - img_r.end.y - 8)
	else:
		card = Rect2(8, top, W - 16, (btn_y - top) * 0.50)
		img_r = Rect2(4, card.end.y + 4, W * 0.60, (btn_y - card.end.y) * 0.62)
		chef_r = Rect2(W * 0.62, card.end.y + (btn_y - card.end.y) * 0.36, W * 0.38, (btn_y - card.end.y) * 0.64)
		bub_r = Rect2(W * 0.60, card.end.y + 2, W * 0.40 - 4, (btn_y - card.end.y) * 0.36)
	ui["result_img"] = img_r
	ui["result_card"] = card
	# 成品圖
	var it := _result_image()
	var rt: float = clampf(float(fx.result_t) / 0.55, 0.0, 1.0)
	var rsc := 0.7 + 0.3 * _ease_out_back(rt)
	draw_set_transform(img_r.get_center(), 0.0, Vector2(rsc, rsc))
	var shown := draw_tex_fit(it, Rect2(-img_r.size * 0.5, img_r.size))
	shown = Rect2(img_r.get_center() + shown.position * rsc, shown.size * rsc)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if result.visual == "perfect":
		for i in range(3):
			var sx := shown.position.x + shown.size.x * (0.35 + 0.15 * i)
			var sy := shown.position.y + shown.size.y * 0.08 - fmod(t_anim * 20.0 + i * 17.0, 40.0)
			draw_circle(Vector2(sx, sy), 14 + 4 * sin(t_anim * 3 + i), Color(1, 1, 1, 0.22))
	# 評分卡
	rr(Rect2(card.position + Vector2(0, 6), card.size), Color(0, 0, 0, 0.35), 28)
	rr(card, Color(0.98, 0.95, 0.88, 0.97), 28, Color("c9a25a"), 5)
	var cfs := int(clampf(card.size.y * 0.075, 22, 36))
	var badge_r := card.size.y * 0.13
	var bc := Vector2(card.position.x + badge_r + 18, card.position.y + badge_r + 12)
	var gcol: Color = {"S": Color("f2b81a"), "A": Color("d8d8e0"), "B": Color("c98a4b"), "失敗": Color("8a8a8a")}[grade]
	draw_circle(bc, badge_r, Color("6b4a12"))
	draw_circle(bc, badge_r * 0.86, gcol)
	txt_center(grade, Rect2(bc.x - badge_r, bc.y - badge_r, badge_r * 2, badge_r * 2), int(badge_r * (1.2 if grade != "失敗" else 0.62)), Color("4a2c00") if grade != "失敗" else Color.WHITE, 0)
	txt("◆ 料理評價 ◆", Vector2(bc.x + badge_r + 10, bc.y + cfs * 0.4), int(cfs * 1.25), Color("5a3a10"), card.end.x - bc.x - badge_r - 20, HORIZONTAL_ALIGNMENT_CENTER)
	var y := card.position.y + badge_r * 2 + 22
	var lx := card.position.x + 18
	var lw := card.size.x - 36
	var row_h := cfs * 1.45
	# 熟度
	var dtxt: String = result.done_text
	txt("熟度：%s / %d%%" % [dtxt, int(round(result.doneness))], Vector2(lx, y + cfs), cfs, Color("1a1a1a"))
	y += row_h
	var bar := Rect2(lx, y, lw, cfs * 0.55)
	rr(bar, Color(0, 0, 0, 0.18), bar.size.y * 0.5)
	rr(Rect2(bar.position, Vector2(bar.size.x * result.doneness / 100.0, bar.size.y)), Color("3fbf4a"), bar.size.y * 0.5)
	y += bar.size.y + cfs * 0.5
	y = _score_row("火候控制：%s" % _score_word(result.heat), int(result.stars_heat), lx, y, lw, cfs, row_h)
	y = _score_row("外觀色澤：%s" % result.look_text, int(result.stars_look), lx, y, lw, cfs, row_h)
	# 診斷
	var dfs := int(cfs * 0.86)
	var reasons: Array = result.reasons
	var avail := card.end.y - y - 8
	var all_lines := []
	for rs in reasons:
		for ln in wrap_lines("・" + str(rs), dfs, lw):
			all_lines.append(ln)
	while all_lines.size() * dfs * 1.2 > avail and dfs > 16:
		dfs -= 1
		all_lines.clear()
		for rs in reasons:
			for ln in wrap_lines("・" + str(rs), dfs, lw):
				all_lines.append(ln)
	var col := Color("1f6b2a") if grade in ["S", "A"] else Color("a3201a")
	for ln in all_lines:
		if y + dfs * 1.2 > card.end.y - 4:
			break
		txt(ln, Vector2(lx, y + dfs), dfs, col)
		y += dfs * 1.2
	# 大廚
	_draw_chef(chef_r, bub_r)
	# 按鈕
	var bw := clampf(W * 0.30, 150, 360)
	var bfs := int(clampf(bh * 0.40, 26, 40))
	_btn("retry", Rect2(W * 0.5 - bw - 10, btn_y, bw, bh), "再煎一次", Color("e08a1e"), bfs)
	_btn("next", Rect2(W * 0.5 + 10, btn_y, bw, bh), "下一道料理", Color("2e8b3a"), bfs)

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
	var out := {"screen": screen, "mode": mode, "layout": layout_kind, "vw": VS.x, "vh": VS.y,
		"persona": save.get("persona", "toxic"), "muted": save.get("muted", false), "volume": save.get("volume", 0.8),
		"audio_unlocked": audio_unlocked, "ambient_playing": ambient.playing, "voice_playing": voice.playing,
		"sizzle_db": sizzle.volume_db, "sizzle_pitch": sizzle.pitch_scale, "fry_db": fryp.volume_db,
		"bubble": bubble_text, "chef": chef_mood, "dish": dish_idx,
		"music_off": bool(save.get("music_off", false)), "bgm_track": bgm_track,
		"bgm_db": (bgm[bgm_active].volume_db if not bgm.is_empty() else -99.0),
		"bgm_playing": (bgm[bgm_active].playing if not bgm.is_empty() else false),
		"bgm_duck_db": bgm_duck_db, "danger_gain": danger_gain,
		"danger_db": (bgm_danger.volume_db if bgm_danger else -99.0),
		"jingle_playing": (jingle.playing if jingle else false),
		"music_bus_mute": AudioServer.is_bus_mute(maxi(AudioServer.get_bus_index("Music"), 0)),
		"sfx_bus_mute": AudioServer.is_bus_mute(maxi(AudioServer.get_bus_index("SFX"), 0))}
	if not S.is_empty():
		for k in S.keys():
			if k != "flags" and k != "said":
				out["s_" + k] = S[k]
	if not result.is_empty():
		out["result"] = result
	var rects := {}
	for k in ui.keys():
		var r: Rect2 = ui[k]
		rects[k] = [r.position.x, r.position.y, r.size.x, r.size.y]
	out["ui"] = rects
	return out
