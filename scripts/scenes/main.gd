extends Node
## 루트 노드: 화면(타이틀/직업선택/마을/지도/스테이지) 전환을 담당한다.

var current: Node = null


func _ready() -> void:
	GameState.main = self
	var args := OS.get_cmdline_user_args()
	for t in [["--smoke", "res://tests/smoke_test.gd"], ["--combat", "res://tests/combat_test.gd"], ["--shots", "res://tests/screenshot_tour.gd"],
			["--prologue", "res://tests/prologue_test.gd"], ["--prologue-shots", "res://tests/prologue_test.gd"],
			["--controls", "res://tests/controls_test.gd"]]:
		if args.has(t[0]):
			add_child(load(t[1]).new())
			return
	GameState.goto("title")


func show_screen(n: Node) -> void:
	if current != null and is_instance_valid(current):
		current.queue_free()
	if n is Control:
		# 카메라 변환의 영향을 받지 않도록 UI 화면은 CanvasLayer 에 담는다
		var cl := CanvasLayer.new()
		cl.add_child(n)
		add_child(cl)
		current = cl
	else:
		add_child(n)
		current = n
