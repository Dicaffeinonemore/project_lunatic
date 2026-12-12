class_name LocalController
extends FighterController
## 키보드와 게임패드 하나로 조종한다. 2인 협동에서는 플레이어마다 하나씩 만든다.
## 키 배치는 Controls(autoload)가 정한다. 기본은 구 게임 배치 "PC 액션 (WASD)":
##   이동 WASD (보조 방향키), 공격 J, 점프 K, 대시 Shift, 필살기 Space, 뇌격 L, 기술 U I O P H.
## 패드: 왼쪽 스틱/십자키, 공격 X, 점프 A, 대시 B/RT, 기술 1 Y, 필살기 RB, 뇌격 LB.
## 같은 방향 두 번 = 달리기. 누른 입력은 BUFFER초 동안 남는다 (FighterController).

const DOUBLE_TAP := 0.28
const STICK_DEAD := 0.35
## Controls 동작 → 컨트롤러 버튼
const BUTTON_OF := {"attack": "attack", "jump": "jump", "dash": "dash", "skill_1": "skill", "special": "ult",
	"magic": "magic", "skill_2": "skill_2", "skill_3": "skill_3", "skill_4": "skill_4", "skill_5": "skill_5"}

var use_keyboard := true
var pad := -1   ## 장치 번호. -1이면 패드 없음

var _seen := {}      ## "장치:동작" → 마지막으로 읽은 누른 횟수
var _buf := {}       ## 버튼 → 남은 버퍼 시간
var _last_x := 0
var _tap_dir := 0
var _tap_t := 10.0


func _init(keyboard: bool = true, pad_id: int = -1) -> void:
	use_keyboard = keyboard
	pad = pad_id
	_sync()


func update(_f: Fighter, dt: float) -> void:
	var c := _controls()
	var x := 0.0
	var y := 0.0
	if use_keyboard and c != null:
		x += float(c.key_down("move_right")) - float(c.key_down("move_left"))
		y += float(c.key_down("move_down")) - float(c.key_down("move_up"))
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

	# 버퍼: 남은 시간을 줄이고, 새로 누른 입력을 채운다
	for b in _buf.keys():
		_buf[b] -= dt
		if _buf[b] <= 0.0:
			_buf.erase(b)
	for action in BUTTON_OF:
		if _pressed(action):
			_buf[BUTTON_OF[action]] = BUFFER
	for b in BUTTONS:
		set(b, _buf.has(b))


func _used(button: String) -> void:
	_buf.erase(button)


## 마지막으로 읽은 뒤 이 동작을 새로 눌렀는가 (키보드 또는 패드)
func _pressed(action: String) -> bool:
	var c := _controls()
	if c == null:
		return false
	var hit := false
	for device in _devices():
		var key := "%d:%s" % [device, action]
		var n: int = c.press_count(device, action)
		if n != int(_seen.get(key, 0)):
			hit = true
		_seen[key] = n
	return hit


func _devices() -> Array:
	var out := []
	if use_keyboard:
		out.append(-1)
	if pad >= 0:
		out.append(pad)
	return out


## 만들기 전에 눌린 횟수는 무시한다 (메뉴에서 누른 키가 첫 프레임에 나가지 않게)
func _sync() -> void:
	var c := _controls()
	if c == null:
		return
	for action in BUTTON_OF:
		for device in _devices():
			_seen["%d:%s" % [device, action]] = c.press_count(device, action)


func _controls() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("Controls") if loop != null else null


func _btn(b: JoyButton) -> bool:
	return pad >= 0 and Input.is_joy_button_pressed(pad, b)
