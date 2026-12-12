extends Node
## 진행 상태(직업, 레벨, 골드, 인벤토리, 클리어 기록), 저장/불러오기, 입력 설정, 화면 전환.

const SAVE_PATH := "user://lunatic_nights_save.json"
const MAX_STACK := 9
const MAX_LEVEL := 30
const ADVANCE_LEVEL := 10
const MAX_UPGRADE := 10

var main: Node = null
var font: Font
var ui_theme: Theme

var class_id := "warrior"
var job_id := ""
var level := 1
var xp := 0
var gold := 150
var weapon_lv := 0
var armor_lv := 0
var items: Dictionary = {}
var quick_id := ""
var cleared: Dictionary = {}
var treasures := 0

# 런(출정) 상태
var chain := 0            # 연속 진행 횟수 (보상 배율)
var carry_hp := -1.0      # 연속 진행 시 이어지는 HP/MP 비율
var carry_mp := -1.0

# 마을 행상인
var peddler_here := false
var peddler_stock: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	_setup_input()
	font = make_font()
	ThemeDB.fallback_font = font
	ui_theme = UIKit.make_theme(font)


## 기본 글꼴: 게임에 담은 Noto Sans KR (OFL, assets/fonts/). 다른 PC에 한글 글꼴이 없어도 같은 모양이다.
## 가변 글꼴이라 굵기를 정해 둔다. 기호·이모지는 Noto Sans Symbols 2, Noto Emoji로 채운다.
static func make_font(weight: int = 400) -> Font:
	var base: FontFile = load("res://assets/fonts/NotoSansKR.ttf")
	base.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var fallbacks: Array[Font] = [load("res://assets/fonts/NotoSansSymbols2.ttf"), load("res://assets/fonts/NotoEmoji.ttf")]
	base.fallbacks = fallbacks
	var v := FontVariation.new()
	v.base_font = base
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return v


# ------------------------------------------------------------ 입력 ----
func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"attack": [KEY_J], "jump": [KEY_K, KEY_SPACE], "grab": [KEY_L], "launch": [KEY_H],
		"dash": [KEY_SHIFT], "skill1": [KEY_U], "skill2": [KEY_I], "skill3": [KEY_O],
		"slot_prev": [KEY_Q], "slot_next": [KEY_E], "slot_use": [KEY_R],
		"interact": [KEY_F], "pause": [KEY_ESCAPE], "help": [KEY_F1],
	}
	var pads := {
		"attack": [JOY_BUTTON_X], "jump": [JOY_BUTTON_A], "grab": [JOY_BUTTON_B], "launch": [JOY_BUTTON_Y],
		"slot_prev": [JOY_BUTTON_LEFT_SHOULDER], "slot_next": [JOY_BUTTON_RIGHT_SHOULDER],
		"slot_use": [JOY_BUTTON_DPAD_DOWN], "interact": [JOY_BUTTON_DPAD_UP], "pause": [JOY_BUTTON_START],
		"skill1": [JOY_BUTTON_DPAD_LEFT], "skill2": [JOY_BUTTON_DPAD_RIGHT], "skill3": [JOY_BUTTON_RIGHT_STICK],
		"dash": [JOY_BUTTON_LEFT_STICK], "help": [JOY_BUTTON_BACK],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.4)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for action in pads:
		for b in pads[action]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			InputMap.action_add_event(action, jb)
	var axes := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in axes:
		var jm := InputEventJoypadMotion.new()
		jm.axis = axes[action][0]
		jm.axis_value = axes[action][1]
		InputMap.action_add_event(action, jm)
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 1.0
	InputMap.action_add_event("dash", rt)
	# 메뉴 확인 키에 J / F 추가
	for k in [KEY_J, KEY_F]:
		var ev2 := InputEventKey.new()
		ev2.physical_keycode = k
		InputMap.action_add_event("ui_accept", ev2)


# ------------------------------------------------------------ 화면 ----
func goto(screen: String, params: Dictionary = {}) -> void:
	call_deferred("_do_goto", screen, params)


func _do_goto(screen: String, params: Dictionary) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	var paths := {
		"title": "res://scripts/scenes/title.gd",
		"class_select": "res://scripts/scenes/class_select.gd",
		"town": "res://scripts/scenes/town.gd",
		"world_map": "res://scripts/scenes/world_map.gd",
		"stage": "res://scripts/scenes/stage.gd",
		"prologue": "res://scripts/prologue/prologue.gd",
		"settings": "res://scripts/scenes/settings.gd",
		"tutorial": "res://scripts/scenes/tutorial.gd",
	}
	var n = load(paths[screen]).new()
	n.params = params
	main.show_screen(n)


# ------------------------------------------------------------ 성장 ----
func new_game(cid: String) -> void:
	class_id = cid
	job_id = ""
	level = 1
	xp = 0
	gold = 150
	weapon_lv = 0
	armor_lv = 0
	items = {"hp_potion": 3, "mp_potion": 2, "scroll_fire": 1, "scroll_ice": 1}
	quick_id = "hp_potion"
	cleared = {}
	treasures = 0
	chain = 0
	carry_hp = -1.0
	carry_mp = -1.0
	roll_peddler()


func class_title() -> String:
	if job_id != "":
		return DB.JOBS[job_id]["name"]
	return DB.CLASSES[class_id]["name"]


func xp_to_next() -> int:
	return 50 + 40 * (level - 1)


## 경험치를 더하고 오른 레벨 수를 돌려준다.
func add_xp(n: int) -> int:
	var gained := 0
	xp += n
	while level < MAX_LEVEL and xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		gained += 1
	if level >= MAX_LEVEL:
		xp = 0
	return gained


func can_advance() -> bool:
	return job_id == "" and level >= ADVANCE_LEVEL


func advance(jid: String) -> void:
	if can_advance() and DB.JOBS.has(jid) and DB.JOBS[jid]["base"] == class_id:
		job_id = jid


func get_stats() -> Dictionary:
	var c: Dictionary = DB.CLASSES[class_id]
	var lv_mul := 1.0 + 0.09 * float(level - 1)
	var s := {
		"hp": float(c["hp"]) * lv_mul,
		"mp": float(c["mp"]) * (1.0 + 0.04 * float(level - 1)),
		"atk": float(c["atk"]) * lv_mul + weapon_lv * 3.0,
		"def": float(c["def"]) + level * 0.6 + armor_lv * 3.0,
		"speed": float(c["speed"]),
		"mp_regen": float(c["mp_regen"]),
		"crit": 0.05,
		"grab": float(c["grab"]),
		"passive": "",
		"skills": (c["skills"] as Array).duplicate(),
	}
	if job_id != "":
		var j: Dictionary = DB.JOBS[job_id]
		s["hp"] *= float(j.get("hp_mul", 1.0))
		s["mp"] *= float(j.get("mp_mul", 1.0))
		s["atk"] *= float(j.get("atk_mul", 1.0))
		s["def"] *= float(j.get("def_mul", 1.0))
		s["speed"] *= float(j.get("speed_mul", 1.0))
		s["mp_regen"] *= float(j.get("regen_mul", 1.0))
		s["crit"] += float(j.get("crit", 0.0))
		s["passive"] = j["passive"]
		s["skills"].append(j["skill"])
	return s


# -------------------------------------------------------------- 아이템 ----
func item_count(id: String) -> int:
	return int(items.get(id, 0))


func add_item(id: String, n: int = 1) -> bool:
	var c := item_count(id)
	if c >= MAX_STACK:
		return false
	items[id] = mini(MAX_STACK, c + n)
	return true


func consume_item(id: String) -> bool:
	var c := item_count(id)
	if c <= 0:
		return false
	items[id] = c - 1
	return true


func owned_quick_items() -> Array:
	var out: Array = []
	for id in DB.QUICK_ORDER:
		if item_count(id) > 0:
			out.append(id)
	return out


func quick_selected() -> String:
	if quick_id != "" and item_count(quick_id) > 0:
		return quick_id
	var owned := owned_quick_items()
	if owned.is_empty():
		return ""
	quick_id = owned[0]
	return quick_id


func upgrade_cost(kind: String) -> int:
	var lv := weapon_lv if kind == "weapon" else armor_lv
	return 120 + 90 * lv


## 보물 감정: 결과 문자열 목록을 돌려준다.
func appraise_all() -> Array:
	var out: Array = []
	var cleared_count := cleared.size()
	while treasures > 0:
		treasures -= 1
		var r := randf()
		if r < 0.68:
			var g := randi_range(60, 260) + cleared_count * 40
			gold += g
			out.append("고대 금화 — %d G" % g)
		elif r < 0.9:
			var sid: String = ["scroll_fire", "scroll_ice", "scroll_thunder", "scroll_holy"].pick_random()
			if add_item(sid):
				out.append(DB.ITEMS[sid]["name"])
			else:
				gold += 80
				out.append(DB.ITEMS[sid]["name"] + " (가득 차 80 G에 매각)")
		else:
			if add_item("elixir"):
				out.append("달빛 엘릭서")
			else:
				gold += 150
				out.append("달빛 엘릭서 (가득 차 150 G에 매각)")
	return out


func roll_peddler() -> void:
	peddler_here = randf() < 0.75
	peddler_stock = []
	var pool := ["hp_potion", "mp_potion", "elixir", "scroll_fire", "scroll_ice", "scroll_thunder", "scroll_holy"]
	pool.shuffle()
	for i in 3:
		var id: String = pool[i]
		var price := int(float(DB.ITEMS[id]["price"]) * randf_range(0.55, 0.95))
		peddler_stock.append({"id": id, "price": price, "qty": randi_range(1, 3)})
	if randf() < 0.6:
		var kind: String = ["up_weapon", "up_armor"].pick_random()
		peddler_stock.append({"id": kind, "price": int(upgrade_cost("weapon" if kind == "up_weapon" else "armor") * 0.7), "qty": 1})


# -------------------------------------------------------------- 진행도 ----
func stage_key(i: int, route: String) -> String:
	return str(DB.STAGES[i]["id"]) + route


func is_cleared(i: int, route: String) -> bool:
	return cleared.has(stage_key(i, route))


func stage_unlocked(i: int) -> bool:
	if i <= 0:
		return true
	return is_cleared(i - 1, "A") or is_cleared(i - 1, "B")


func route_unlocked(i: int, route: String) -> bool:
	if i >= DB.STAGES.size() or not stage_unlocked(i):
		return false
	if route == "A":
		return true
	return is_cleared(i, "A")


func mark_cleared(i: int, route: String) -> void:
	cleared[stage_key(i, route)] = true


# ------------------------------------------------------------ 저장 ----
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	var d := {
		"class_id": class_id, "job_id": job_id, "level": level, "xp": xp, "gold": gold,
		"weapon_lv": weapon_lv, "armor_lv": armor_lv, "items": items, "quick_id": quick_id,
		"cleared": cleared, "treasures": treasures,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY or not DB.CLASSES.has(d.get("class_id", "")):
		return false
	class_id = d["class_id"]
	job_id = str(d.get("job_id", ""))
	level = int(d.get("level", 1))
	xp = int(d.get("xp", 0))
	gold = int(d.get("gold", 0))
	weapon_lv = int(d.get("weapon_lv", 0))
	armor_lv = int(d.get("armor_lv", 0))
	items = {}
	var it = d.get("items", {})
	if typeof(it) == TYPE_DICTIONARY:
		for k in it:
			items[str(k)] = int(it[k])
	quick_id = str(d.get("quick_id", ""))
	cleared = {}
	var cl = d.get("cleared", {})
	if typeof(cl) == TYPE_DICTIONARY:
		for k in cl:
			cleared[str(k)] = true
	treasures = int(d.get("treasures", 0))
	chain = 0
	carry_hp = -1.0
	carry_mp = -1.0
	roll_peddler()
	return true
