extends Control
## 조작 안내 (튜토리얼): 영웅별로 기술을 한 단계씩 보여 준다.
## 구 프로젝트(legacy-final) godot/phase12/presentation/tutorial_screen.gd의 구성(단계 목록, 시연,
## 키보드 그림에 단계 키 표시, 직접 해보기)을 새 전투 코어의 지금 기술에 맞춰 다시 만들었다.
##
## - 연습장(TutorialArena)에서 시연(DemoController)이 단계 입력을 되풀이한다.
## - 게임 키나 패드를 누르면 바로 직접 조종으로 바뀐다. 5초 동안 입력이 없으면 시연으로 돌아간다.
## - 직접 해서 단계 동작을 해내면 목록에 ✓가 붙는다.
## 이동: 화면 버튼, PageUp/PageDown(또는 Tab) 단계, ESC 돌아가기. 패드 Back 돌아가기.
##
## params: back = 돌아갈 화면 (기본 title), hero = barel/viesa

const IDLE_BACK := 5.0

## 단계: title, desc, keys(키보드에 밝힐 동작), demo(DemoController 입력, length), check(직접 해냈는지)
const MOVE := ["move_left", "move_right", "move_up", "move_down"]
const STEPS := {
	"barel": [
		{"title": "이동", "keys": MOVE, "check": "moved",
			"desc": "좌우로 걷고 위/아래로 줄(깊이)을 바꿉니다. 적과 같은 줄에 서야 공격이 맞습니다.",
			"length": 3.4, "demo": [[0.2, "move", Vector2(1, 0)], [1.0, "move", Vector2(0, 1)], [1.5, "move", Vector2(-1, 0)],
				[2.3, "move", Vector2(0, -1)], [2.8, "move", Vector2.ZERO]]},
		{"title": "달리기", "keys": ["move_left", "move_right"], "check": "ran",
			"desc": "같은 방향 이동 키를 빠르게 두 번 누르면 달립니다. 대시가 끝날 때 방향을 누르고 있어도 달리기로 이어집니다.",
			"length": 3.0, "demo": [[0.2, "move", Vector2(1, 0)], [0.28, "move", Vector2.ZERO], [0.36, "run", 1], [0.36, "move", Vector2(1, 0)],
				[1.1, "move", Vector2.ZERO], [1.6, "move", Vector2(-1, 0)], [2.6, "move", Vector2.ZERO]]},
		{"title": "점프", "keys": ["jump"], "check": "jumped",
			"desc": "점프로 낮은 공격을 넘습니다. 이동 키를 누른 채 점프하면 앞으로 뜁니다.",
			"length": 3.0, "demo": [[0.3, "press", "jump"], [1.4, "move", Vector2(1, 0)], [1.45, "press", "jump"],
				[2.3, "move", Vector2(-1, 0)], [2.8, "move", Vector2.ZERO]]},
		{"title": "공격 3연타", "keys": ["attack"], "check": "combo3",
			"desc": "공격을 연타하면 3연 콤보. 3타는 적을 넘어뜨립니다. 공격이 끝나기 조금 전(0.22초)에 미리 눌러 두어도 이어집니다.",
			"length": 2.6, "demo": [[0.2, "move", Vector2(1, 0)], [0.55, "move", Vector2.ZERO], [0.6, "press", "attack"],
				[0.85, "press", "attack"], [1.1, "press", "attack"]]},
		{"title": "대시", "keys": ["dash"], "check": "dashed",
			"desc": "잠깐 무적이 되는 빠른 이동입니다. 서 있으면 바라보는 쪽, 이동 키를 누르면 그쪽으로 나갑니다.",
			"length": 2.6, "demo": [[0.3, "press", "dash"], [1.2, "move", Vector2(-1, 0)], [1.25, "press", "dash"], [1.6, "move", Vector2.ZERO]]},
		{"title": "공중 공격", "keys": ["jump", "attack"], "check": "air",
			"desc": "점프 중에 공격하면 공중 베기가 나갑니다.",
			"length": 2.4, "demo": [[0.2, "move", Vector2(1, 0)], [0.5, "move", Vector2.ZERO], [0.55, "press", "jump"], [0.8, "press", "attack"]]},
	],
	"viesa": [
		{"title": "이동", "keys": MOVE, "check": "moved",
			"desc": "좌우로 걷고 위/아래로 줄(깊이)을 바꿉니다. 차지 샷은 같은 줄의 적만 맞힙니다.",
			"length": 3.4, "demo": [[0.2, "move", Vector2(1, 0)], [1.0, "move", Vector2(0, 1)], [1.5, "move", Vector2(-1, 0)],
				[2.3, "move", Vector2(0, -1)], [2.8, "move", Vector2.ZERO]]},
		{"title": "달리기", "keys": ["move_left", "move_right"], "check": "ran",
			"desc": "같은 방향 이동 키를 빠르게 두 번 누르면 달립니다.",
			"length": 3.0, "demo": [[0.2, "move", Vector2(1, 0)], [0.28, "move", Vector2.ZERO], [0.36, "run", 1], [0.36, "move", Vector2(1, 0)],
				[1.1, "move", Vector2.ZERO], [1.6, "move", Vector2(-1, 0)], [2.6, "move", Vector2.ZERO]]},
		{"title": "점프", "keys": ["jump"], "check": "jumped",
			"desc": "점프로 낮은 공격을 넘습니다. 이동 키를 누른 채 점프하면 앞으로 뜁니다.",
			"length": 3.0, "demo": [[0.3, "press", "jump"], [1.4, "move", Vector2(1, 0)], [1.45, "press", "jump"],
				[2.3, "move", Vector2(-1, 0)], [2.8, "move", Vector2.ZERO]]},
		{"title": "근접 3연타", "keys": ["attack"], "check": "combo3",
			"desc": "주먹 두 번 → 팔 뻗기 → 돌려차기로 이어지는 근접 3연타. 3타는 적을 넘어뜨립니다. 미리 눌러 두어도 이어집니다.",
			"length": 2.8, "demo": [[0.2, "move", Vector2(1, 0)], [0.6, "move", Vector2.ZERO], [0.65, "press", "attack"],
				[1.0, "press", "attack"], [1.3, "press", "attack"]]},
		{"title": "대시", "keys": ["dash"], "check": "dashed",
			"desc": "잠깐 무적이 되는 빠른 이동입니다.",
			"length": 2.6, "demo": [[0.3, "press", "dash"], [1.2, "move", Vector2(-1, 0)], [1.25, "press", "dash"], [1.6, "move", Vector2.ZERO]]},
		{"title": "날아차기", "keys": ["jump", "attack"], "check": "air",
			"desc": "점프 중에 공격하면 회전 발차기가 나갑니다.",
			"length": 2.4, "demo": [[0.2, "move", Vector2(1, 0)], [0.55, "move", Vector2.ZERO], [0.6, "press", "jump"], [0.8, "press", "attack"]]},
		{"title": "차지 샷", "keys": ["skill_1"], "check": "charge",
			"desc": "활을 당겨 3단계를 모은 뒤 저절로 쏩니다. 같은 줄의 적을 모두 꿰뚫고 넘어뜨립니다. 모으는 중에 맞으면 끊깁니다.",
			"length": 3.4, "demo": [[0.2, "move", Vector2(-1, 0)], [0.7, "move", Vector2.ZERO], [0.75, "move", Vector2(1, 0)],
				[0.8, "move", Vector2.ZERO], [0.9, "press", "skill_1"]]},
		{"title": "필살기 흑월난사", "keys": ["special"], "check": "ult",
			"desc": "뛰어올라 앞쪽 땅에 화살을 퍼붓고 거대한 화살로 마무리합니다. 쓰는 동안 무적. (게임에서는 재사용 12초)",
			"length": 3.0, "demo": [[0.3, "press", "special"]]},
	],
}

var params: Dictionary = {}
var hero := "barel"
var index := 0
var mode := "demo"            ## demo, play
var idle := 0.0
var done := {}                ## "영웅:단계" → true

var arena: TutorialArena
var demo: DemoController
var player: LocalController
var keyboard: KeyboardView
var step_list: VBoxContainer
var title_label: Label
var desc_label: Label
var keys_label: Label
var mode_label: Label
var hero_tabs := {}
var _seen_air := false


func _ready() -> void:
	theme = GameState.ui_theme
	hero = str(params.get("hero", "barel"))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.035, 0.025, 0.045)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		root.add_theme_constant_override("margin_" + side, 24 if side in ["left", "right"] else 12)
	add_child(root)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	root.add_child(page)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	page.add_child(head)
	head.add_child(UIKit.label("조작 안내", 26, UIKit.GOLD))
	var gap := Control.new()
	gap.custom_minimum_size.x = 24
	head.add_child(gap)
	for id in ["barel", "viesa"]:
		var b := _button(FighterKit.get_kit(id)["name"], _choose_hero.bind(id))
		b.toggle_mode = true
		hero_tabs[id] = b
		head.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(_button("키 설정", _open_settings))
	head.add_child(_button("돌아가기 (ESC)", _back))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	page.add_child(body)
	step_list = VBoxContainer.new()
	step_list.custom_minimum_size.x = 210
	step_list.add_theme_constant_override("separation", 4)
	body.add_child(step_list)
	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 6)
	body.add_child(center)
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = TutorialArena.VIEW
	center.add_child(frame)
	var vp := SubViewport.new()
	vp.size = Vector2i(TutorialArena.VIEW)
	vp.handle_input_locally = false
	frame.add_child(vp)
	arena = TutorialArena.new()
	vp.add_child(arena)
	mode_label = UIKit.label("", 13, UIKit.DIM)
	center.add_child(mode_label)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	side.custom_minimum_size.x = 360
	side.add_theme_constant_override("separation", 8)
	body.add_child(side)
	title_label = UIKit.label("", 22, UIKit.GOLD)
	side.add_child(title_label)
	keys_label = UIKit.label("", 16, Color(1.0, 0.85, 0.45), true)
	side.add_child(keys_label)
	desc_label = UIKit.label("", 15, UIKit.TEXT, true)
	side.add_child(desc_label)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	side.add_child(nav)
	nav.add_child(_button("◀ 이전", func() -> void: _go(index - 1)))
	nav.add_child(_button("다음 ▶", func() -> void: _go(index + 1)))
	nav.add_child(_button("시연 다시 보기", _restart_demo))
	side.add_child(UIKit.label("PgUp·PgDn(Tab) 단계 이동 · ESC 돌아가기", 13, UIKit.DIM, true))

	var kb_row := CenterContainer.new()
	page.add_child(kb_row)
	keyboard = KeyboardView.new()
	keyboard.custom_minimum_size.x = 760
	kb_row.add_child(keyboard)
	_choose_hero(hero)


func _button(text: String, cb: Callable) -> Button:
	var b := UIKit.button(text, cb)
	# 게임 키(Space, 방향키 등)가 버튼을 누르지 않도록 마우스로만 고른다
	b.focus_mode = Control.FOCUS_NONE
	return b


func steps() -> Array:
	return STEPS[hero]


func _choose_hero(id: String) -> void:
	hero = id
	for h in hero_tabs:
		hero_tabs[h].set_pressed_no_signal(h == hero)
	keyboard.hero = hero
	index = 0
	_build_list()
	_go(0)


func _build_list() -> void:
	for c in step_list.get_children():
		c.queue_free()
	for i in steps().size():
		var b := _button("", func() -> void: _go(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.set_meta("step", i)
		step_list.add_child(b)
	_refresh_list()


func _refresh_list() -> void:
	for b in step_list.get_children():
		if b.is_queued_for_deletion():
			continue
		var i: int = b.get_meta("step")
		var ok: bool = done.has("%s:%d" % [hero, i])
		b.text = "%s %d. %s" % ["✓" if ok else "  ", i + 1, steps()[i]["title"]]
		b.set_pressed_no_signal(i == index)


func _go(i: int) -> void:
	index = posmod(i, steps().size())
	var s: Dictionary = steps()[index]
	title_label.text = "%d / %d  %s" % [index + 1, steps().size(), s["title"]]
	desc_label.text = s["desc"]
	var parts := []
	for a in s["keys"]:
		parts.append("%s %s" % [Controls.action_key_name(a), Controls.short_name(a, hero)])
	var pad := []
	for a in s["keys"]:
		if Controls.pad_name(a) != "":
			pad.append(Controls.pad_name(a))
	keys_label.text = "키: " + " · ".join(parts) + ("   패드: " + " · ".join(pad) if not pad.is_empty() else "")
	_refresh_list()
	_restart_demo()


func _restart_demo() -> void:
	var s: Dictionary = steps()[index]
	demo = DemoController.new(s["demo"], float(s["length"]))
	player = null
	mode = "demo"
	arena.set_hero(hero, demo)
	_update_mode_label()


func _start_play() -> void:
	var pads := Input.get_connected_joypads()
	player = LocalController.new(true, pads[0] if pads.size() > 0 else -1)
	arena.hero.ctrl = player
	mode = "play"
	idle = 0.0
	_seen_air = false
	_update_mode_label()


func _update_mode_label() -> void:
	mode_label.text = "시연 중 · 게임 키를 누르면 직접 해볼 수 있습니다" if mode == "demo" \
		else "직접 해보기 · 5초 동안 입력이 없으면 시연으로 돌아갑니다"


func _physics_process(dt: float) -> void:
	if arena == null or arena.hero == null:
		return
	if mode == "demo":
		if demo.looped:
			arena.reset()
		keyboard.show_keys(steps()[index]["keys"], demo.lit.keys())
	else:
		var held := []
		for a in Controls.ACTIONS:
			if Controls.key_down(a) or Controls.pad_down(player.pad, a):
				held.append(a)
		if held.is_empty() and player.move == Vector2.ZERO:
			idle += dt
		else:
			idle = 0.0
		keyboard.show_keys(steps()[index]["keys"], held)
		_check_done()
		if idle >= IDLE_BACK:
			_restart_demo()


func _check_done() -> void:
	var f := arena.hero
	var ok := false
	match str(steps()[index]["check"]):
		"moved": ok = f.moving
		"ran": ok = f.running and f.moving
		"jumped": ok = f.st == "jump"
		"combo3": ok = f.st == "attack" and f.combo_i == 2
		"dashed": ok = f.st == "dash"
		"air": ok = f.st == "air_attack"
		"charge": ok = f.st == "attack" and f.attack.get("clip", "") == "charge_release"
		"ult": ok = f.st == "attack" and f.attack.get("clip", "") == "ult"
	var key := "%s:%d" % [hero, index]
	if ok and not done.has(key):
		done[key] = true
		Audio.sfx("pickup")
		_refresh_list()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		match k.keycode:
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_back()
				return
			KEY_PAGEDOWN, KEY_TAB:
				get_viewport().set_input_as_handled()
				_go(index + 1)
				return
			KEY_PAGEUP:
				get_viewport().set_input_as_handled()
				_go(index - 1)
				return
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if mode == "demo" and Controls.action_of(code) != "":
			_start_play()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_BACK:
			_back()
		elif mode == "demo":
			_start_play()
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5 and mode == "demo":
		_start_play()


func _open_settings() -> void:
	GameState.goto("settings", {"back": "tutorial"})


func _back() -> void:
	GameState.goto(str(params.get("back", "title")))
