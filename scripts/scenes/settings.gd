extends Control
## 설정 화면: 소리(음악·효과음 크기, 음소거)와 키 설정.
## 키 설정은 구 프로젝트(legacy-final) godot/phase4/key_settings.gd를 옮겼다:
## 배치 프리셋 3개(1 PC 액션 WASD · 2 오락실 아케이드 · 3 사용자 설정), 키보드 그림, 동작별 키 버튼.
## 사용자 설정에서 동작 버튼을 누른 뒤 새 키를 누르거나 키보드 그림의 키를 클릭하면 바뀐다.
## 다른 동작이 쓰던 키면 두 동작의 키를 서로 바꾼다. ESC는 변경 취소, 변경할 키가 없을 때는 돌아가기.
##
## params: back = 돌아갈 화면 (기본 title)

var params: Dictionary = {}

var hero := "barel"
var capture := ""
var keyboard: KeyboardView
var description: Label
var status: Label
var copies: HBoxContainer
var tabs := {}
var hero_tabs := {}
var assignments := {}
var names := {}
var music_slider: HSlider
var sfx_slider: HSlider
var mute_check: CheckBox


func _ready() -> void:
	theme = GameState.ui_theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.025, 0.045)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, 28 if side in ["left", "right"] else 20)
	add_child(root)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	root.add_child(page)

	var head := HBoxContainer.new()
	page.add_child(head)
	head.add_child(UIKit.label("설정", 28, UIKit.GOLD))
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(UIKit.button("조작 안내 보기", _open_tutorial))
	var back := UIKit.button("돌아가기 (ESC)", _back)
	back.set_meta("key", "back")
	head.add_child(back)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	cols.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 540
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)

	_build_sound(left)
	left.add_child(HSeparator.new())
	_build_presets(left)
	_build_grid(left)
	_build_keyboard(right)
	refresh()
	UIKit.first_button(self).grab_focus.call_deferred()


# ------------------------------------------------------------ 소리 ----
func _build_sound(box: VBoxContainer) -> void:
	box.add_child(UIKit.label("소리", 19, UIKit.GOLD))
	music_slider = _slider(box, "음악", Audio.music_volume, func(v: float) -> void:
		Audio.set_music_volume(v)
		Audio.save_settings())
	sfx_slider = _slider(box, "효과음", Audio.sfx_volume, func(v: float) -> void:
		Audio.set_sfx_volume(v)
		Audio.save_settings()
		Audio.sfx("swordHit"))
	mute_check = CheckBox.new()
	mute_check.text = "소리 끄기 (게임 중 M 키)"
	mute_check.button_pressed = Audio.muted
	mute_check.toggled.connect(func(on: bool) -> void: Audio.set_muted(on))
	box.add_child(mute_check)


func _slider(box: VBoxContainer, title: String, value: float, cb: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var l := UIKit.label(title, 16)
	l.custom_minimum_size.x = 70
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(s)
	var pct := UIKit.label("%d%%" % roundi(value * 100.0), 15, UIKit.DIM)
	pct.custom_minimum_size.x = 48
	row.add_child(pct)
	s.value_changed.connect(func(v: float) -> void:
		pct.text = "%d%%" % roundi(v * 100.0)
		cb.call(v))
	return s


# ------------------------------------------------------------ 키 ----
func _build_presets(box: VBoxContainer) -> void:
	box.add_child(UIKit.label("키 설정", 19, UIKit.GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for id in Controls.PRESET_ORDER:
		var b := Button.new()
		b.toggle_mode = true
		b.text = Controls.PRESET_NAME[id]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 58
		b.add_theme_font_size_override("font_size", 14)
		var on := _selected_style()
		on.content_margin_bottom = 20
		var off: StyleBoxFlat = on.duplicate()
		off.bg_color = Color("1a1322")
		off.border_color = Color("5a4a62")
		off.set_border_width_all(1)
		b.add_theme_stylebox_override("normal", off)
		b.add_theme_stylebox_override("hover", off)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		var sub := UIKit.label(Controls.PRESET_SUB[id], 11, Color("b5a6bc"))
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(sub)
		sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		sub.offset_top = -22
		sub.offset_left = 10
		if id == Controls.DEFAULT_PRESET:
			var badge := UIKit.label("추천", 11, Color("221c16"))
			var gold := StyleBoxFlat.new()
			gold.bg_color = Color("ffd23f")
			gold.content_margin_left = 5
			gold.content_margin_right = 5
			badge.add_theme_stylebox_override("normal", gold)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(badge)
			badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			badge.offset_left = -38
			badge.offset_right = -4
		b.pressed.connect(_choose_preset.bind(id))
		row.add_child(b)
		tabs[id] = b


func _build_grid(box: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	for action in Controls.ACTIONS:
		var pair := HBoxContainer.new()
		pair.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(pair)
		var stripe := ColorRect.new()
		stripe.custom_minimum_size.x = 4
		stripe.color = KeyboardView.COLORS[Controls.KIND[action]]
		pair.add_child(stripe)
		var l := UIKit.label("", 14)
		l.clip_text = true
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pair.add_child(l)
		names[action] = l
		var b := Button.new()
		b.custom_minimum_size = Vector2(84, 30)
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_stylebox_override("pressed", _selected_style())
		b.pressed.connect(_start_capture.bind(action))
		pair.add_child(b)
		assignments[action] = b
		for c: Control in [pair, b]:
			c.mouse_entered.connect(_hover.bind(action))
			c.mouse_exited.connect(_hover.bind(""))
	status = UIKit.label("", 14, UIKit.GOLD, true)
	box.add_child(status)


func _build_keyboard(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	row.add_child(UIKit.label("기술 이름 보기:", 14, UIKit.DIM))
	for id in ["barel", "viesa"]:
		var b := UIKit.button(FighterKit.get_kit(id)["name"], _choose_hero.bind(id), 84)
		b.toggle_mode = true
		b.add_theme_stylebox_override("pressed", _selected_style())
		row.add_child(b)
		hero_tabs[id] = b
	keyboard = KeyboardView.new()
	keyboard.mouse_filter = Control.MOUSE_FILTER_PASS
	keyboard.size_flags_horizontal = SIZE_EXPAND_FILL
	keyboard.key_chosen.connect(_assign)
	box.add_child(keyboard)
	description = UIKit.label("", 13, UIKit.TEXT, true)
	description.custom_minimum_size.y = 38
	box.add_child(description)
	copies = HBoxContainer.new()
	copies.add_theme_constant_override("separation", 8)
	box.add_child(copies)
	copies.add_child(UIKit.label("복사해서 시작:", 14, UIKit.DIM))
	for id in ["wasd", "arcade"]:
		var c := UIKit.button(Controls.PRESET_NAME[id], _copy_preset.bind(id))
		c.add_theme_font_size_override("font_size", 14)
		copies.add_child(c)
	var legend := HFlowContainer.new()
	legend.add_theme_constant_override("h_separation", 10)
	box.add_child(legend)
	for kind in ["move", "attack", "jump", "dash", "special", "magic", "skill", "alias"]:
		var item := UIKit.label(("◇ " if kind == "alias" else "■ ") + Controls.KIND_NAMES[kind], 13,
			KeyboardView.COLORS.get(kind, Color("cfc4d6")))
		legend.add_child(item)
	box.add_child(HSeparator.new())
	box.add_child(UIKit.label("게임패드 (고정 배치)", 16, UIKit.GOLD))
	var pad := []
	for a in ["attack", "jump", "dash", "skill_1", "special", "magic"]:
		pad.append("%s %s" % [Controls.pad_name(a), Controls.NAMES[a] if a != "skill_1" else "기술 1"])
	box.add_child(UIKit.label("왼쪽 스틱·십자키 이동 · " + " · ".join(pad) + " · Start 일시 정지", 13, UIKit.TEXT, true))
	box.add_child(UIKit.label("같은 방향을 빠르게 두 번 누르면 달립니다. 공격·점프 등은 동작이 끝나기 0.22초 전부터 미리 눌러 둘 수 있습니다.",
		13, UIKit.DIM, true))


func _selected_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("3a2a14")
	s.border_color = Color("ffd23f")
	s.set_border_width_all(2)
	s.set_corner_radius_all(5)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func refresh() -> void:
	var custom: bool = Controls.preset == "custom"
	for id in tabs:
		tabs[id].set_pressed_no_signal(Controls.preset == id)
	for id in hero_tabs:
		hero_tabs[id].set_pressed_no_signal(hero == id)
	description.text = Controls.PRESET_DESC[Controls.preset]
	copies.visible = custom
	for action in assignments:
		var b: Button = assignments[action]
		b.text = Controls.action_key_name(action)
		b.disabled = not custom
		b.set_pressed_no_signal(action == capture)
		names[action].text = Controls.action_name(action, hero)
		b.tooltip_text = names[action].text
	keyboard.hero = hero
	_hover("")


func _hover(action: String) -> void:
	var h := capture if capture != "" else action
	keyboard.show_keys([h] if h != "" else [])


func _choose_hero(id: String) -> void:
	hero = id
	Audio.sfx("click")
	refresh()


func _choose_preset(id: String) -> void:
	Controls.use_preset(id)
	_finish("")


func _copy_preset(id: String) -> void:
	Controls.copy_preset(id)
	_finish("%s 배치를 복사했습니다." % Controls.PRESET_NAME[id])


func _start_capture(action: String) -> void:
	capture = action
	status.text = "%s · 새 키를 누르거나 키보드 그림에서 고르세요 (ESC 취소)" % Controls.action_name(action, hero)
	refresh()


func _assign(key: int) -> void:
	if capture == "":
		return
	var other = Controls.bindings.find_key(key)
	var previous := Controls.key_of(capture)
	if not Controls.bind(capture, key):
		status.text = "영문·숫자·방향키·Space·Shift 키를 사용하세요. M은 소리 켜기/끄기에 사용됩니다."
		return
	var result := "저장했습니다."
	if other != null and other != capture:
		result = "키를 서로 바꿨습니다 · %s: %s · %s" % [Controls.action_name(other, hero), Controls.key_name(previous), result]
	_finish(result)


func _finish(result: String) -> void:
	capture = ""
	var err: Error = Controls.save_settings()
	Audio.sfx("click")
	status.text = result if err == OK else "설정을 저장하지 못했습니다: %s" % error_string(err)
	refresh()


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if capture != "":
		get_viewport().set_input_as_handled()
		if k.keycode == KEY_ESCAPE:
			capture = ""
			status.text = "변경을 취소했습니다."
			refresh()
		elif not (k.ctrl_pressed or k.alt_pressed or k.meta_pressed):
			_assign(k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode)
	elif k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_back()


func _back() -> void:
	GameState.goto(str(params.get("back", "title")))


func _open_tutorial() -> void:
	GameState.goto("tutorial", {"back": "settings"})
