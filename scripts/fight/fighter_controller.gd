class_name FighterController
extends RefCounted
## 파이터를 조종하는 쪽(로컬 입력, AI)의 공통 형태.
## 파이터는 매 프레임 update() 뒤 아래 값만 읽는다. 누가 조종하는지는 모른다.

var move := Vector2.ZERO   ## -1~1. x 가로, y 깊이
var aim_x := 0             ## 움직이지 않을 때 바라볼 방향 (0 = 그대로)
var run_tap := 0           ## 이번 프레임에 같은 방향을 두 번 눌렀으면 그 방향 (달리기 시작)
var attack := false        ## 이번 프레임에 눌렀는가 (눌린 순간만)
var jump := false
var dash := false
var skill := false         ## 기술 (비에사: 차지 샷)
var ult := false           ## 필살기 (비에사: 흑월난사)


func update(_f: Fighter, _dt: float) -> void:
	pass


func clear_presses() -> void:
	attack = false
	jump = false
	dash = false
	skill = false
	ult = false
	run_tap = 0
