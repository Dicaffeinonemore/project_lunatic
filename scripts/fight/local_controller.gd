class_name LocalController
extends FighterController
## 키보드와 게임패드 하나로 조종한다. 2인 협동에서는 플레이어마다 하나씩 만든다.
## 키보드: 이동 WASD/방향키, 공격 J, 점프 K/Space, 대시 Shift, 기술 U, 필살기 I. 같은 방향 두 번 = 달리기.
## 패드: 왼쪽 스틱/십자키, 공격 X, 점프 A, 대시 B/RT, 기술 Y, 필살기 RB.

const DOUBLE_TAP := 0.28
const STICK_DEAD := 0.35

var use_keyboard := true
var pad := -1   ## 장치 번호. -1이면 패드 없음

var _held := {}
var _last_x := 0
var _tap_dir := 0
var _tap_t := 10.0


func _init(keyboard: bool = true, pad_id: int = -1) -> void:
	use_keyboard = keyboard
	pad = pad_id


func update(_f: Fighter, dt: float) -> void:
	var x := 0.0
	var y := 0.0
	if use_keyboard:
		x += float(_key(KEY_D) or _key(KEY_RIGHT)) - float(_key(KEY_A) or _key(KEY_LEFT))
		y += float(_key(KEY_S) or _key(KEY_DOWN)) - float(_key(KEY_W) or _key(KEY_UP))
	if pad >= 0:
		var sx := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		var sy := Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
		x += (signf(sx) if absf(sx) > STICK_DEAD else 0.0)
		y += (signf(sy) if absf(sy) > STICK_DEAD else 0.0)
		x += float(_btn(JOY_BUTTON_DPAD_RIGHT)) - float(_btn(JOY_BUTTON_DPAD_LEFT))
		y += float(_btn(JOY_BUTTON_DPAD_DOWN)) - float(_btn(JOY_BUTTON_DPAD_UP))
	move = Vector2(clampf(x, -1.0, 1.0), clampf(y, -1.0, 1.0))

	# 같은 방향 두 번 → 달리기
	run_tap = 0
	_tap_t += dt
	var dir := int(signf(move.x))
	if dir != 0 and dir != _last_x:
		if dir == _tap_dir and _tap_t < DOUBLE_TAP:
			run_tap = dir
		_tap_dir = dir
		_tap_t = 0.0
	_last_x = dir

	attack = _edge("attack", (use_keyboard and _key(KEY_J)) or _btn(JOY_BUTTON_X))
	jump = _edge("jump", (use_keyboard and (_key(KEY_K) or _key(KEY_SPACE))) or _btn(JOY_BUTTON_A))
	dash = _edge("dash", (use_keyboard and _key(KEY_SHIFT)) or _btn(JOY_BUTTON_B)
		or (pad >= 0 and Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.5))
	skill = _edge("skill", (use_keyboard and _key(KEY_U)) or _btn(JOY_BUTTON_Y))
	ult = _edge("ult", (use_keyboard and _key(KEY_I)) or _btn(JOY_BUTTON_RIGHT_SHOULDER))


func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


func _btn(b: JoyButton) -> bool:
	return pad >= 0 and Input.is_joy_button_pressed(pad, b)


func _edge(name: String, down: bool) -> bool:
	var was: bool = _held.get(name, false)
	_held[name] = down
	return down and not was
