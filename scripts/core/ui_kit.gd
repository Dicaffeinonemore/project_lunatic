class_name UIKit
extends RefCounted
## 간소화된 다크 판타지 UI 스타일 도우미.

const GOLD := Color(0.86, 0.68, 0.38)
const TEXT := Color(0.9, 0.86, 0.78)
const DIM := Color(0.6, 0.56, 0.52)
const RED := Color(0.9, 0.3, 0.28)
const GREEN := Color(0.5, 0.85, 0.5)


static func make_theme(f: Font) -> Theme:
	var th := Theme.new()
	th.default_font = f
	th.default_font_size = 17
	th.set_stylebox("normal", "Button", _sb(Color(0.12, 0.09, 0.11, 0.95), Color(0.34, 0.27, 0.21), 1))
	th.set_stylebox("hover", "Button", _sb(Color(0.22, 0.12, 0.12, 0.98), GOLD, 1))
	th.set_stylebox("pressed", "Button", _sb(Color(0.32, 0.14, 0.12, 1.0), GOLD, 2))
	th.set_stylebox("focus", "Button", _sb(Color(0.0, 0.0, 0.0, 0.0), GOLD, 2))
	th.set_stylebox("disabled", "Button", _sb(Color(0.07, 0.06, 0.07, 0.85), Color(0.2, 0.18, 0.16), 1))
	th.set_color("font_color", "Button", TEXT)
	th.set_color("font_hover_color", "Button", Color(1.0, 0.92, 0.74))
	th.set_color("font_focus_color", "Button", Color(1.0, 0.92, 0.74))
	th.set_color("font_pressed_color", "Button", Color(1.0, 0.95, 0.8))
	th.set_color("font_disabled_color", "Button", Color(0.42, 0.39, 0.37))
	th.set_color("font_color", "Label", TEXT)
	var panel := _sb(Color(0.045, 0.032, 0.055, 0.95), Color(0.52, 0.39, 0.24, 0.9), 1)
	panel.set_content_margin_all(20)
	th.set_stylebox("panel", "PanelContainer", panel)
	var sep := StyleBoxLine.new()
	sep.color = Color(0.52, 0.39, 0.24, 0.5)
	sep.thickness = 1
	th.set_stylebox("separator", "HSeparator", sep)
	return th


static func _sb(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(3)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


static func label(text: String, fsize: int = 17, col: Color = TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, cb: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = text
	if min_w > 0.0:
		b.custom_minimum_size = Vector2(min_w, 0)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(cb)
	return b


static func first_button(n: Node) -> Button:
	for c in n.get_children():
		if c is Button and not c.disabled and c.visible:
			return c
		var r := first_button(c)
		if r != null:
			return r
	return null


static func find_meta_button(n: Node, key: String) -> Button:
	for c in n.get_children():
		if c is Button and c.has_meta("key") and str(c.get_meta("key")) == key and not c.disabled:
			return c
		var r := find_meta_button(c, key)
		if r != null:
			return r
	return null


static func controls_text() -> String:
	return "\n".join(PackedStringArray([
		"이동 — W A S D / 방향키",
		"기본 공격 · 콤보 — J",
		"점프 — K / Space   (공중에서 J: 공중 공격)",
		"띄우기(에어본) — H   적을 띄우며 함께 솟구친다",
		"잡기 — L   (잡은 상태: J 연타 / L 던지기 / 방향+L 그 방향으로)",
		"대시·회피 — Shift   (대시 중 J: 대시 공격)",
		"스킬 1 · 2 · 3 — U · I · O   (MP 소모, 3번은 2차 전직 후)",
		"퀵슬롯 선택 — Q / E      사용 — R",
		"상호작용 — F      메뉴 — Esc      조작법 — F1",
	]))
