extends Node2D
## 로비 마을 '그레이몰'. 걸어다니며 건물 앞에서 [F]로 상호작용.
## 상점(구매·강화·감정) / 전직의 전당 / 여관(저장) / 떠돌이 행상인(가끔 등장) / 성문(출정 → 대륙 지도)

const W := 2700.0
const Y_MIN := 445.0
const Y_MAX := 675.0

var params: Dictionary = {}
var player: Player = null
var cam: Camera2D
var world: Node2D
var props: Node2D
var ui: CanvasLayer
var hud: Hud
var modal: MenuPanel = null
var spots: Array = []
var peddler_npc: Npc = null
var t := 0.0
# Hud 호환용
var run_gold := 0
var boss = null
var chain := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam = Camera2D.new()
	cam.position = Vector2(640, 360)
	add_child(cam)
	cam.make_current()
	var bd := Backdrop.new()
	bd.theme_id = "town"
	bd.cam = cam
	bd.y_min = Y_MIN
	add_child(bd)
	props = Node2D.new()
	props.draw.connect(_draw_buildings)
	add_child(props)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	var fog := FogLayer.new()
	fog.pal = DB.THEMES["town"]
	fog.y_min = Y_MIN
	fog.y_max = Y_MAX
	fog.stage = self
	add_child(fog)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	hud = Hud.new()
	hud.stage = self
	hud.mode = "town"
	ui.add_child(hud)

	player = Player.new()
	player.stage = self
	player.peaceful = true
	player.position = Vector2(2300.0 if params.get("from_stage", false) else 300.0, 560)
	player.facing = -1 if params.get("from_stage", false) else 1
	world.add_child(player)
	player.setup_from_state()
	hud.player = player

	spots = [
		{"x": 520.0, "name": "상점", "kind": "shop"},
		{"x": 1040.0, "name": "전직의 전당", "kind": "guild"},
		{"x": 1560.0, "name": "여관", "kind": "inn"},
		{"x": 2420.0, "name": "성문 — 출정", "kind": "gate"},
	]
	if GameState.peddler_here:
		peddler_npc = Npc.new()
		peddler_npc.position = Vector2(1990, Y_MIN + 40.0)
		peddler_npc.label_text = "떠돌이 행상인"
		world.add_child(peddler_npc)
		spots.append({"x": 1990.0, "name": "떠돌이 행상인", "kind": "peddler"})
	cam.position.x = clampf(player.position.x, 640.0, W - 640.0)
	GameState.save_game()
	if params.get("intro", false):
		hud.banner("그레이몰 마을", "붉은 달의 밤이 시작되었다. 성문으로 나가 출정하라.", 4.0)
	elif params.get("from_stage", false):
		hud.banner("그레이몰 마을", "무사히 돌아왔다. (자동 저장됨)", 2.4)
	else:
		hud.banner("그레이몰 마을", "", 2.0)


# Player 가 호출하는 스테이지 API (마을에서는 전투 없음)
func clamp_pos(p: Vector2, _a) -> Vector2:
	return Vector2(clampf(p.x, 60.0, W - 60.0), clampf(p.y, Y_MIN, Y_MAX))


func spawn_fx(_k: String, _p: Vector2, _o: Dictionary = {}) -> void:
	pass


func get_targets(_team: int) -> Array:
	return []


func is_locked() -> bool:
	return false


func fork_pending() -> bool:
	return false


func show_go() -> bool:
	return false


func _process(delta: float) -> void:
	t += delta
	props.queue_redraw()
	var half := get_viewport_rect().size.x * 0.5
	cam.position.x = lerpf(cam.position.x, clampf(player.position.x, half, maxf(half, W - half)), 1.0 - exp(-delta * 6.0))
	hud.prompt_text = ""
	if modal != null:
		return
	var near = null
	for s in spots:
		if absf(float(s["x"]) - player.position.x) < 110.0:
			near = s
	if near != null:
		hud.prompt_text = "[F] " + str(near["name"])
		if Input.is_action_just_pressed("interact"):
			_interact(str(near["kind"]))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and modal == null:
		get_viewport().set_input_as_handled()
		_open("town_menu")


func _interact(kind: String) -> void:
	match kind:
		"gate":
			GameState.goto("world_map")
		"peddler":
			_open("peddler", GameState.peddler_stock)
		_:
			_open(kind)


func _open(kind: String, stock: Array = []) -> MenuPanel:
	var m := MenuPanel.new()
	m.kind = kind
	m.stock = stock
	m.player = player
	m.closed.connect(_on_closed)
	m.action.connect(_on_action)
	modal = m
	player.input_locked = true
	ui.add_child(m)
	return m


func _on_closed() -> void:
	modal = null
	player.set_deferred("input_locked", false)


func _on_action(id: String) -> void:
	match id:
		"title":
			GameState.save_game()
			GameState.goto("title")
		"advanced":
			hud.banner("2차 전직!", GameState.class_title(), 2.5)


# ---------------------------------------------------------- 건물 그리기 ----
func _draw_buildings() -> void:
	var base := Y_MIN - 14.0
	var f: Font = GameState.font
	_house(520.0, base, 300.0, 210.0, Color(0.13, 0.1, 0.12), "상점")
	_house(1040.0, base, 340.0, 260.0, Color(0.1, 0.09, 0.14), "전직의 전당")
	_house(1560.0, base, 300.0, 230.0, Color(0.14, 0.1, 0.09), "여관 · 검은 등불")
	# 전직의 전당 첨탑
	props.draw_colored_polygon(PackedVector2Array([Vector2(1000, base - 300), Vector2(1080, base - 300), Vector2(1040, base - 400)]), Color(0.08, 0.07, 0.11))
	props.draw_circle(Vector2(1040, base - 330), 10.0, Color(0.8, 0.7, 1.0, 0.5 + 0.2 * sin(t * 2.0)))
	# 행상인 마차
	if GameState.peddler_here:
		var wx := 1990.0 + 90.0
		props.draw_rect(Rect2(wx - 70, base - 90, 140, 70), Color(0.3, 0.2, 0.12))
		props.draw_colored_polygon(PackedVector2Array([Vector2(wx - 80, base - 90), Vector2(wx + 80, base - 90), Vector2(wx + 60, base - 140), Vector2(wx - 60, base - 140)]), Color(0.45, 0.15, 0.15))
		for k in 2:
			var wc := Vector2(wx - 45 + k * 90, base - 18)
			props.draw_circle(wc, 22.0, Color(0.15, 0.1, 0.06))
			props.draw_circle(wc, 14.0, Color(0.3, 0.2, 0.12))
	# 성문
	var gx := 2420.0
	var gc := Color(0.16, 0.15, 0.17)
	props.draw_rect(Rect2(gx - 170, base - 300, 340, 300), gc)
	props.draw_rect(Rect2(gx - 200, base - 340, 70, 340), gc.darkened(0.15))
	props.draw_rect(Rect2(gx + 130, base - 340, 70, 340), gc.darkened(0.15))
	for k in 6:
		props.draw_rect(Rect2(gx - 200 + k * 70, base - 360, 40, 22), gc.darkened(0.15))
	props.draw_rect(Rect2(gx - 90, base - 200, 180, 200), Color(0.03, 0.02, 0.03))
	props.draw_circle(Vector2(gx, base - 200), 90.0, Color(0.03, 0.02, 0.03))
	for k in 7:
		props.draw_line(Vector2(gx - 78 + k * 26, base - 270), Vector2(gx - 78 + k * 26, base - 120), Color(0.25, 0.22, 0.2), 4.0)
	props.draw_line(Vector2(gx - 88, base - 140), Vector2(gx + 88, base - 140), Color(0.25, 0.22, 0.2), 4.0)
	for side in [-1.0, 1.0]:
		var tp := Vector2(gx + side * 120.0, base - 150.0)
		var fl := 0.8 + 0.2 * sin(t * 12.0 + side)
		for i in 4:
			props.draw_circle(tp, (20.0 + i * 20.0) * fl, Color(1.0, 0.55, 0.2, 0.06))
		props.draw_colored_polygon(PackedVector2Array([tp + Vector2(-6, 6), tp + Vector2(6, 6), tp + Vector2(0, -16 * fl)]), Color(1.0, 0.6, 0.25))
	_sign(f, Vector2(gx, base - 380), "성문 — 출정")


func _house(x: float, base: float, w: float, h: float, col: Color, title: String) -> void:
	props.draw_rect(Rect2(x - w * 0.5, base - h, w, h), col)
	props.draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.58, base - h), Vector2(x + w * 0.58, base - h), Vector2(x, base - h - 90.0)]), col.darkened(0.3))
	props.draw_rect(Rect2(x - 32, base - 92, 64, 92), Color(0.06, 0.04, 0.04))
	var glow := 0.7 + 0.15 * sin(t * 3.0 + x)
	props.draw_rect(Rect2(x - 26, base - 86, 52, 86), Color(1.0, 0.62, 0.28, 0.35 * glow))
	for k in [-1.0, 1.0]:
		var wr := Rect2(x + k * w * 0.3 - 20.0, base - h * 0.62, 40.0, 44.0)
		props.draw_rect(wr, Color(1.0, 0.66, 0.3, 0.75 * glow))
		props.draw_line(wr.position + Vector2(20, 0), wr.position + Vector2(20, 44), col, 3.0)
		props.draw_line(wr.position + Vector2(0, 22), wr.position + Vector2(40, 22), col, 3.0)
	for i in 3:
		props.draw_circle(Vector2(x, base - 40), 60.0 + i * 30.0, Color(1.0, 0.6, 0.3, 0.025))
	_sign(GameState.font, Vector2(x, base - h - 10.0), title)


func _sign(f: Font, p: Vector2, text: String) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 30.0
	props.draw_rect(Rect2(p.x - w * 0.5, p.y - 26, w, 32), Color(0.08, 0.06, 0.05, 0.92))
	props.draw_rect(Rect2(p.x - w * 0.5, p.y - 26, w, 32), Color(0.62, 0.48, 0.28), false, 1.5)
	props.draw_string(f, Vector2(p.x - w * 0.5, p.y - 4), text, HORIZONTAL_ALIGNMENT_CENTER, w, 17, Color(1.0, 0.86, 0.55))
