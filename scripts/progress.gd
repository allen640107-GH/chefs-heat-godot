extends RefCounted
## 章節、金星、隱藏解鎖、鍋具外觀與養鍋進度（純資料／純函式）。

# v2.2：依烹飪難度由簡到難排列（難度 1 → 2 → 3），新增豆腐、蔥油餅、糖醋排骨、烤布蕾
const CHAPTERS := [
	{"name": "第1章 熱身", "dishes": ["egg", "greens", "scramble", "tofu"]},
	{"name": "第2章 實戰", "dishes": ["shrimp", "scallion", "salmon", "gyoza", "teriyaki"]},
	{"name": "第3章 巔峰", "dishes": ["steak", "chicken", "ribs", "sanbei", "brulee"]},
	{"name": "★ 隱藏", "dishes": ["pork_belly"]},
]
const MAIN := ["egg", "greens", "scramble", "tofu", "shrimp", "scallion", "salmon", "gyoza", "teriyaki", "steak", "chicken", "ribs", "sanbei", "brulee"]
## v2.1 以前的主線（舊存檔遷移時判斷舊版解鎖用）
const OLD_MAIN := ["egg", "scramble", "greens", "steak", "salmon", "gyoza", "shrimp", "chicken", "teriyaki", "sanbei"]
const HIDDEN := "pork_belly"
const HIDDEN_STARS := 20

const PANS := [
	{"id": "cast_iron", "name": "經典鑄鐵鍋", "stars": 0},
	{"id": "iron_wok", "name": "台灣傳統黑鐵鍋", "stars": 6},
	{"id": "stainless", "name": "職人不鏽鋼鍋", "stars": 12},
	{"id": "copper", "name": "法式手工紅銅鍋", "stars": 18},
	{"id": "gold", "name": "傳說黃金神鍋", "stars": 24},
]
const WOK_STAGES := ["銀灰新鐵鍋", "開鍋燒藍鐵鍋", "十年老師傅油亮包漿鎮店神鍋"]
const WOK_NEED := [0, 3, 8]

static func grade_stars(g: String) -> int:
	return {"S": 3, "A": 2, "B": 1}.get(g, 0)

static func dish_stars(save: Dictionary, id: String) -> int:
	var best: Dictionary = save.get("best", {})
	var n := 0
	for md in ["tutorial", "battle", "timeattack"]:
		n = maxi(n, grade_stars(str(best.get(id + "_" + md, ""))))
	return n

static func total_stars(save: Dictionary) -> int:
	var n := 0
	for id in MAIN:
		n += dish_stars(save, id)
	n += dish_stars(save, HIDDEN)
	return n

static func main_cleared(save: Dictionary) -> int:
	var n := 0
	for id in MAIN:
		if dish_stars(save, id) > 0:
			n += 1
	return n

static func old_main_cleared(save: Dictionary) -> int:
	var n := 0
	for id in OLD_MAIN:
		if dish_stars(save, id) > 0:
			n += 1
	return n

## 舊版（v2.1）規則下是否已解鎖：新增菜色後不收回
static func legacy_all_clear(save: Dictionary) -> bool:
	return old_main_cleared(save) >= OLD_MAIN.size()

static func hidden_unlocked(save: Dictionary) -> bool:
	return total_stars(save) >= HIDDEN_STARS or main_cleared(save) >= MAIN.size() or legacy_all_clear(save) or bool(save.get("keep_hidden_v22", false))

## 結局／通關回顧：主線全通關，或舊版已全通關（保留）
static func finale_ready(save: Dictionary) -> bool:
	return main_cleared(save) >= MAIN.size() or legacy_all_clear(save) or bool(save.get("finale_seen", false)) or bool(save.get("keep_finale_v22", false))

static func max_stars() -> int:
	return (MAIN.size() + 1) * 3

static func pan_unlocked(save: Dictionary, id: String) -> bool:
	for p in PANS:
		if p.id == id:
			if total_stars(save) >= int(p.stars):
				return true
			return id == "gold" and (main_cleared(save) >= MAIN.size() or legacy_all_clear(save) or bool(save.get("keep_gold_v22", false)))
	return false

static func equipped(save: Dictionary) -> String:
	var id: String = str(save.get("pan", "cast_iron"))
	return id if pan_unlocked(save, id) else "cast_iron"

static func wok_stage(save: Dictionary) -> int:
	var n := int(save.get("wok_clears", 0))
	return 2 if n >= WOK_NEED[2] else (1 if n >= WOK_NEED[1] else 0)

static func wok_progress_text(save: Dictionary) -> String:
	var s := wok_stage(save)
	if s >= 2:
		return "滿階・鎮店神鍋"
	return "第 %d 階・再完成 %d 道進化" % [s + 1, WOK_NEED[s + 1] - int(save.get("wok_clears", 0))]

static func pan_tex(save: Dictionary, id: String) -> String:
	match id:
		"iron_wok": return "pan_iron%d" % (wok_stage(save) + 1)
		"stainless": return "pan_stainless"
		"copper": return "pan_copper"
		"gold": return "pan_gold"
	return "pan_skillet"

static func pan_thumb(save: Dictionary, id: String) -> String:
	match id:
		"iron_wok": return "th_iron%d" % (wok_stage(save) + 1)
		"stainless": return "th_stainless"
		"copper": return "th_copper"
		"gold": return "th_gold"
	return "th_cast"

static func pan_name(save: Dictionary, id: String) -> String:
	for p in PANS:
		if p.id == id:
			return p.name
	return ""

## 回傳目前已達成的解鎖代號（用來比對「這一局新解鎖了什麼」）
static func unlock_keys(save: Dictionary) -> Array:
	var out := []
	for p in PANS:
		if p.id != "cast_iron" and pan_unlocked(save, p.id):
			out.append(p.id)
	if hidden_unlocked(save):
		out.append("hidden")
	if pan_unlocked(save, "iron_wok"):
		for s in range(1, wok_stage(save) + 1):
			out.append("wok%d" % (s + 1))
	return out

## v2.2 存檔遷移：只補欄位、記錄舊版已解鎖內容，絕不刪除任何成績。
static func migrate_v22(save: Dictionary) -> void:
	if bool(save.get("order_v22", false)):
		return
	if legacy_all_clear(save):
		save["keep_hidden_v22"] = true
		save["keep_gold_v22"] = true
		save["keep_finale_v22"] = true
	if total_stars(save) >= HIDDEN_STARS:
		save["keep_hidden_v22"] = true
	save["order_v22"] = true
