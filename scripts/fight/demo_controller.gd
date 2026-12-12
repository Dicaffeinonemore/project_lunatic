class_name DemoController
extends FighterController
## 정해진 입력을 시간에 맞춰 누르는 조종 (조작 안내의 시연). 끝나면 처음부터 다시 한다.
## events: [[초, "move", Vector2], [초, "press", 동작], [초, "run", 방향], ...] 시간순.
##   동작은 Controls 이름(attack, jump, dash, skill_1, special ...). 누른 입력은 사람 입력처럼 BUFFER초 남는다.
## lit: 지금 누르고 있는 것으로 보일 동작 (키보드 그림을 밝힌다).

const LIT_TIME := 0.18

var events: Array = []
var length := 3.0
var t := 0.0
var looped := false     ## 이번 갱신에서 처음으로 돌아갔다 (아레나가 자리를 되돌린다)
var lit := {}

var _i := 0
var _buf := {}
var _flash := {}


func _init(list: Array = [], loop_len: float = 3.0) -> void:
	events = list
	length = loop_len


func update(_f: Fighter, dt: float) -> void:
	looped = false
	run_tap = 0
	t += dt
	if t >= length:
		t = 0.0
		_i = 0
		move = Vector2.ZERO
		_buf.clear()
		_flash.clear()
		looped = true
	for b in _buf.keys():
		_buf[b] -= dt
		if _buf[b] <= 0.0:
			_buf.erase(b)
	for a in _flash.keys():
		_flash[a] -= dt
		if _flash[a] <= 0.0:
			_flash.erase(a)
	while _i < events.size() and float(events[_i][0]) <= t:
		var e: Array = events[_i]
		match str(e[1]):
			"move":
				move = e[2]
			"press":
				var b := str(LocalController.BUTTON_OF.get(str(e[2]), ""))
				if b != "":
					_buf[b] = BUFFER
				_flash[str(e[2])] = LIT_TIME
			"run":
				run_tap = int(e[2])
				_flash["move_right" if int(e[2]) > 0 else "move_left"] = LIT_TIME
		_i += 1
	for b in BUTTONS:
		set(b, _buf.has(b))
	lit = _flash.duplicate()
	if move.x < 0.0:
		lit["move_left"] = true
	elif move.x > 0.0:
		lit["move_right"] = true
	if move.y < 0.0:
		lit["move_up"] = true
	elif move.y > 0.0:
		lit["move_down"] = true


func _used(button: String) -> void:
	_buf.erase(button)


func restart() -> void:
	t = 0.0
	_i = 0
	move = Vector2.ZERO
	_buf.clear()
	_flash.clear()
	lit.clear()
