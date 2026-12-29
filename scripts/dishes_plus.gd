extends RefCounted
## v2.2 新 4 道菜，每道操作方式都不同：
## 金黃香煎豆腐：先擦乾、結皮前不可翻、只能翻一次（豆腐易碎）
## 台式酥脆蔥油餅：兩面反覆「壓平」逼出層次，壓太多次會破
## 台式糖醋排骨：翻動油煎 → 倒糖醋醬 → 反覆「翻炒裹醬」收汁，糖醬易焦
## 法式焦糖烤布蕾：香草蛋奶液 → 隔水烘烤（低溫）→ 關火冷藏定型 → 撒糖 → 分次炙燒

const IDS := ["tofu", "scallion", "ribs", "brulee"]

static func has(id: String) -> bool:
	return id in IDS

static func start(S: Dictionary) -> void:
	S.burn = 0.0
	match S.dish:
		"tofu":
			S.dried = false; S.side_a = 0.0; S.side_b = 0.0; S.face = 0; S.flips = 0; S.broken = false; S.wet = false
		"scallion":
			S.side_a = 0.0; S.side_b = 0.0; S.face = 0; S.flips = 0; S.press_a = 0; S.press_b = 0
			S.torn = false; S.early_press = false; S.last_press = -10.0; S.press_anim = 0.0
		"ribs":
			S.fried = 0.0; S.turns = 0; S.since_turn = 0.0; S.sauced = false; S.sauce = 0.0; S.coats = 0
			S.since_coat = 0.0; S.sauce_early = false; S.fry_at_sauce = 0.0
		"brulee":
			S.stage = 0   # 0 空 1 已倒蛋奶液 2 烘烤中 3 已烘烤 4 冷藏中 5 已定型 6 已撒糖 7 炙燒中
			S.set = 0.0; S.curdle = 0.0; S.chill = 0.0; S.caramel = 0.0; S.torches = 0; S.last_torch = -10.0
			S.bake_started = false; S.chill_hot = false; S.torch_anim = 0.0

static func _side(S: Dictionary) -> float:
	return float(S.side_a) if int(S.face) == 0 else float(S.side_b)

static func actions(S: Dictionary) -> Array:
	match S.dish:
		"tofu":
			return [["pat", "擦乾豆腐", Color("2a7fe0"), not S.dried and not S.food], ["oil", "倒油", Color("c0392b"), not S.oil],
				["tofu_in", "下豆腐", Color("ffb411"), not S.food], ["flip", "翻面", Color("22b04a"), S.food and int(S.flips) == 0],
				["serve", "起鍋", Color("b5651d"), true]]
		"scallion":
			return [["oil", "倒油", Color("c0392b"), not S.oil], ["dough_in", "下麵餅", Color("ffb411"), not S.food],
				["press", "壓平", Color("8a4bd6"), S.food], ["flip", "翻面", Color("22b04a"), S.food],
				["serve", "起鍋", Color("b5651d"), true]]
		"ribs":
			return [["ribs_in", "下排骨", Color("ffb411"), not S.food], ["turn", "翻動排骨", Color("22b04a"), S.food and not S.sauced],
				["sauce", "倒糖醋醬", Color("c0392b"), S.food and not S.sauced], ["coat", "翻炒裹醬", Color("8a4bd6"), S.sauced],
				["serve", "起鍋", Color("b5651d"), true]]
		"brulee":
			var st := int(S.stage)
			return [["custard", "倒蛋奶液", Color("ffb411"), st == 0], ["bake", "隔水烘烤", Color("e8742c"), st == 1],
				["chill", "冷藏定型", Color("2a7fe0"), st == 2 or st == 3], ["sugar", "撒糖", Color("d8c27a"), st == 5],
				["torch", "炙燒", Color("e8382c"), st == 6 or st == 7], ["serve", "上桌", Color("b5651d"), true]]
	return []

static func act(m, S: Dictionary, id: String) -> void:
	var d: String = S.dish
	if d == "tofu":
		match id:
			"pat":
				if S.dried or S.food:
					return
				S.dried = true
				m.play_sfx("pat_dry")
				m.say("tofu_pat", "thumbsup", 0.0, true)
			"tofu_in":
				if S.food:
					return
				S.food = true
				m.anim.drop = 1.0
				m.play_sfx("drop", 0.9, -2.0)
				if not S.oil:
					S.stuck = true
					m.say("no_oil_tofu", "worried", 0.0, true)
				elif not S.dried:
					S.wet = true
					m.say("tofu_wet", "worried", 0.0, true)
				elif S.pan < 120.0:
					S.cold_drop = true
					m.say("oil_cold", "worried", 0.0, true)
				else:
					m.play_sfx("salmon_sear", 0.9, -6.0)
					m.say("tofu_in", "normal", 0.0, true)
			"flip":
				if not S.food or int(S.flips) > 0:
					return
				S.flips = 1
				S.face = 1
				m.anim.flip = 1.0; m.fx.land = 1.0; m.anim.drop = 0.0
				m.play_sfx("flip")
				if float(S.side_a) < 0.72:
					S.broken = true
					m.play_sfx("crack", 0.8, -4.0)
					m.say("tofu_break", "shocked", 0.0, true)
				elif float(S.side_a) <= 1.2:
					m.play_sfx("salmon_sear", 1.0, -7.0)
					m.say("tofu_flip_ok", "thumbsup", 0.0, true)
				else:
					m.say("flipped", "normal", 0.0, true)
	elif d == "scallion":
		match id:
			"dough_in":
				if S.food:
					return
				S.food = true
				m.anim.drop = 1.0
				m.play_sfx("drop", 0.95, -2.0)
				if not S.oil:
					S.stuck = true
					m.say("no_oil_scallion", "worried", 0.0, true)
				elif S.pan < 110.0:
					S.cold_drop = true
					m.say("oil_cold", "worried", 0.0, true)
				else:
					m.play_sfx("salmon_sear", 0.8, -8.0)
					m.say("scallion_in", "normal", 0.0, true)
			"press":
				if not S.food:
					return
				var k := "press_a" if int(S.face) == 0 else "press_b"
				S[k] = int(S[k]) + 1
				S.last_press = S.t
				S.press_anim = 1.0
				m.anim.shake = 0.5
				m.play_sfx("press_dough")
				if _side(S) < 0.25:
					S.early_press = true
					m.say("press_early", "worried", 0.0, true)
				elif int(S[k]) > 3:
					S.torn = true
					m.say("press_torn", "disgust", 0.0, true)
				elif int(S[k]) >= 2:
					m.say("press_ok", "thumbsup", 6.0)
			"flip":
				if not S.food:
					return
				if int(S.flips) >= 1:
					m.say("scallion_reflipped", "worried", 4.0)
				S.flips = int(S.flips) + 1
				S.face = 1 - int(S.face)
				m.anim.flip = 1.0; m.fx.land = 1.0; m.anim.drop = 0.0
				m.play_sfx("flip")
				if int(S.flips) == 1 and float(S.side_a) >= 0.8 and float(S.side_a) <= 1.25:
					m.say("scallion_flip_ok", "thumbsup", 0.0, true)
	elif d == "ribs":
		match id:
			"ribs_in":
				if S.food:
					return
				S.food = true
				m.anim.drop = 1.0
				m.play_sfx("drop", 0.85)
				if S.pan < 140.0:
					S.cold_drop = true
					m.say("oil_cold", "worried", 0.0, true)
				else:
					m.play_sfx("fry", 1.0, -4.0)
					m.say("ribs_in", "normal", 0.0, true)
			"turn":
				if not S.food or S.sauced:
					return
				S.turns = int(S.turns) + 1
				S.since_turn = 0.0
				m.anim.flip = 1.0; m.anim.stir = 1.0
				m.play_sfx("stir", 0.9)
			"sauce":
				if not S.food or S.sauced:
					return
				S.sauced = true
				S.fry_at_sauce = S.fried
				m.anim.pour = 1.0
				m.play_sfx("sauce_boil")
				if float(S.fried) < 0.8:
					S.sauce_early = true
					m.say("ribs_sauce_early", "worried", 0.0, true)
				else:
					m.say("ribs_sauce_ok", "thumbsup", 0.0, true)
			"coat":
				if not S.sauced:
					return
				S.coats = int(S.coats) + 1
				S.since_coat = 0.0
				m.anim.stir = 1.0; m.anim.shake = 0.6
				m.play_sfx("stir", 1.05, -2.0)
				if float(S.sauce) >= 0.8:
					m.say("coat_ok", "thumbsup", 6.0)
	elif d == "brulee":
		var st := int(S.stage)
		match id:
			"custard":
				if st != 0:
					return
				S.stage = 1; S.food = true
				m.anim.pour = 1.0
				m.play_sfx("custard_pour")
				m.say("custard_in", "normal", 0.0, true)
			"bake":
				if st != 1:
					return
				S.stage = 2
				S.bake_started = true
				m.play_sfx("water_hiss", 0.8, -8.0)
				if S.pan > 150.0:
					m.say("bake_hot", "worried", 0.0, true)
				else:
					m.say("bake_start", "normal", 0.0, true)
			"chill":
				if st != 2 and st != 3:
					return
				S.stage = 4
				if float(S.set) < 0.85:
					S.flags["chill_early"] = true
					m.say("chill_early", "worried", 0.0, true)
				elif S.heat != 0:
					S.chill_hot = true
					m.say("chill_hot", "worried", 0.0, true)
				else:
					m.say("chill_start", "normal", 0.0, true)
			"sugar":
				if st != 5:
					return
				S.stage = 6
				m.play_sfx("sugar_sprinkle")
				m.say("sugar_on", "normal", 0.0, true)
			"torch":
				if st != 6 and st != 7:
					return
				S.stage = 7
				S.torches = int(S.torches) + 1
				S.last_torch = S.t
				S.torch_anim = 1.0
				S.caramel = float(S.caramel) + 0.24
				m.play_sfx("torch", randf_range(0.95, 1.08), -2.0)
				if float(S.caramel) > 1.3:
					m.say("torch_burn", "shocked", 3.0, true)
				elif float(S.caramel) >= 0.85:
					m.say("torch_ok", "thumbsup", 4.0)

static func sim(m, S: Dictionary, dt: float, pan: float) -> void:
	var d: String = S.dish
	if d == "tofu":
		if not S.food:
			return
		var f: float = clampf((pan - 105.0) / 75.0, 0.0, 1.5)
		if S.wet or S.stuck:
			f *= 0.45
		if int(S.face) == 0:
			S.side_a += f / 13.0 * dt
		else:
			S.side_b += f / 11.0 * dt
		if pan > 212.0:
			S.burn += (pan - 212.0) / 40.0 * 0.16 * dt
		var up := _side(S)
		if up > 1.55:
			S.burn += 0.05 * dt
		if not S.said.has("tf") and int(S.face) == 0 and float(S.side_a) >= 0.85:
			S.said["tf"] = true
			m.say("tofu_flip_now", "impatient", 0.0, true)
		if not S.said.has("tb") and int(S.face) == 1 and float(S.side_b) >= 0.85:
			S.said["tb"] = true
			m.say("tofu_serve_now", "impatient", 0.0, true)
	elif d == "scallion":
		if not S.food:
			return
		var f2: float = clampf((pan - 100.0) / 80.0, 0.0, 1.5)
		var k := "side_a" if int(S.face) == 0 else "side_b"
		S[k] = float(S[k]) + f2 / 15.0 * dt
		if pan > 214.0:
			S.burn += (pan - 214.0) / 40.0 * 0.16 * dt
		if float(S[k]) > 1.6:
			S.burn += 0.045 * dt
		S.press_anim = maxf(0.0, float(S.press_anim) - dt * 2.5)
	elif d == "ribs":
		if not S.food:
			return
		S.since_turn = float(S.since_turn) + dt
		S.since_coat = float(S.since_coat) + dt
		if not S.sauced:
			var f3: float = clampf((pan - 120.0) / 70.0, 0.0, 1.5)
			var even := 1.0 if int(S.turns) >= 1 else 0.8
			S.fried = float(S.fried) + f3 / 16.0 * dt * even
			if pan > 222.0:
				S.burn += (pan - 222.0) / 40.0 * 0.14 * dt
			if float(S.fried) > 1.7:
				S.burn += 0.04 * dt
			if float(S.since_turn) > 9.0 and float(S.fried) > 0.3:
				S.since_turn = 0.0
				m.say("ribs_turn", "impatient", 6.0)
		else:
			var f4: float = clampf((pan - 95.0) / 65.0, 0.0, 1.6)
			S.sauce = float(S.sauce) + f4 / 12.0 * dt
			if pan > 196.0:
				S.burn += (pan - 196.0) / 36.0 * 0.22 * dt
			if float(S.sauce) > 1.5:
				S.burn += 0.06 * dt
			if not S.said.has("rs") and float(S.sauce) >= 0.85:
				S.said["rs"] = true
				m.say("ribs_serve_now", "impatient", 0.0, true)
	elif d == "brulee":
		var st := int(S.stage)
		S.torch_anim = maxf(0.0, float(S.torch_anim) - dt * 2.0)
		if st == 2:
			var f5: float = clampf((pan - 70.0) / 50.0, 0.0, 1.6)
			S.set = float(S.set) + f5 / 15.0 * dt
			if pan > 140.0:
				S.curdle = float(S.curdle) + (pan - 140.0) / 40.0 * 0.12 * dt
			if float(S.set) > 1.6:
				S.curdle = float(S.curdle) + 0.04 * dt
			if not S.said.has("bk") and float(S.set) >= 0.9:
				S.said["bk"] = true
				m.say("bake_done", "impatient", 0.0, true)
		elif st == 4:
			var cool: float = 1.0 if S.heat == 0 else 0.25
			S.chill = float(S.chill) + dt / 6.0 * cool
			if float(S.chill) >= 1.0:
				S.stage = 5
				m.play_sfx("unlock", 1.2, -10.0)
				m.say("chill_done", "thumbsup", 0.0, true)
		elif st == 7:
			if float(S.caramel) > 1.35:
				S.burn = maxf(float(S.burn), 0.3)

static func golden(S: Dictionary) -> String:
	if float(S.burn) > 0.5:
		return ""
	match S.dish:
		"tofu":
			if not S.food:
				return ""
			if int(S.face) == 0 and float(S.side_a) >= 0.85 and float(S.side_a) <= 1.2:
				return "flip"
			if int(S.face) == 1 and float(S.side_b) >= 0.85 and float(S.side_b) <= 1.2:
				return "serve"
		"scallion":
			if not S.food:
				return ""
			var pk := int(S.press_a) if int(S.face) == 0 else int(S.press_b)
			var sd := _side(S)
			if pk < 2 and sd >= 0.3 and float(S.t) - float(S.last_press) > 1.6:
				return "press"
			if int(S.face) == 0 and pk >= 2 and sd >= 0.85 and sd <= 1.25 and int(S.flips) == 0:
				return "flip"
			if int(S.face) == 1 and pk >= 2 and sd >= 0.85 and sd <= 1.25:
				return "serve"
		"ribs":
			if not S.food:
				return ""
			if not S.sauced:
				if float(S.fried) >= 0.85 and float(S.fried) <= 1.25 and int(S.turns) >= 1:
					return "sauce"
				if float(S.since_turn) > 5.0 and float(S.fried) > 0.25 and int(S.turns) < 2:
					return "turn"
			else:
				if float(S.sauce) >= 0.85 and float(S.sauce) <= 1.25:
					return "serve" if int(S.coats) >= 2 else "coat"
				if float(S.since_coat) > 2.5 and int(S.coats) < 3:
					return "coat"
		"brulee":
			var st := int(S.stage)
			if st == 2 and float(S.set) >= 0.9 and float(S.set) <= 1.3 and S.heat == 0:
				return "chill"
			if st == 6:
				return "torch"
			if st == 7 and float(S.caramel) >= 0.85 and float(S.caramel) <= 1.3:
				return "serve"
			if st == 7 and float(S.caramel) < 0.85 and float(S.t) - float(S.last_torch) > 0.6:
				return "torch"
	return ""

static func zone(S: Dictionary) -> Array:
	match S.dish:
		"tofu": return [150.0, 195.0]
		"scallion": return [150.0, 195.0]
		"ribs":
			return [135.0, 180.0] if S.sauced else [170.0, 210.0]
		"brulee":
			var st := int(S.stage)
			if st == 4 or st >= 5:
				return [20.0, 60.0]
			return [100.0, 132.0]
	return [140.0, 180.0]

static func hint(S: Dictionary) -> String:
	var pan: float = S.pan
	if float(S.burn) > 0.3 and S.dish != "brulee":
		return "快燒焦了，立刻按「起鍋」！"
	match S.dish:
		"tofu":
			if not S.dried and not S.food:
				return "步驟 1：按「擦乾豆腐」，用廚房紙吸乾水分才煎得金黃"
			if not S.oil:
				return "步驟 2：按「倒油」，再開「中火」預熱"
			if not S.food:
				if S.heat == 0:
					return "步驟 3：開「中火」預熱鍋子"
				if pan < 130.0:
					return "鍋子還不夠熱，等指針進入黃金區"
				return "鍋溫到了！按「下豆腐」"
			if S.broken:
				return "豆腐破了！把另一面煎金黃後按「起鍋」"
			if int(S.face) == 0:
				if float(S.side_a) < 0.85:
					if pan > 206.0:
						return "火太大了！轉「中小火」以免燒焦"
					return "底部正在結皮，結皮前不要翻面，耐心等"
				return "底部金黃結皮了！按「翻面」（只能翻一次）"
			if float(S.side_b) < 0.85:
				if pan > 206.0:
					return "火太大了！轉「中小火」以免燒焦"
				return "另一面正在煎，等它金黃"
			return "兩面金黃！按「起鍋」"
		"scallion":
			if not S.oil:
				return "步驟 1：按「倒油」，再開「中火」預熱"
			if not S.food:
				if S.heat == 0:
					return "步驟 2：開「中火」預熱鍋子"
				if pan < 120.0:
					return "鍋子還不夠熱，等指針進入黃金區"
				return "鍋溫到了！按「下麵餅」"
			var pk := int(S.press_a) if int(S.face) == 0 else int(S.press_b)
			var sd := _side(S)
			if pan > 208.0:
				return "火太大了！轉「中小火」以免燒焦"
			if pk < 2:
				if sd < 0.3:
					return "麵餅正在定型，稍等一下再壓"
				if float(S.t) - float(S.last_press) < 1.6:
					return "壓好了，等一下再壓第二次"
				return "按「壓平」把餅壓出層次（這一面壓 2 次）"
			if int(S.face) == 0 and int(S.flips) == 0:
				if sd < 0.85:
					return "這一面壓好了，等它煎到金黃再翻面"
				return "金黃了！按「翻面」"
			if sd < 0.85:
				return "另一面正在煎，等它金黃酥脆"
			return "兩面金黃酥脆！按「起鍋」"
		"ribs":
			if not S.food:
				if S.heat == 0:
					return "步驟 1：開「中火」預熱油鍋"
				if pan < 150.0:
					return "油鍋還不夠熱，等指針進入黃金區"
				return "油溫到了！按「下排骨」"
			if not S.sauced:
				if pan > 216.0:
					return "火太大了！轉「中火」以免炸焦"
				if float(S.fried) < 0.85:
					if int(S.turns) == 0 and float(S.fried) > 0.35:
						return "按「翻動排骨」，讓每一面都煎上色"
					return "排骨正在油煎上色，等它金黃"
				if int(S.turns) == 0:
					return "按「翻動排骨」，讓每一面都煎上色"
				return "排骨金黃了！按「倒糖醋醬」，再轉「中小火」"
			if pan > 190.0:
				return "糖醋醬容易焦！轉「中小火」"
			if float(S.sauce) < 0.85:
				if float(S.since_coat) > 2.5 and int(S.coats) < 2:
					return "按「翻炒裹醬」，讓醬汁均勻裹上排骨"
				return "醬汁正在收濃，記得翻炒裹醬"
			if int(S.coats) < 2:
				return "按「翻炒裹醬」，讓醬汁均勻裹上排骨"
			return "醬汁油亮濃稠！按「起鍋」"
		"brulee":
			var st := int(S.stage)
			match st:
				0:
					return "步驟 1：按「倒蛋奶液」，把香草蛋奶液倒入烤盅"
				1:
					if S.heat == 0:
						return "步驟 2：開「小火」，準備隔水烘烤"
					return "按「隔水烘烤」，隔水慢慢烘烤蛋奶液"
				2:
					if pan > 138.0:
						return "溫度太高會烤出蜂窩！轉「小火」或「關火」"
					if float(S.set) < 0.9:
						if S.heat == 0 and pan < 95.0:
							return "溫度偏低，開「小火」隔水烘烤"
						return "隔水烘烤中，蛋奶液正慢慢凝固，保持低溫"
					if S.heat != 0:
						return "蛋奶液凝固了！先按「關火」，再按「冷藏定型」"
					return "蛋奶液凝固了！按「冷藏定型」"
				4:
					if S.heat != 0:
						return "冷藏要保持「關火」，不然定型很慢"
					return "冷藏定型中，等烤布蕾完全凝固"
				5:
					return "定型完成！按「撒糖」，均勻撒上一層細砂糖"
				6:
					return "按「炙燒」，用噴槍把糖炙成焦糖"
				7:
					if float(S.caramel) < 0.85:
						return "繼續按「炙燒」，直到糖變成琥珀色"
					if float(S.caramel) <= 1.3:
						return "焦糖脆殼完成！按「上桌」"
					return "焦糖燒過頭了，按「上桌」"
	return ""

static func images(S: Dictionary) -> Array:
	if not S.food:
		return []
	var out: Array = []
	match S.dish:
		"tofu":
			var up := _side(S)
			if int(S.face) == 0:
				out = ["tf_0", "tf_1", clampf(up / 0.85, 0.0, 1.0)]
			else:
				out = ["tf_1", "tf_2", clampf(up / 0.85, 0.0, 1.0)]
			if S.burn > 0.2:
				out = [out, ["tf_3", "tf_3", 0.0], clampf((float(S.burn) - 0.2) / 0.7, 0.0, 1.0)]
		"scallion":
			var v := (float(S.side_a) + float(S.side_b)) * 0.5 if int(S.flips) > 0 else float(S.side_a) * 0.6
			out = _chain3(["cb_0", "cb_1", "cb_2"], v / 0.85 * 2.0)
			if S.burn > 0.2:
				out = [out, ["cb_3", "cb_3", 0.0], clampf((float(S.burn) - 0.2) / 0.7, 0.0, 1.0)]
		"ribs":
			if not S.sauced:
				out = ["rb_0", "rb_1", clampf(float(S.fried) / 0.9, 0.0, 1.0)]
			else:
				out = ["rb_1", "rb_2", clampf(float(S.sauce) / 0.9, 0.0, 1.0)]
			if S.burn > 0.2:
				out = [out, ["rb_3", "rb_3", 0.0], clampf((float(S.burn) - 0.2) / 0.7, 0.0, 1.0)]
		"brulee":
			var st := int(S.stage)
			if st <= 1:
				out = ["bl_0", "bl_0", 0.0]
			elif st == 2:
				out = ["bl_0", "bl_1", clampf(float(S.set) / 0.9, 0.0, 1.0)]
			elif st <= 5:
				out = ["bl_1", "bl_1", 0.0]
			elif st == 6:
				out = ["bl_2", "bl_2", 0.0]
			else:
				out = ["bl_2", "bl_3", clampf(float(S.caramel) / 0.9, 0.0, 1.0)]
				if float(S.caramel) > 1.3:
					out = [out, ["bl_4", "bl_4", 0.0], clampf((float(S.caramel) - 1.3) / 0.5, 0.0, 1.0)]
			if float(S.curdle) > 0.3:
				out = [out, ["bl_1", "bl_1", 0.0], 0.0]
	return out

static func _chain3(names: Array, v: float) -> Array:
	v = clampf(v, 0.0, 2.0)
	var i := mini(int(floor(v)), 1)
	var f := v - i
	return [names[i], names[i + 1], f * f * (3.0 - 2.0 * f)]

static func danger(S: Dictionary) -> bool:
	if S.dish == "brulee":
		return float(S.curdle) > 0.3 or float(S.caramel) > 1.3 or (int(S.stage) == 2 and S.pan > 140.0)
	return float(S.burn) > 0.2 or S.pan > 215.0

static func score(S: Dictionary) -> Dictionary:
	var reasons := []
	var fatal := false
	var visual := "perfect"
	var look := 100.0
	var heat := 100.0
	var cap := 3
	var raw := false
	var over := false
	var doneness := 100.0
	var done_text := ""
	var look_text := ""
	match S.dish:
		"tofu":
			if not S.food:
				fatal = true; visual = "raw"; reasons.append("鍋子裡空空的，豆腐還沒下鍋！")
			var a := float(S.side_a)
			var b := float(S.side_b)
			doneness = clampf((a + b) / 1.8 * 100.0, 0, 100)
			if S.stuck:
				fatal = true; reasons.append("沒倒油就下豆腐，豆腐整個黏在鍋底！"); look -= 40
			if S.wet:
				reasons.append("豆腐沒擦乾就下鍋，水分太多煎不出金黃脆皮。"); look -= 20; heat -= 10; cap = mini(cap, 1)
			elif not S.dried and S.food:
				cap = mini(cap, 1)
			if S.cold_drop:
				reasons.append("鍋子還沒熱就下豆腐，容易黏鍋。"); cap = mini(cap, 2); look -= 10
			if S.broken:
				reasons.append("底部還沒結皮就翻面，豆腐整個碎掉了！"); look -= 40; cap = mini(cap, 1); visual = "over"
			if int(S.flips) == 0 and S.food:
				reasons.append("完全沒翻面，另一面還是白白的。"); cap = mini(cap, 1); raw = true
			if S.food and (a < 0.55 or (int(S.flips) > 0 and b < 0.55)):
				fatal = true; raw = true; reasons.append("太早起鍋，豆腐表面還沒煎上色。"); visual = "raw"
			elif S.food and (a < 0.8 or (int(S.flips) > 0 and b < 0.8)):
				reasons.append("豆腐還沒煎到金黃，再煎一下會更好。"); cap = mini(cap, 2); raw = true
			if a > 1.5 or b > 1.5:
				reasons.append("煎太久了，豆腐表面變得太硬。"); cap = mini(cap, 2); over = true
			done_text = "外酥內嫩剛剛好" if not raw and not over else ("表面未熟" if raw else "表面偏硬")
			look_text = "金黃香煎・外酥內嫩"
		"scallion":
			if not S.food:
				fatal = true; visual = "raw"; reasons.append("鍋子裡空空的，麵餅還沒下鍋！")
			var a2 := float(S.side_a)
			var b2 := float(S.side_b)
			doneness = clampf((a2 + b2) / 1.8 * 100.0, 0, 100)
			if S.stuck:
				fatal = true; reasons.append("沒倒油就下麵餅，餅皮黏在鍋底撕不下來！"); look -= 40
			if S.cold_drop:
				reasons.append("鍋子還沒熱就下麵餅，餅皮容易吸油。"); cap = mini(cap, 2)
			if int(S.flips) == 0 and S.food:
				reasons.append("沒有翻面，另一面還是生麵皮。"); raw = true; cap = mini(cap, 1)
			if S.food and (a2 < 0.55 or (int(S.flips) > 0 and b2 < 0.55)):
				fatal = true; raw = true; reasons.append("太早起鍋，蔥油餅還是生的！"); visual = "raw"
			elif S.food and (a2 < 0.8 or (int(S.flips) > 0 and b2 < 0.8)):
				reasons.append("蔥油餅還沒煎到金黃酥脆。"); cap = mini(cap, 2); raw = true
			var pa := int(S.press_a)
			var pb := int(S.press_b)
			if S.food and (pa < 2 or pb < 2):
				reasons.append("壓平的次數不夠，餅皮沒有酥脆的層次。"); cap = mini(cap, 1 if (pa == 0 or pb == 0) else 2); look -= 15
			if S.torn:
				reasons.append("壓太多次，餅皮被壓破、變得死硬。"); cap = mini(cap, 1); look -= 25; over = true
			if S.early_press:
				reasons.append("麵餅還沒定型就壓，餅皮黏在鍋鏟上。"); cap = mini(cap, 2); look -= 10
			if a2 > 1.55 or b2 > 1.55:
				reasons.append("煎太久了，蔥油餅變得又乾又硬。"); cap = mini(cap, 2); over = true
			done_text = "外酥內Q剛剛好" if not raw and not over else ("餅皮未熟" if raw else "偏乾偏硬")
			look_text = "金黃酥脆・層次分明"
		"ribs":
			if not S.food:
				fatal = true; visual = "raw"; reasons.append("鍋子裡空空的，排骨還沒下鍋！")
			var fr := float(S.fried)
			var sc := float(S.sauce)
			doneness = clampf(fr / 0.9 * 60.0 + (sc / 0.9 * 40.0 if S.sauced else 0.0), 0, 100)
			if S.cold_drop:
				reasons.append("油鍋還沒熱就下排骨，排骨吸油又軟。"); cap = mini(cap, 2)
			if not S.sauced and S.food:
				fatal = true; raw = true; visual = "raw"; reasons.append("還沒倒糖醋醬就起鍋，這不是糖醋排骨！")
			if S.sauce_early:
				reasons.append("排骨還沒煎到金黃就倒醬，外皮不香。"); cap = mini(cap, 1); look -= 15
			if int(S.turns) == 0 and S.food:
				reasons.append("排骨都沒翻動，有一面沒煎上色。"); cap = mini(cap, 2); look -= 10
			if fr < 0.55 and S.food:
				fatal = true; raw = true; reasons.append("排骨還沒炸熟就起鍋，裡面還是生的！"); visual = "raw"
			if S.sauced and sc < 0.55:
				reasons.append("醬汁還沒收濃就起鍋，稀稀的掛不住排骨。"); cap = mini(cap, 1); raw = true
			elif S.sauced and sc < 0.8:
				reasons.append("醬汁還不夠濃稠，再收一下會更油亮。"); cap = mini(cap, 2)
			if S.sauced and int(S.coats) < 2:
				reasons.append("裹醬次數不夠，醬汁沒有均勻裹上排骨。"); cap = mini(cap, 1 if int(S.coats) == 0 else 2); look -= 12
			if S.sauced and sc > 1.5:
				reasons.append("醬汁收過頭，糖分開始發苦。"); cap = mini(cap, 1); over = true
			done_text = "酸甜入味剛剛好" if not raw and not over else ("排骨未熟" if raw else "收汁過頭")
			look_text = "糖醋油亮・酸甜誘人"
		"brulee":
			var st := int(S.stage)
			var setv := float(S.set)
			doneness = clampf(setv / 0.95 * 50.0 + float(S.chill) * 20.0 + clampf(float(S.caramel) / 0.9, 0, 1) * 30.0, 0, 100)
			if st == 0:
				fatal = true; visual = "raw"; reasons.append("烤盅裡空空的，還沒倒入蛋奶液！")
			elif st < 7:
				fatal = true; raw = true; visual = "raw"
				var miss: String = ["", "還沒開始隔水烘烤", "還沒烘烤完成", "還沒烘烤完成", "還在冷藏定型", "還沒撒糖", "還沒炙燒焦糖"][st]
				reasons.append("步驟還沒做完就上桌：%s！" % miss)
			if setv < 0.85 and st >= 3:
				reasons.append("蛋奶液還沒凝固就拿去冷藏，烤布蕾沒有定型。"); cap = mini(cap, 1); raw = true
			if S.flags.get("chill_early", false) and setv >= 0.85:
				cap = mini(cap, 2)
			if float(S.curdle) > 0.6:
				fatal = true; reasons.append("隔水烘烤溫度太高，蛋奶液烤出蜂窩、口感粗糙！"); visual = "over"; look -= 40
			elif float(S.curdle) > 0.25:
				reasons.append("烘烤溫度偏高，表面有些小氣孔。"); cap = mini(cap, 2); look -= 15
			if S.chill_hot:
				reasons.append("沒關火就冷藏，定型效果比較差。"); cap = mini(cap, 2)
			var cm := float(S.caramel)
			if st >= 7:
				if cm < 0.6:
					reasons.append("炙燒不足，糖還沒融化成焦糖。"); cap = mini(cap, 1); raw = true
				elif cm < 0.85:
					reasons.append("炙燒稍微不足，焦糖顏色偏淡。"); cap = mini(cap, 2)
				elif cm > 1.6:
					fatal = true; visual = "burnt"; reasons.append("炙燒過頭，焦糖燒黑發苦！"); look -= 50
				elif cm > 1.3:
					reasons.append("炙燒稍微過頭，焦糖有點苦。"); cap = mini(cap, 2); over = true
			done_text = "滑嫩蛋奶・焦糖脆殼" if not raw and not over else ("尚未完成" if raw else "過頭")
			look_text = "琥珀焦糖・喀滋脆殼"
	if S.dish != "brulee":
		if float(S.burn) >= 0.75:
			fatal = true; visual = "burnt"; reasons.append("火太大，整個燒焦發苦了！"); look -= 60; heat -= 40
		elif float(S.burn) >= 0.25:
			reasons.append("有地方煎焦了，下次注意火力。"); look -= 24; heat -= 15; cap = mini(cap, 1); over = true
	if visual == "perfect":
		if raw: visual = "raw"
		elif over: visual = "over"
	if visual != "perfect":
		look -= 15
	if visual == "burnt": look_text = "焦黑苦味"
	elif visual == "raw": look_text = "半生不熟"
	elif visual == "over": look_text = "顏色偏深"
	return {"reasons": reasons, "fatal": fatal, "visual": visual, "look": look, "heat_score": heat, "cap": cap,
		"doneness": clampf(doneness, 0, 100), "done_text": done_text, "look_text": look_text}

static func result_tex(d: String, v: String) -> String:
	if v == "burnt":
		return "plated_" + d + "_burnt"
	if v == "raw":
		return "plated_" + d + "_raw"
	return "plated_" + d
