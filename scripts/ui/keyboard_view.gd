class_name KeyboardView
extends Control
## 키보드 그림: 묶인 키를 동작 종류 색으로 칠하고 동작 이름을 적는다. 보조 키는 점선 테두리.
## focus에 없는 키는 흐리게, 누른 키(lit)는 금색으로 밝힌다. 키를 누르면(클릭) key_chosen을 보낸다.
## 구 프로젝트(legacy-final) godot/phase12/presentation/keyboard_view.gd를 옮겼다.

signal key_chosen(key: int)

const KB_W := 15.75
const KB_H := 5.0
const COLORS := {"move": Color("3a74d8"), "jump": Color("2f9e5b"), "attack": Color("c8323c"), "dash": Color("1d9fa6"),
	"special": Color("d9a514"), "magic": Color("8352d8"), "skill": Color("d9661c"), "system": Color("5d5668")}

var keys: Array = []        ## [키, 글자, x, y, 폭] (단위: 키 한 칸)
var hero := "barel"
var focus: Array = []       ## 밝게 둘 동작. use_focus가 false면 모두 밝다
var use_focus := false
var lit := {}               ## 동작 → true (누른 동작)
var lit_keys := {}          ## 키 → true (실제로 누르고 있는 키)
var font: Font


func _init() -> void:
	keys.append([KEY_ESCAPE, "ESC", 0.0, 0.0, 1.0])
	for i in 10:
		keys.append([KEY_1 + i if i < 9 else KEY_0, "1234567890"[i], 1.1 + i, 0.0, 1.0])
	keys.append([KEY_TAB, "TAB", 0.0, 1.0, 1.5])
	for i in 10:
		keys.append([OS.find_keycode_from_string("QWERTYUIOP"[i]), "QWERTYUIOP"[i], 1.5 + i, 1.0, 1.0])
	keys.append([KEY_CAPSLOCK, "CAPS", 0.0, 2.0, 1.75])
	for i in 9:
		keys.append([OS.find_keycode_from_string("ASDFGHJKL"[i]), "ASDFGHJKL"[i], 1.75 + i, 2.0, 1.0])
	keys.append([KEY_ENTER, "ENTER", 10.75, 2.0, 1.75])
	keys.append([KEY_SHIFT, "SHIFT", 0.0, 3.0, 2.25])
	for i in 7:
		keys.append([OS.find_keycode_from_string("ZXCVBNM"[i]), "ZXCVBNM"[i], 2.25 + i, 3.0, 1.0])
	keys.append([-KEY_SHIFT, "SHIFT", 9.25, 3.0, 2.5])   # 오른쪽 Shift: 왼쪽과 같은 키로 친다
	keys.append([KEY_CTRL, "CTRL", 0.0, 4.0, 1.5])
	keys.append([KEY_SPACE, "SPACE", 3.0, 4.0, 6.0])
	keys.append([-KEY_CTRL, "CTRL", 9.75, 4.0, 1.5])
	keys.append([KEY_UP, "↑", 13.75, 3.0, 1.0])
	keys.append([KEY_LEFT, "←", 12.75, 4.0, 1.0])
	keys.append([KEY_DOWN, "↓", 13.75, 4.0, 1.0])
	keys.append([KEY_RIGHT, "→", 14.75, 4.0, 1.0])
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	font = GameState.make_font(700)
	resized.connect(update_minimum_size)
	Controls.changed.connect(queue_redraw)


func show_keys(focus_actions: Array, lit_actions: Array = []) -> void:
	focus = focus_actions
	use_focus = not focus_actions.is_empty()
	lit.clear()
	for a in lit_actions:
		lit[str(a)] = true
	queue_redraw()


func _get_minimum_size() -> Vector2:
	return Vector2(0, size.x * KB_H / KB_W)


func key_rect(k: Array) -> Rect2:
	var unit := size.x / KB_W
	return Rect2(float(k[2]) * unit, float(k[3]) * unit, (float(k[4]) - 0.12) * unit, 0.88 * unit)


static func _code(k: Array) -> int:
	return absi(int(k[0]))


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT or not click.pressed:
		return
	for k in keys:
		if key_rect(k).has_point(click.position):
			key_chosen.emit(_code(k))
			accept_event()
			return


func _draw() -> void:
	var cqi := size.x / 100.0
	var cap := StyleBoxFlat.new()
	cap.set_corner_radius_all(maxi(2, roundi(0.9 * cqi)))
	for k in keys:
		var code := _code(k)
		var action: String = Controls.bindings.find_key(code) if Controls.bindings.values().has(code) else ""
		var alias: String = Controls.alias_of(code) if action == "" else ""
		if action == "":
			action = alias
		var system := Controls.SYSTEM.has(code)
		var kind: String = str(Controls.KIND[action]) if action != "" else ("system" if system else "")
		var text: String = Controls.short_name(action, hero) if action != "" else (str(Controls.SYSTEM[code]) if system else "")
		var dim := use_focus and not (action != "" and focus.has(action))
		var on := (action != "" and lit.has(action)) or lit_keys.has(code)
		var r := key_rect(k)
		if on:
			r.position.y += 0.4 * cqi
		var kc: Color = COLORS.get(kind, Color("4a4256"))
		var bg := Color("1b1722")
		var border := Color("4a4256")
		var fg := Color("8f8699")
		var act_color := Color.WHITE
		if kind != "":
			bg = kc.lerp(Color("120e16"), 0.45)
			border = kc
			fg = Color("f1ecf4")
		if on:
			bg = Color("ffd23f")
			fg = Color("222211")
			act_color = fg
		var alpha := 0.28 if dim else 1.0
		var bottom := (0.2 if on else 0.6) * cqi
		cap.bg_color = Color(bg, alpha)
		cap.border_color = Color(border, alpha)
		cap.set_border_width_all(1)
		cap.border_width_bottom = maxi(1, roundi(bottom))
		draw_style_box(cap, r)
		if alias != "" and not on:
			draw_rect(r, Color("1b1722"))
			var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
			for e in 4:
				draw_dashed_line(corners[e], corners[(e + 1) % 4], Color(kc, alpha), 1.0, 3.0)
		var cap_size := maxi(7, roundi(1.5 * cqi))
		draw_string(font, r.position + Vector2(0.6 * cqi + 1, cap_size + 0.5 * cqi), str(k[1]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, cap_size, Color(fg, alpha))
		if text == "":
			continue
		# 한 줄에 들어가게 글자를 조금까지 줄이고, 그래도 넘치면 띄어쓰기에서 나눈다
		var full := maxi(6, roundi(1.35 * cqi))
		var act_size := full
		var lines := PackedStringArray([text])
		while act_size > maxi(6, roundi(full * 0.75)) and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, act_size).x > r.size.x - 4:
			act_size -= 1
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, act_size).x > r.size.x - 4 and text.contains(" "):
			act_size = full
			lines = text.split(" ")
		var y := r.end.y - bottom - 2 - float(lines.size() - 1) * (act_size + 1)
		for line in lines:
			draw_string(font, Vector2(r.position.x, y), line, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, act_size,
				Color(act_color if kind != "" else fg, alpha))
			y += act_size + 1
