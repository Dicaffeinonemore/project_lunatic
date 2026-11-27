extends Control
## 대륙 지도: 스테이지와 루트(A/B)를 골라 출정한다.

var params: Dictionary = {}
var t := 0.0
var cards: Array = []


func _ready() -> void:
	theme = GameState.ui_theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 14)
	add_child(root)
	var top := MarginContainer.new()
	top.add_theme_constant_override("margin_top", 34)
	root.add_child(top)
	var title := UIKit.label("대륙 지도 — 출정할 땅을 고르라", 28, UIKit.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(title)
	var sub := UIKit.label("루트 B는 같은 스테이지의 루트 A를 정복하면 열린다. 루트마다 다른 보스가 기다린다.", 14, UIKit.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(sub)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer)
	var cc := CenterContainer.new()
	root.add_child(cc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 60)
	cc.add_child(row)
	for i in DB.STAGES.size():
		row.add_child(_card(i))
	var spacer2 := Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(spacer2)
	var bottom := CenterContainer.new()
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_bottom", 40)
	bm.add_child(bottom)
	root.add_child(bm)
	bottom.add_child(UIKit.button("◀ 마을로 돌아가기 (Esc)", _back, 280))
	var first := UIKit.first_button(row)
	if first != null:
		first.grab_focus.call_deferred()


func _card(i: int) -> Control:
	var st: Dictionary = DB.STAGES[i]
	var unlocked := GameState.stage_unlocked(i)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(300, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	var nm := UIKit.label("제%d장  %s" % [i + 1, st["name"]] if unlocked else "제%d장  ???" % (i + 1), 20, UIKit.GOLD if unlocked else UIKit.DIM)
	v.add_child(nm)
	var desc := UIKit.label(str(st["desc"]) if unlocked else "이전 장을 정복하면 길이 열린다.", 13, UIKit.DIM, true)
	desc.custom_minimum_size = Vector2(260, 0)
	v.add_child(desc)
	v.add_child(HSeparator.new())
	for r in ["A", "B"]:
		var rd: Dictionary = st["routes"][r]
		var ok := GameState.route_unlocked(i, r)
		var done := GameState.is_cleared(i, r)
		var label := ""
		if ok:
			label = "루트 %s — %s%s" % [r, rd["name"], "  ✔" if done else ""]
		else:
			label = "루트 %s — 잠김" % r
		var b := UIKit.button(label, _go.bind(i, r))
		b.disabled = not ok
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(b)
		if ok:
			v.add_child(UIKit.label("   보스: %s" % DB.ENEMIES[rd["boss"]]["name"], 12, UIKit.DIM))
	cards.append(pc)
	return pc


func _go(i: int, r: String) -> void:
	GameState.chain = 0
	GameState.carry_hp = -1.0
	GameState.carry_mp = -1.0
	GameState.goto("stage", {"stage": i, "route": r})


func _back() -> void:
	GameState.goto("town")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_back()


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var vs := size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.09, 0.065, 0.055))
	for i in 40:
		var h := Backdrop.hsh(i)
		var p := Vector2(h * vs.x, Backdrop.hsh(i * 7) * vs.y)
		draw_circle(p, 30.0 + Backdrop.hsh(i * 3) * 90.0, Color(0.04, 0.025, 0.02, 0.25))
	# 산맥 낙서
	for i in 14:
		var x := float(i) * vs.x / 13.0
		var y := vs.y * (0.2 + 0.08 * sin(float(i)))
		draw_polyline(PackedVector2Array([Vector2(x - 26, y + 18), Vector2(x, y - 14), Vector2(x + 26, y + 18)]), Color(0.3, 0.22, 0.16, 0.5), 2.0)
	# 카드 사이 길
	if cards.size() >= 2:
		var pts := PackedVector2Array()
		pts.append(Vector2(40, vs.y * 0.5))
		for c in cards:
			var r: Rect2 = c.get_global_rect()
			pts.append(r.get_center())
		pts.append(Vector2(vs.x - 40, vs.y * 0.5))
		for k in pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			var n := int(a.distance_to(b) / 18.0)
			for s in n:
				if s % 2 == 0:
					draw_line(a.lerp(b, float(s) / float(n)), a.lerp(b, float(s + 1) / float(n)), Color(0.55, 0.2, 0.15, 0.7), 3.0)
	# 붉은 달
	var mp := Vector2(vs.x - 120, 110)
	for i in 5:
		draw_circle(mp, 40.0 + float(i) * 16.0, Color(0.9, 0.2, 0.15, 0.04))
	draw_circle(mp, 40.0, Color(0.75, 0.16, 0.12))
	# 비네트
	var c0 := Color(0, 0, 0, 0)
	var c1 := Color(0, 0, 0, 0.7)
	var e := 180.0
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(e, 0), Vector2(e, vs.y), Vector2(0, vs.y)]), PackedColorArray([c1, c0, c0, c1]))
	draw_polygon(PackedVector2Array([Vector2(vs.x - e, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y), Vector2(vs.x - e, vs.y)]), PackedColorArray([c0, c1, c1, c0]))
