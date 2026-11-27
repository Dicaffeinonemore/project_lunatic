class_name MenuPanel
extends Control
## 모달 메뉴 — 상점 / 행상인 / 전직의 전당 / 여관 / 일시정지 / 결과 대화상자.
## 키보드(방향키 + Enter/J/F)와 마우스 모두로 조작 가능. Esc 로 닫기.

signal closed
signal action(id: String)

var kind := ""
var player = null
var stage_ref = null
var data: Dictionary = {}
var stock: Array = []
var tab := "buy"
var view := ""
var msg := ""
var info_lines: Array = []
var closable := true
var box: VBoxContainer
var last_key := ""


func _ready() -> void:
	theme = GameState.ui_theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(620, 0)
	cc.add_child(pc)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	pc.add_child(box)
	_rebuild()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if view != "":
			view = ""
			_rebuild()
		elif closable:
			close()


func close() -> void:
	closed.emit()
	queue_free()


# --------------------------------------------------------------- 공통 ----
func _rebuild() -> void:
	if is_queued_for_deletion():
		return
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	match kind:
		"shop":
			_build_shop()
		"peddler", "stage_peddler":
			_build_peddler()
		"guild":
			_build_guild()
		"inn":
			_build_inn()
		"pause":
			_build_pause()
		"town_menu":
			_build_town_menu()
		"help":
			_build_help()
		"dialog":
			_build_dialog()
	_focus()


func _focus() -> void:
	call_deferred("_focus_now")


func _focus_now() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var b: Button = null
	if last_key != "":
		b = UIKit.find_meta_button(box, last_key)
	if b == null:
		b = UIKit.first_button(box)
	if b != null and b.is_inside_tree():
		b.grab_focus()


func _title(t: String) -> void:
	var l := UIKit.label(t, 24, UIKit.GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	box.add_child(HSeparator.new())


func _line(t: String, fsize: int = 16, col: Color = UIKit.TEXT, wrap: bool = true) -> Label:
	var l := UIKit.label(t, fsize, col, wrap)
	box.add_child(l)
	return l


func _mk(text: String, key: String, cb: Callable, disabled: bool = false) -> Button:
	var b := UIKit.button(text, _on_btn.bind(key, cb))
	b.set_meta("key", key)
	b.disabled = disabled
	return b


func _add(text: String, key: String, cb: Callable, disabled: bool = false) -> Button:
	var b := _mk(text, key, cb, disabled)
	box.add_child(b)
	return b


func _on_btn(key: String, cb: Callable) -> void:
	last_key = key
	cb.call()


func _close_btn() -> void:
	box.add_child(HSeparator.new())
	_add("닫기 (Esc)", "close", close)


func _msg_line() -> void:
	if msg != "":
		_line(msg, 15, UIKit.GREEN)


func _gold() -> int:
	var g := GameState.gold
	if stage_ref != null and is_instance_valid(stage_ref):
		g += int(stage_ref.run_gold)
	return g


func _spend(n: int) -> void:
	if stage_ref != null and is_instance_valid(stage_ref):
		var use := mini(n, int(stage_ref.run_gold))
		stage_ref.run_gold -= use
		n -= use
	GameState.gold -= n


func _refresh_player() -> void:
	if player != null and is_instance_valid(player):
		player.refresh_stats(false)


# --------------------------------------------------------------- 상점 ----
func _build_shop() -> void:
	_title("상점 — 철과 은의 상회")
	_line("보유 골드  %d G" % _gold(), 16, UIKit.GOLD, false)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for tp in [["buy", "구매"], ["upgrade", "장비 강화"], ["appraise", "보물 감정"]]:
		var label: String = ("▶ " if tab == tp[0] else "") + str(tp[1])
		tabs.add_child(_mk(label, "tab_" + str(tp[0]), _set_tab.bind(tp[0])))
	box.add_child(tabs)
	box.add_child(HSeparator.new())
	match tab:
		"buy":
			for id in DB.SHOP_ITEMS:
				_item_row(id, int(DB.ITEMS[id]["price"]), -1)
		"upgrade":
			for k in [["weapon", "무기 강화", "공격력 +3"], ["armor", "방어구 강화", "방어력 +3"]]:
				var kk: String = k[0]
				var lv := GameState.weapon_lv if kk == "weapon" else GameState.armor_lv
				var cost := GameState.upgrade_cost(kk)
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 10)
				var l := UIKit.label("%s   +%d → +%d   (%s)" % [k[1], lv, lv + 1, k[2]], 16)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(l)
				var maxed := lv >= GameState.MAX_UPGRADE
				var b := _mk("최대" if maxed else "%d G" % cost, "up_" + kk, _upgrade.bind(kk), maxed or _gold() < cost)
				b.custom_minimum_size = Vector2(110, 0)
				row.add_child(b)
				box.add_child(row)
		"appraise":
			_line("미감정 보물  %d개" % GameState.treasures, 17)
			_line("던전에서 주운 보물을 감정하면 고대 금화나 귀한 물품으로 바뀐다. 감정료는 개당 10 G.", 14, UIKit.DIM)
			var fee := GameState.treasures * 10
			_add("모두 감정하기 (%d G)" % fee, "appraise", _appraise, GameState.treasures <= 0 or GameState.gold < fee)
			for s in info_lines:
				_line("· " + str(s), 15, UIKit.GREEN)
	_msg_line()
	_close_btn()


func _set_tab(t: String) -> void:
	tab = t
	msg = ""
	info_lines = []
	_rebuild.call_deferred()


func _item_row(id: String, price: int, si: int, qty: int = -1) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(ItemIcon.new(id))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	var nm := ""
	var desc := ""
	var full := false
	if id == "up_weapon" or id == "up_armor":
		nm = "무기 강화 증서" if id == "up_weapon" else "방어구 강화 증서"
		desc = "즉시 %s +1 강화" % ("무기" if id == "up_weapon" else "방어구")
		var lv := GameState.weapon_lv if id == "up_weapon" else GameState.armor_lv
		full = lv >= GameState.MAX_UPGRADE
	else:
		nm = DB.ITEMS[id]["name"]
		desc = DB.ITEMS[id]["desc"]
		full = GameState.item_count(id) >= GameState.MAX_STACK
	v.add_child(UIKit.label(nm, 16))
	v.add_child(UIKit.label(desc, 13, UIKit.DIM))
	row.add_child(v)
	var cnt := ""
	if DB.ITEMS.has(id):
		cnt = "보유 %d/%d" % [GameState.item_count(id), GameState.MAX_STACK]
	if qty >= 0:
		cnt += ("  " if cnt != "" else "") + "재고 %d" % qty
	row.add_child(UIKit.label(cnt, 13, UIKit.DIM))
	var b := _mk("%d G" % price, "buy_%s_%d" % [id, si], _buy.bind(id, price, si), full or _gold() < price or qty == 0)
	b.custom_minimum_size = Vector2(96, 0)
	row.add_child(b)
	box.add_child(row)


func _buy(id: String, price: int, si: int) -> void:
	if _gold() < price:
		return
	if id == "up_weapon" or id == "up_armor":
		if id == "up_weapon":
			if GameState.weapon_lv >= GameState.MAX_UPGRADE:
				return
			GameState.weapon_lv += 1
		else:
			if GameState.armor_lv >= GameState.MAX_UPGRADE:
				return
			GameState.armor_lv += 1
		msg = "강화 완료!"
	else:
		if not GameState.add_item(id):
			return
		msg = "구매: " + str(DB.ITEMS[id]["name"])
	_spend(price)
	if si >= 0 and si < stock.size():
		stock[si]["qty"] = int(stock[si]["qty"]) - 1
	_refresh_player()
	_rebuild.call_deferred()


func _upgrade(kk: String) -> void:
	var cost := GameState.upgrade_cost(kk)
	var lv := GameState.weapon_lv if kk == "weapon" else GameState.armor_lv
	if lv >= GameState.MAX_UPGRADE or _gold() < cost:
		return
	_spend(cost)
	if kk == "weapon":
		GameState.weapon_lv += 1
	else:
		GameState.armor_lv += 1
	msg = "%s +%d 강화 성공!" % ["무기" if kk == "weapon" else "방어구", lv + 1]
	_refresh_player()
	_rebuild.call_deferred()


func _appraise() -> void:
	var fee := GameState.treasures * 10
	if GameState.treasures <= 0 or GameState.gold < fee:
		return
	GameState.gold -= fee
	info_lines = GameState.appraise_all()
	msg = "감정 완료"
	_rebuild.call_deferred()


# ------------------------------------------------------------- 행상인 ----
func _build_peddler() -> void:
	if kind == "peddler":
		_title("떠돌이 행상인")
		_line("\"붉은 달이 뜨는 밤엔 좋은 물건이 돌지… 오늘만 이 가격이야.\"", 15, UIKit.DIM)
	else:
		_title("행상인의 야영지")
		_line("\"던전 한복판에서 장사라니, 미친 짓이지. 그래도 값은 좀 쳐줘야겠어.\"", 15, UIKit.DIM)
	_line("지갑  %d G%s" % [_gold(), "  (이번 출정 획득분 우선 사용)" if stage_ref != null else ""], 15, UIKit.GOLD, false)
	box.add_child(HSeparator.new())
	var any := false
	for i in stock.size():
		var e: Dictionary = stock[i]
		if int(e["qty"]) <= 0:
			continue
		any = true
		_item_row(str(e["id"]), int(e["price"]), i, int(e["qty"]))
	if not any:
		_line("— 모두 팔렸다 —", 15, UIKit.DIM)
	if kind == "stage_peddler":
		box.add_child(HSeparator.new())
		var used: bool = data.get("rest_used", false)
		_add("모닥불 곁에서 휴식 — HP·MP 50% 회복 (80 G)" if not used else "이미 휴식했다", "rest", _rest, used or _gold() < 80)
	_msg_line()
	_close_btn()


func _rest() -> void:
	if data.get("rest_used", false) or _gold() < 80 or player == null:
		return
	_spend(80)
	data["rest_used"] = true
	player.hp = minf(player.max_hp, player.hp + player.max_hp * 0.5)
	player.mp = minf(player.max_mp, player.mp + player.max_mp * 0.5)
	msg = "기운을 되찾았다."
	_rebuild.call_deferred()


# --------------------------------------------------------------- 전직 ----
func _build_guild() -> void:
	_title("전직의 전당")
	var c: Dictionary = DB.CLASSES[GameState.class_id]
	_line("현재  %s   Lv.%d" % [GameState.class_title(), GameState.level], 17)
	if GameState.job_id != "":
		var j: Dictionary = DB.JOBS[GameState.job_id]
		_line("2차 전직 완료 — " + str(j["name"]), 18, UIKit.GOLD)
		_line(str(j["desc"]), 15)
		_line("패시브  " + str(j["passive_desc"]), 14, UIKit.GREEN)
	else:
		if GameState.level < GameState.ADVANCE_LEVEL:
			_line("2차 전직은 Lv.%d부터 가능하다. 던전에서 더 강해져라." % GameState.ADVANCE_LEVEL, 15, UIKit.RED)
		else:
			_line("자격을 갖추었다. 길을 선택하라. (선택은 되돌릴 수 없다)", 15, UIKit.GOLD)
		for jid in c["jobs"]:
			var j2: Dictionary = DB.JOBS[jid]
			var sd: Dictionary = DB.SKILLS[j2["skill"]]
			box.add_child(HSeparator.new())
			_line(str(j2["name"]), 19, UIKit.GOLD)
			_line(str(j2["desc"]), 15)
			_line("패시브  " + str(j2["passive_desc"]), 14, UIKit.GREEN)
			_line("전용 스킬 [O]  %s (MP %d) — %s" % [sd["name"], sd["mp"], sd["desc"]], 14, UIKit.DIM)
			if GameState.can_advance():
				_add("%s(으)로 전직한다" % j2["name"], "adv_" + str(jid), _advance.bind(jid))
	box.add_child(HSeparator.new())
	_line("보유 스킬", 16, UIKit.GOLD)
	var keys := ["U", "I", "O"]
	var sk: Array = GameState.get_stats()["skills"]
	for i in sk.size():
		var s2: Dictionary = DB.SKILLS[sk[i]]
		_line("[%s] %s  — MP %d · 재사용 %.1f초\n     %s" % [keys[i], s2["name"], s2["mp"], s2["cd"], s2["desc"]], 14)
	_msg_line()
	_close_btn()


func _advance(jid: String) -> void:
	GameState.advance(jid)
	if player != null and is_instance_valid(player):
		player.refresh_stats(true)
	GameState.save_game()
	msg = "새로운 힘이 깨어난다… %s(으)로 전직했다!" % DB.JOBS[jid]["name"]
	action.emit("advanced")
	_rebuild.call_deferred()


# --------------------------------------------------------------- 여관 ----
func _build_inn() -> void:
	_title("여관 '검은 등불'")
	if view == "stats":
		_stats_view()
		_add("뒤로", "back", _set_view.bind(""))
		return
	if view == "help":
		_line(UIKit.controls_text(), 15)
		_add("뒤로", "back", _set_view.bind(""))
		return
	_line("벽난로 불빛 아래 따뜻한 수프 냄새가 난다. 이곳에서 여정을 기록할 수 있다.", 15, UIKit.DIM)
	_add("휴식하고 기록하기 (저장)", "save", _save)
	_add("캐릭터 정보", "stats", _set_view.bind("stats"))
	_add("조작법", "help", _set_view.bind("help"))
	_add("타이틀로 돌아가기", "title", _emit.bind("title"))
	_msg_line()
	_close_btn()


func _stats_view() -> void:
	var s := GameState.get_stats()
	var total := 0
	for st in DB.STAGES:
		total += (st["routes"] as Dictionary).size()
	_line("%s  Lv.%d   (EXP %d / %d)" % [GameState.class_title(), GameState.level, GameState.xp, GameState.xp_to_next()], 17, UIKit.GOLD)
	_line("최대 HP %d    최대 MP %d    MP 재생 %.1f/초" % [int(s["hp"]), int(s["mp"]), s["mp_regen"]], 15)
	_line("공격력 %d    방어력 %d    이동속도 %d    치명타 %d%%" % [int(s["atk"]), int(s["def"]), int(s["speed"]), int(float(s["crit"]) * 100.0)], 15)
	_line("무기 +%d    방어구 +%d    잡기 위력 x%.1f" % [GameState.weapon_lv, GameState.armor_lv, s["grab"]], 15)
	_line("클리어한 루트 %d / %d    미감정 보물 %d개    골드 %d G" % [GameState.cleared.size(), total, GameState.treasures, GameState.gold], 15)
	if GameState.job_id != "":
		_line("패시브  " + str(DB.JOBS[GameState.job_id]["passive_desc"]), 14, UIKit.GREEN)


func _set_view(v: String) -> void:
	view = v
	_rebuild.call_deferred()


func _save() -> void:
	GameState.save_game()
	msg = "여정이 기록되었다."
	_rebuild.call_deferred()


func _emit(id: String) -> void:
	action.emit(id)


# ------------------------------------------------------- 일시정지 등 ----
func _build_pause() -> void:
	_title("일시 정지")
	if view == "help":
		_line(UIKit.controls_text(), 15)
		_add("뒤로", "back", _set_view.bind(""))
		return
	_add("계속하기", "resume", close)
	_add("조작법", "help", _set_view.bind("help"))
	_add("출정 포기 — 마을로 귀환 (획득 골드 절반·보물 상실)", "abandon", _emit.bind("abandon"))


func _build_town_menu() -> void:
	_title("메뉴")
	if view == "help":
		_line(UIKit.controls_text(), 15)
		_add("뒤로", "back", _set_view.bind(""))
		return
	_add("계속하기", "resume", close)
	_add("저장하기", "save", _save)
	_add("조작법", "help", _set_view.bind("help"))
	_add("타이틀로 돌아가기", "title", _emit.bind("title"))
	_msg_line()


func _build_help() -> void:
	_title("조작법")
	_line(UIKit.controls_text(), 15)
	_close_btn()


func _build_dialog() -> void:
	_title(str(data.get("title", "")))
	for l in data.get("lines", []):
		_line(str(l), 16)
	box.add_child(HSeparator.new())
	for b in data.get("buttons", []):
		_add(str(b[0]), str(b[1]), _emit.bind(str(b[1])), b.size() > 2 and bool(b[2]))
