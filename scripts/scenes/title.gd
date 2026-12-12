extends Control
## 타이틀 화면.

var params: Dictionary = {}
var t := 0.0


func _ready() -> void:
	theme = GameState.ui_theme
	Audio.music("stage_2")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	v.offset_left = -150.0
	v.offset_right = 150.0
	v.offset_top = -380.0
	v.offset_bottom = -120.0
	add_child(v)
	v.add_child(UIKit.button("프롤로그", _prologue, 300))
	v.add_child(UIKit.button("조작 안내", func() -> void: GameState.goto("tutorial"), 300))
	v.add_child(UIKit.button("설정", func() -> void: GameState.goto("settings"), 300))
	v.add_child(UIKit.button("새로운 여정 (프로토타입)", _new_game, 300))
	var cont := UIKit.button("이어하기", _continue, 300)
	cont.disabled = not GameState.has_save()
	v.add_child(cont)
	v.add_child(UIKit.button("종료", _quit, 300))
	var first := UIKit.first_button(v)
	if GameState.has_save():
		first = cont
	if first != null:
		first.grab_focus.call_deferred()


func _prologue() -> void:
	Audio.sfx("click")
	GameState.goto("prologue")


func _new_game() -> void:
	GameState.goto("class_select")


func _continue() -> void:
	if GameState.load_game():
		GameState.goto("town")


func _quit() -> void:
	Audio.quit_game()


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var vs := size
	var f: Font = GameState.font
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y), Vector2(0, vs.y)]),
		PackedColorArray([Color(0.03, 0.01, 0.04), Color(0.03, 0.01, 0.04), Color(0.25, 0.05, 0.08), Color(0.25, 0.05, 0.08)]))
	var mp := Vector2(vs.x * 0.5, vs.y * 0.36)
	for i in range(9, 0, -1):
		draw_circle(mp, 120.0 + float(i) * 26.0, Color(0.9, 0.15, 0.12, 0.03))
	draw_circle(mp, 120.0, Color(0.82, 0.16, 0.13))
	draw_circle(mp + Vector2(30, -14), 106.0, Color(0.7, 0.12, 0.1, 0.6))
	for i in 5:
		var cx := fposmod(t * (14.0 + float(i) * 5.0) + float(i) * 300.0, vs.x + 600.0) - 300.0
		draw_colored_polygon(Fig.ellipse(Vector2(cx, mp.y + 50.0 + float(i) * 26.0), 220.0, 10.0, 14), Color(0.05, 0.01, 0.04, 0.7))
	# 성 실루엣
	var g := vs.y * 0.78
	var sil := Color(0.02, 0.005, 0.015)
	draw_rect(Rect2(0, g, vs.x, vs.y - g), sil)
	var towers := [[0.18, 160.0, 46.0], [0.27, 240.0, 60.0], [0.36, 150.0, 40.0], [0.62, 200.0, 54.0], [0.72, 300.0, 70.0], [0.83, 170.0, 44.0]]
	for tw in towers:
		var x: float = vs.x * float(tw[0])
		var h: float = tw[1]
		var w: float = tw[2]
		draw_rect(Rect2(x - w * 0.5, g - h, w, h), sil)
		draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.65, g - h), Vector2(x + w * 0.65, g - h), Vector2(x, g - h - 80.0)]), sil)
		draw_rect(Rect2(x - 3, g - h + 40, 6, 10), Color(1.0, 0.55, 0.25, 0.5 + 0.3 * sin(t * 2.0 + x)))
	draw_rect(Rect2(vs.x * 0.15, g - 70, vs.x * 0.7, 70), sil)
	# 제목
	var ty := vs.y * 0.2
	draw_string_outline(f, Vector2(0, ty), "LUNATIC NIGHTS", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 78, 12, Color(0, 0, 0, 0.8))
	draw_string(f, Vector2(0, ty), "LUNATIC NIGHTS", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 78, Color(0.95, 0.85, 0.7))
	draw_string(f, Vector2(0, ty + 42), "광 월 의  밤", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 24, Color(0.85, 0.3, 0.28))
	draw_string(f, Vector2(0, vs.y - 24), "방향키/WASD · Enter/J 선택", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 13, Color(0.7, 0.6, 0.55, 0.6))
