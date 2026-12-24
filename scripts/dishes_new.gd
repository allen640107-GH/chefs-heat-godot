extends RefCounted
## 第 8～11 道（蒜蓉奶油大蝦、照燒雞腿排、台式三杯雞、脆皮豬五花）：資料驅動的「步驟＋火候窗」引擎。
## 每個步驟由一個操作鍵進入，進入後依鍋溫累積熟度 prog；在黃金窗口按下一步＝完美。

const DEF := {
	"shrimp": {"oil_first": true, "phases": [
		{"act": "garlic", "label": "爆香蒜末", "color": "e8382c", "dur": 8.0, "tmin": 95.0, "ideal": 150.0, "burn": 190.0, "brate": 1.2, "zone": [135.0, 172.0], "heat": "中小火", "img": ["sh_0", "sh_0"],
			"ok": "garlic_ok", "early": "蒜末還沒爆香就下蝦，香氣不足。", "late": "蒜末炒太久，開始發苦了。", "what": "蒜香"},
		{"act": "shrimp_in", "label": "下大蝦", "color": "ffb411", "dur": 13.0, "tmin": 115.0, "ideal": 186.0, "burn": 214.0, "brate": 1.1, "zone": [170.0, 205.0], "heat": "中火", "img": ["sh_0", "sh_1"],
			"ok": "shrimp_flip_ok", "early": "蝦子還沒變色就下奶油，中心會半透明。", "late": "蝦子煎太久，已經縮小變硬了。", "what": "蝦肉"},
		{"act": "butter_toss", "label": "奶油翻炒", "color": "2a7fe0", "dur": 9.0, "tmin": 110.0, "ideal": 186.0, "burn": 208.0, "brate": 1.2, "zone": [160.0, 195.0], "heat": "中火", "img": ["sh_1", "sh_2"],
			"ok": "butter_toss_ok", "early": "奶油還沒裹上蝦子就起鍋，味道太淡。", "late": "起鍋太晚，蝦肉過熟縮水、口感乾柴。", "what": "奶油上色"},
	]},
	"teriyaki": {"oil_first": false, "phases": [
		{"act": "thigh_in", "label": "下雞腿排", "color": "ffb411", "dur": 20.0, "tmin": 120.0, "ideal": 186.0, "burn": 214.0, "brate": 0.9, "zone": [165.0, 200.0], "heat": "中火", "img": ["tk_0", "tk_0"],
			"ok": "thigh_ok", "early": "雞皮還沒逼出油、沒煎脆就翻面，皮軟趴趴。", "late": "雞皮煎太久，顏色焦黑了。", "what": "雞皮金黃"},
		{"act": "flip", "label": "翻面", "color": "22b04a", "dur": 15.0, "tmin": 115.0, "ideal": 186.0, "burn": 214.0, "brate": 0.9, "zone": [165.0, 200.0], "heat": "中火", "img": ["tk_2", "tk_2"],
			"ok": "meat_ok", "early": "雞肉還沒熟就淋醬，中心是生的。", "late": "肉面煎太久，雞腿變乾了。", "what": "雞肉熟度"},
		{"act": "teriyaki", "label": "倒照燒醬", "color": "8a4b1a", "dur": 10.0, "tmin": 95.0, "ideal": 152.0, "burn": 178.0, "brate": 2.6, "zone": [135.0, 172.0], "heat": "中小火", "img": ["tk_2", "tk_sauce"],
			"ok": "sauce_ok", "early": "醬汁還沒收濃就起鍋，稀稀的掛不住肉。", "late": "醬汁收過頭，糖分快要焦掉了。", "what": "醬汁濃稠"},
	]},
	"sanbei": {"oil_first": false, "phases": [
		{"act": "ginger", "label": "麻油爆薑", "color": "8a6d1a", "dur": 13.0, "tmin": 72.0, "ideal": 118.0, "burn": 152.0, "brate": 1.8, "zone": [100.0, 140.0], "heat": "小火", "img": ["sb_ginger", "sb_ginger"],
			"ok": "ginger_ok", "early": "薑片還沒煸到捲邊就下雞肉，香氣出不來。", "late": "薑片煸太久，麻油開始發苦。", "what": "薑片捲邊"},
		{"act": "chicken_pieces", "label": "下雞塊", "color": "ffb411", "dur": 15.0, "tmin": 115.0, "ideal": 200.0, "burn": 240.0, "brate": 0.8, "zone": [170.0, 232.0], "heat": "中火", "img": ["sb_0", "sb_1"],
			"ok": "pieces_ok", "early": "雞塊還沒炒上色就下醬，腥味還在。", "late": "雞塊炒太久，肉開始乾硬。", "what": "雞塊上色"},
		{"act": "three_cup", "label": "下三杯醬", "color": "a0461a", "dur": 12.0, "tmin": 100.0, "ideal": 165.0, "burn": 196.0, "brate": 1.8, "zone": [140.0, 190.0], "heat": "中小火", "img": ["sb_sauce", "sb_2"],
			"ok": "reduce3_ok", "early": "醬汁還沒收乾就下九層塔，雞肉不入味。", "late": "醬汁收到乾底，快要燒焦了。", "what": "收汁"},
		{"act": "basil", "label": "九層塔嗆香", "color": "22b04a", "dur": 4.0, "tmin": 100.0, "ideal": 180.0, "burn": 222.0, "brate": 1.2, "zone": [150.0, 205.0], "heat": "中火", "img": ["sb_2", "sb_basil"],
			"ok": "basil_ok", "early": "九層塔才剛下就起鍋，香氣還沒嗆出來。", "late": "九層塔炒到黑掉，香氣全沒了。", "what": "塔香"},
	]},
	"pork_belly": {"oil_first": false, "phases": [
		{"act": "pork_in", "label": "皮朝下入鍋", "color": "ffb411", "dur": 26.0, "tmin": 80.0, "ideal": 125.0, "burn": 172.0, "brate": 1.0, "zone": [105.0, 160.0], "heat": "小火", "img": ["pb_0", "pb_1"],
			"ok": "pork_in_ok", "early": "豬皮還沒逼出油、沒煎脆就翻面，咬起來像橡皮。", "late": "豬皮煎過頭，開始發黑了。", "what": "豬皮逼油"},
		{"act": "flip", "label": "翻煎四面", "color": "22b04a", "dur": 15.0, "tmin": 115.0, "ideal": 186.0, "burn": 214.0, "brate": 0.9, "zone": [165.0, 200.0], "heat": "中火", "img": ["pb_2", "pb_2"],
			"ok": "pork_flip_ok", "early": "四面還沒鎖住肉汁就下香料，肉會流失水分。", "late": "煎太久，肉質偏柴。", "what": "鎖住肉汁"},
		{"act": "herbs", "label": "蒜香大火爆脆", "color": "e8382c", "dur": 7.0, "tmin": 140.0, "ideal": 222.0, "burn": 246.0, "brate": 1.0, "zone": [200.0, 245.0], "heat": "大火", "img": ["pb_herb", "pb_herb"],
			"ok": "herbs_ok", "early": "表皮還沒爆脆就起鍋，差一點點酥脆。", "late": "大火爆太久，表皮苦掉了。", "what": "表皮爆脆"},
	]},
}

static func has(id: String) -> bool:
	return DEF.has(id)

static func start(S: Dictionary) -> void:
	S.step = 0; S.prog = 0.0; S.burn = 0.0; S.marks = []; S.hot_time = 0.0

static func phases(S: Dictionary) -> Array:
	return DEF[S.dish].phases

static func cur(S: Dictionary) -> Dictionary:
	return phases(S)[int(S.step) - 1] if int(S.step) > 0 else {}

static func nxt(S: Dictionary) -> Dictionary:
	var p := phases(S)
	return p[int(S.step)] if int(S.step) < p.size() else {}

static func actions(S: Dictionary) -> Array:
	var list := []
	if DEF[S.dish].oil_first:
		list.append(["oil", "倒油", Color("c0392b"), not S.oil])
	var i := 0
	for ph in phases(S):
		list.append([ph.act, ph.label, Color(str(ph.color)), int(S.step) == i])
		i += 1
	list.append(["serve", "起鍋", Color("b5651d"), true])
	return list

static func window(S: Dictionary) -> Array:
	var tight: bool = S.dish == "teriyaki" or S.dish == "sanbei"
	return [0.88, 1.22] if tight else [0.84, 1.3]

static func act(m, S: Dictionary, id: String) -> bool:
	var ph := nxt(S)
	if ph.is_empty() or ph.act != id:
		return false
	var c := cur(S)
	var good := false
	if not c.is_empty():
		var w := window(S)
		var p: float = S.prog
		S.marks.append(p)
		good = p >= w[0] and p <= w[1]
		if good:
			m.say(c.ok, "thumbsup", 0.0, true)
		elif p < w[0] * 0.75:
			m.say("step_early", "disgust", 0.0, true)
		elif p > 1.6:
			m.say("step_late", "shocked", 0.0, true)
	else:
		if DEF[S.dish].oil_first and not S.oil:
			S.stuck = true
			m.say("no_oil_new", "worried", 0.0, true)
		elif S.pan < ph.tmin + 12.0:
			S.cold_drop = true
			m.say("cold_pan", "worried", 0.0, true)
		else:
			m.say(id + "_go", "normal", 0.0, true)
	S.step += 1
	S.prog = 0.0
	S.food = true
	m.anim.drop = 1.0
	m.anim.shake = 0.6
	match id:
		"garlic": m.play_sfx("garlic_sizzle" if m.sfx.has("garlic_sizzle") else "drop")
		"shrimp_in", "chicken_pieces": m.play_sfx("drop"); m.play_sfx("salmon_sear", 1.15, -6.0)
		"butter_toss": m.play_sfx("butter"); m.play_sfx("stir", 1.0, -4.0); m.anim.stir = 1.0
		"thigh_in", "pork_in": m.play_sfx("drop"); m.play_sfx("salmon_sear", 0.85, -4.0)
		"flip":
			m.anim.flip = 1.0; m.fx.land = 1.0; m.anim.drop = 0.0
			m.play_sfx("flip"); m.play_sfx("salmon_sear", 1.05, -7.0)
		"teriyaki", "three_cup":
			m.anim.pour = 1.0; m.play_sfx("sauce_boil")
		"ginger": m.play_sfx("oil"); m.play_sfx("salmon_sear", 0.7, -12.0)
		"basil": m.play_sfx("basil_sizzle"); m.anim.stir = 1.0
		"herbs": m.play_sfx("basil_sizzle", 0.85); m.anim.stir = 1.0
	return true

static func sim(m, S: Dictionary, dt: float, pan: float) -> void:
	var c := cur(S)
	if c.is_empty():
		return
	var f: float = clampf((pan - c.tmin) / (c.ideal - c.tmin), 0.0, 1.45)
	S.prog += f / c.dur * dt
	var was: float = S.burn
	if pan > c.burn:
		S.burn += (pan - c.burn) / 40.0 * c.brate * 0.16 * dt
	if S.prog > 1.9 and pan > c.tmin:
		S.burn += 0.05 * dt
	if S.stuck and pan > 110.0:
		S.burn += 0.012 * dt
	if was < 0.3 and S.burn >= 0.3:
		m.say("sauce_burn" if c.act == "teriyaki" else "step_burn", "shocked", 0.0, true)
	var w := window(S)
	if not S.said.has("w%d" % S.step) and S.prog >= w[0]:
		S.said["w%d" % S.step] = true
		if m.mode == "tutorial":
			m.say("golden_now", "impatient", 3.0)
	if S.heat == 0 and S.prog < w[0]:
		S.hot_time += dt
		if S.hot_time > 6.0:
			S.hot_time = 0.0
			m.say("waiting", "impatient", 8.0)

static func golden(S: Dictionary) -> String:
	var c := cur(S)
	if c.is_empty():
		return ""
	var w := window(S)
	if S.prog < w[0] or S.prog > w[1] + 0.2 or S.burn > 0.6:
		return ""
	var n := nxt(S)
	return "serve" if n.is_empty() else str(n.act)

static func zone(S: Dictionary) -> Array:
	var c := cur(S)
	if c.is_empty():
		var n := nxt(S)
		return n.zone
	return c.zone

static func hint(S: Dictionary) -> String:
	var c := cur(S)
	var n := nxt(S)
	var pan: float = S.pan
	if S.burn > 0.3:
		return "快燒焦了，立刻按「起鍋」！"
	if c.is_empty():
		if DEF[S.dish].oil_first and not S.oil:
			return "步驟 1：按「倒油」下油，再開「%s」預熱" % n.heat
		if S.heat == 0:
			return "步驟 1：開「%s」預熱鍋子" % n.heat
		if pan < n.tmin + 12.0:
			return "鍋子還不夠熱，等指針進入黃金區"
		return "鍋溫到了！按「%s」" % n.label
	var w := window(S)
	if S.prog < w[0]:
		if pan > c.burn - 6.0:
			return "火太大了！轉「%s」以免燒焦" % c.heat
		if pan < c.zone[0] - 8.0:
			return "火力不足，轉「%s」加熱" % c.heat
		return "火候剛好，等「%s」到位" % c.what
	if n.is_empty():
		return "完美時機！按「起鍋」"
	if str(n.heat) != str(c.heat):
		return "黃金時機！按「%s」，再轉「%s」" % [n.label, n.heat]
	return "黃金時機！按「%s」" % n.label

static func images(S: Dictionary) -> Array:
	var c := cur(S)
	if c.is_empty():
		return []
	var w := window(S)
	var p: float = S.prog
	var out: Array = [c.img[0], c.img[1], clampf(p / w[0], 0.0, 1.0)]
	if S.dish == "shrimp" and p > 1.45 and int(S.step) >= 3:
		out = [out, ["sh_over", "sh_over", 0.0], clampf((p - 1.45) / 0.4, 0.0, 1.0)]
	if S.burn > 0.2:
		var burnt: String = {"shrimp": "sh_3", "teriyaki": "tk_3", "sanbei": "sb_3", "pork_belly": "pb_3"}[S.dish]
		out = [out, [burnt, burnt, 0.0], clampf((S.burn - 0.2) / 0.7, 0.0, 1.0)]
	return out

static func danger(S: Dictionary) -> bool:
	var c := cur(S)
	return not c.is_empty() and (S.burn > 0.2 or S.pan > c.burn or S.prog > 1.7)

static func score(S: Dictionary) -> Dictionary:
	var reasons := []
	var fatal := false
	var visual := "perfect"
	var look := 100.0
	var heat := 100.0
	var cap := 3
	var ps := phases(S)
	var marks: Array = S.marks.duplicate()
	if int(S.step) > 0:
		marks.append(S.prog)
	var w := window(S)
	var did: int = int(S.step)
	var raw := false
	var over := false
	if did == 0:
		fatal = true; visual = "raw"; reasons.append("鍋子裡空空的，什麼都還沒下鍋！")
	elif did < ps.size():
		fatal = true; visual = "raw"; reasons.append("步驟還沒做完就起鍋，料理根本沒完成！")
	if S.stuck:
		fatal = true; reasons.append("沒倒油就下鍋，食材整個黏在鍋底！"); look -= 40
	elif S.cold_drop:
		reasons.append("鍋子還沒熱就下料，口感差了一截。"); look -= 12; cap = mini(cap, 2)
	for i in range(mini(marks.size(), ps.size())):
		var p: float = marks[i]
		var ph: Dictionary = ps[i]
		var main_step: bool = i > 0 or S.dish != "shrimp"
		if p < w[0] * 0.55 and main_step:
			fatal = true; raw = true; reasons.append(ph.early); heat -= 40
		elif p < w[0]:
			reasons.append(ph.early); heat -= 18; cap = mini(cap, 1 if p < w[0] * 0.8 else 2)
			if i == ps.size() - 1: raw = true
		elif p > 1.85:
			reasons.append(ph.late); heat -= 30; over = true; cap = mini(cap, 1)
		elif p > w[1]:
			reasons.append(ph.late); heat -= 12; cap = mini(cap, 2)
			if i == ps.size() - 1 and p > 1.5: over = true
	if S.burn >= 0.75:
		fatal = true; visual = "burnt"; reasons.append("火太大，整鍋燒焦發苦了！"); look -= 60; heat -= 40
	elif S.burn >= 0.25:
		reasons.append("有地方煎焦了，下次注意火力。"); look -= 24; heat -= 15; cap = mini(cap, 1); over = true
	if visual == "perfect":
		if raw: visual = "raw"
		elif over: visual = "over"
	if visual != "perfect":
		look -= 15
	var avg := 0.0
	for p in marks:
		avg += clampf(p / w[0], 0.0, 1.0)
	var doneness := 100.0 * avg / float(ps.size())
	var names := {"shrimp": ["彈牙多汁剛剛好", "蝦肉半生", "過熟縮水", "蒜香奶油・金黃彈牙"],
		"teriyaki": ["外脆內嫩剛好熟", "中心未熟", "肉質偏乾", "照燒油亮・皮脆肉嫩"],
		"sanbei": ["入味軟嫩剛好", "還不夠熟", "收得太乾", "醬色油亮・塔香四溢"],
		"pork_belly": ["皮脆肉嫩多汁", "中心未熟", "過熟偏柴", "咔滋脆皮・肉汁滿滿"]}
	var nm: Array = names[S.dish]
	var done_text: String = nm[1] if raw or did < ps.size() else (nm[2] if over else nm[0])
	var look_text: String = nm[3]
	if visual == "burnt": look_text = "焦黑苦味"
	elif visual == "raw": look_text = "半生不熟"
	elif visual == "over": look_text = "顏色偏深"
	return {"reasons": reasons, "fatal": fatal, "visual": visual, "look": look, "heat_score": heat, "cap": cap,
		"doneness": clampf(doneness, 0, 100), "done_text": done_text, "look_text": look_text}

static func result_tex(d: String, v: String) -> String:
	var base: String = "pork" if d == "pork_belly" else d
	if v == "perfect":
		return "plated_" + base
	if v == "burnt":
		return "plated_" + base + "_burnt"
	if d == "shrimp":
		return "plated_shrimp_raw" if v == "raw" else "plated_shrimp_over"
	if d == "teriyaki":
		return "plated_teriyaki_raw" if v == "raw" else "plated_teriyaki"
	if d == "sanbei":
		return "plated_sanbei"
	return "plated_pork_soft"
