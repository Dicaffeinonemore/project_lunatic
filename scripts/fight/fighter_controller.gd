class_name FighterController
extends RefCounted
## 파이터를 조종하는 쪽(로컬 입력, AI, 튜토리얼 시연)의 공통 형태.
## 파이터는 매 프레임 update() 뒤 아래 값만 읽는다. 누가 조종하는지는 모른다.
##
## 버튼 값은 "눌러 둔 입력이 남아 있는가"다. 파이터가 그 입력으로 동작을 시작하면 use()로 지운다.
## LocalController는 누른 입력을 BUFFER초 동안 남겨 둔다(구 게임 입력 버퍼 220ms): 동작이 끝나기
## 조금 전에 누른 공격·점프도 동작이 끝나는 대로 나간다.

const BUFFER := 0.22
## 버튼 이름. skill = 기술 1 (비에사 차지 샷), ult = 필살기 (비에사 흑월난사), magic = 뇌격
const BUTTONS := ["attack", "jump", "dash", "skill", "ult", "magic", "skill_2", "skill_3", "skill_4", "skill_5"]

var move := Vector2.ZERO   ## -1~1. x 가로, y 깊이
var aim_x := 0             ## 움직이지 않을 때 바라볼 방향 (0 = 그대로)
var run_tap := 0           ## 이번 프레임에 같은 방향을 두 번 눌렀으면 그 방향 (달리기 시작)
var attack := false
var jump := false
var dash := false
var skill := false
var ult := false
var magic := false
var skill_2 := false
var skill_3 := false
var skill_4 := false
var skill_5 := false


func update(_f: Fighter, _dt: float) -> void:
	pass


## 파이터가 이 입력을 썼다
func use(button: String) -> void:
	set(button, false)
	_used(button)


func _used(_button: String) -> void:
	pass


func clear_presses() -> void:
	for b in BUTTONS:
		set(b, false)
	run_tap = 0
