extends Control
## 직업 선택: 전사 / 궁수 / 철퇴수(그래플러형 탱커) / 마법사.

var params: Dictionary = {}
const ORDER := ["warrior", "archer", "bruiser", "mage"]


class Preview:
	extends Control
	var cid := "warrior"
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var c: Dictionary = DB.CLASSES[cid]
		var base := Vector2(size.x * 0.5, size.y - 14.0)
		draw_set_transform(base, 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, 40.0, Color(0, 0, 0, 0.5))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var swing := fposmod(t, 2.4)
		var arm := 0.75 + sin(t * 2.0) * 0.06
		if swing < 0.35:
			arm = lerpf(-1.9, 1.1, swing / 0.35)
		Fig.humanoid(self, {"pos": base, "scale": 1.35, "facing": 1.0, "body": c["color"], "trim": c["trim"], "cape": c["cape"],
			"skin": Color(0.86, 0.72, 0.6), "head": c["head"], "weapon": c["weapon"], "bulk": c["bulk"], "arm": arm,
			"walk": t * 3.0, "amp": 0.0, "lean": 0.1})


func _ready() -> void:
	theme = GameState.ui_theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.025, 0.045)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 16)
	add_child(root)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 26)
	root.add_child(m)
	var title := UIKit.label("직업 선택", 30, UIKit.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m.add_child(title)
	var cc := CenterContainer.new()
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	cc.add_child(row)
	for cid in ORDER:
		row.add_child(_card(cid))
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_bottom", 26)
	var bc := CenterContainer.new()
	bm.add_child(bc)
	root.add_child(bm)
	bc.add_child(UIKit.button("◀ 타이틀로 (Esc)", _back, 220))
	var first := UIKit.first_button(row)
	if first != null:
		first.grab_focus.call_deferred()


func _card(cid: String) -> Control:
	var c: Dictionary = DB.CLASSES[cid]
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(270, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var pv := Preview.new()
	pv.cid = cid
	pv.custom_minimum_size = Vector2(230, 170)
	v.add_child(pv)
	var nm := UIKit.label(str(c["name"]), 22, UIKit.GOLD)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var d := UIKit.label(str(c["desc"]), 13, UIKit.TEXT, true)
	d.custom_minimum_size = Vector2(230, 72)
	v.add_child(d)
	v.add_child(UIKit.label("HP %d · MP %d · 공격 %d · 방어 %d" % [c["hp"], c["mp"], c["atk"], c["def"]], 13, UIKit.DIM))
	var sk: Array = c["skills"]
	v.add_child(UIKit.label("스킬  %s · %s" % [DB.SKILLS[sk[0]]["name"], DB.SKILLS[sk[1]]["name"]], 13, UIKit.DIM))
	var jobs: Array = c["jobs"]
	v.add_child(UIKit.label("2차 전직  %s / %s" % [DB.JOBS[jobs[0]]["name"], DB.JOBS[jobs[1]]["name"]], 13, UIKit.GREEN))
	v.add_child(UIKit.button("이 직업으로 시작", _pick.bind(cid)))
	return pc


func _pick(cid: String) -> void:
	GameState.new_game(cid)
	GameState.save_game()
	GameState.goto("town", {"intro": true})


func _back() -> void:
	GameState.goto("title")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_back()
