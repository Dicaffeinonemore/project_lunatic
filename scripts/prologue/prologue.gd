extends Node2D
## 프롤로그 뼈대: 9구역 움직이는 배경을 차례로 지나며 웨이브를 돌파한다.
## 전투는 새 코어(scripts/fight/)를 쓴다. 대사·컷신·튜토리얼은 카드로 자리만 잡아 둔다.
##
## params: auto = 자동 진행(테스트 봇이 바렐을 조종하고 카드를 넘긴다), start_zone, video(false면 정지 화면)

signal finished
signal zone_entered(index: int)

const ZONES_JSON := "res://assets/prologue/maps/zones.json"
const HUD_SCRIPT := preload("res://scripts/prologue/prologue_hud.gd")
const EDGE := 36.0
const HERO_EDGE := 70.0   ## 영웅은 칼·망토가 화면 밖으로 나가지 않게 더 안쪽에 둔다
## 전투 중 카메라 확대 배율. 1280×720 화면에 월드 948×533 정도가 보인다 (구 게임 960×540과 비슷).
## 컷신 자리 카드가 뜨면 1.0(배경 전체 높이)으로 물러났다가 카드를 넘기면 다시 확대한다.
const PLAY_ZOOM := 1.35
const CARD_ZOOM := 1.0
const ZOOM_TIME := 0.7

var params: Dictionary = {}
var zones: Array = []
var zone_i := -1
var zone: Dictionary = {}
var plan: Dictionary = {}
var zone_w := 2160.0
var walk_top := 500.0
var walk_bottom := 688.0

var backdrop: Node2D
var still: Sprite2D
var video: VideoStreamPlayer
var actors: Node2D
var sparks: Node2D
var cam: Camera2D
var hud: Control

var fighters: Array = []
var heroes: Array = []
var barel: Fighter
var viesa: Fighter
var p1_ctrl: LocalController
var p2_pad := -1

var waves: Array = []
var wave_i := 0
var wave_live := false
var wave_enemies: Array = []
var lock := Vector2.ZERO     ## 잠긴 화면 x 범위 (왼쪽, 오른쪽). 잠기지 않았으면 (0, 0)
var cam_x := 640.0            ## 전투 확대 기준 카메라 중심 x (잠금·영웅 이동 범위도 이 기준)
var zoom := PLAY_ZOOM
var zoom_from := PLAY_ZOOM
var zoom_to := PLAY_ZOOM
var zoom_t := 1.0
var freeze := 0.0
var shake := 0.0
var go_t := 0.0
var banner_t := 0.0
var mode := "play"           ## play, card, fade, pause, end
var cards: Array = []
var card: Dictionary = {}
var card_t := 0.0
var fade := 0.0
var auto := false
var use_video := true
var elapsed := 0.0
var kills := 0
var hits := 0
var spark_list: Array = []
var revive_q: Array = []
var _held := {}


func _ready() -> void:
	auto = bool(params.get("auto", false))
	use_video = DisplayServer.get_name() != "headless" and bool(params.get("video", true))
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ZONES_JSON))
	zones = parsed["zones"]

	backdrop = Node2D.new()
	backdrop.z_index = -10
	add_child(backdrop)
	still = Sprite2D.new()
	still.centered = false
	backdrop.add_child(still)
	video = VideoStreamPlayer.new()
	video.expand = true
	video.loop = true
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(video)

	actors = Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	sparks = Node2D.new()
	sparks.z_index = 5
	sparks.draw.connect(_draw_sparks)
	add_child(sparks)

	cam = Camera2D.new()
	cam.position = Vector2(640, 360)
	add_child(cam)
	cam.make_current()

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HUD_SCRIPT.new()
	hud.stage = self
	layer.add_child(hud)

	var bc: FighterController
	if auto:
		var ai := BrawlerAI.new()
		ai.advance = true
		ai.combo_hold = true
		bc = ai
	else:
		var pads := Input.get_connected_joypads()
		p1_ctrl = LocalController.new(true, pads[0] if pads.size() > 0 else -1)
		bc = p1_ctrl
	barel = _spawn("barel", bc, Vector2(140, 600))
	heroes.append(barel)
	enter_zone(int(params.get("start_zone", 0)))


# ------------------------------------------------------------ 구역 ----
func enter_zone(i: int) -> void:
	zone_i = i
	zone = zones[i]
	plan = PrologueData.ZONES[i] if i < PrologueData.ZONES.size() else {}
	zone_w = float(zone["size"][0])
	walk_top = float(zone["walk"][0])
	walk_bottom = float(zone["walk"][1])
	for f in fighters.duplicate():
		if f.team != 0:
			_remove(f)
	waves = plan.get("waves", [])
	wave_i = 0
	wave_live = false
	wave_enemies.clear()
	lock = Vector2.ZERO
	spark_list.clear()

	var s: float = zone["sourceScale"]
	still.texture = load(zone["still"])
	still.scale = Vector2(s, s)
	if use_video:
		video.stream = load(zone["video"])
		video.size = Vector2(zone["size"][0], zone["size"][1])
		video.play()
		video.visible = true
	else:
		video.stop()
		video.visible = false

	var y := (walk_top + walk_bottom) * 0.5
	for k in heroes.size():
		var h: Fighter = heroes[k]
		h.position = Vector2(110.0 + 50.0 * k, y + 30.0 * k)
		h.z = 0.0
		if h.dead:
			h.revive(0.6)
		h._enter("free")
		h.set_lighting(zone.get("lighting", {}).get(h.art, {}))
	cam_x = _view_w() * 0.5
	Audio.music("stage_1")
	banner_t = 3.0
	go_t = 0.0
	# 들어오자마자 카드가 있으면 페이드에 가려진 동안 전체 화면으로 맞춰 두고, 카드를 넘기면 확대한다
	var opening: Array = plan.get("enter", [])
	_snap_zoom(CARD_ZOOM if not opening.is_empty() else PLAY_ZOOM)
	queue_cards(opening)
	zone_entered.emit(i)


func queue_cards(list: Array) -> void:
	for c in list:
		cards.append(c)
	if mode == "play" and not cards.is_empty():
		_next_card()


func _next_card() -> void:
	if cards.is_empty():
		card = {}
		mode = "play"
		_zoom_to(PLAY_ZOOM)
		return
	card = cards.pop_front()
	card_t = 0.0
	mode = "card"
	_zoom_to(CARD_ZOOM)
	if str(card.get("action", "")) == "end":
		_close_card()


func _close_card() -> void:
	var action := str(card.get("action", ""))
	if action == "join_viesa":
		_join_viesa()
	elif action == "end":
		mode = "end"
		finished.emit()
		if not auto:
			GameState.goto("title")
		return
	_next_card()


func _join_viesa() -> void:
	if viesa != null:
		return
	var ai := BrawlerAI.new()
	ai.follow = barel
	ai.combo_hold = true
	viesa = _spawn("viesa", ai, Vector2(cam_x + _view_w() * 0.25, barel.position.y + 20.0))
	viesa.facing = -1
	viesa.z = 260.0
	viesa._enter("jump")
	heroes.append(viesa)
	viesa.set_lighting(zone.get("lighting", {}).get("viesa", {}))


func _spawn(id: String, ctrl: FighterController, pos: Vector2) -> Fighter:
	var f := Fighter.new().setup(id, ctrl)
	f.arena = self
	f.position = pos
	f.died.connect(_on_died)
	actors.add_child(f)
	fighters.append(f)
	return f


func _remove(f: Fighter) -> void:
	fighters.erase(f)
	wave_enemies.erase(f)
	if is_instance_valid(f):
		f.queue_free()


# ------------------------------------------------------------ 진행 ----
func _physics_process(dt: float) -> void:
	elapsed += dt
	_poll_p2()
	match mode:
		"card":
			card_t += dt
			var ready := card_t > (float(params.get("card_hold", 0.4)) if auto else 0.35)
			if ready and (auto or _pressed_any()):
				_close_card()
			_update_camera(dt)
			return
		"pause":
			if _edge("pause", _pause_down()):
				mode = "play"
			elif _edge("accept", Input.is_action_pressed("ui_accept")):
				GameState.goto("title")
			return
		"fade", "end":
			return
	if _edge("pause", _pause_down()) and not auto:
		mode = "pause"
		return
	_edge("accept", Input.is_action_pressed("ui_accept"))
	banner_t = maxf(0.0, banner_t - dt)
	go_t = maxf(0.0, go_t - dt)
	_tick_revives(dt)
	if freeze > 0.0:
		freeze -= dt
		_update_camera(dt)
		return
	for f in fighters.duplicate():
		if is_instance_valid(f):
			f.step(dt)
	_step_sparks(dt)
	_check_waves()
	_check_exit()
	_update_camera(dt)


func _check_waves() -> void:
	if wave_live:
		var alive := false
		for e in wave_enemies:
			if is_instance_valid(e) and not e.dead:
				alive = true
				break
		if not alive:
			wave_live = false
			lock = Vector2.ZERO
			go_t = 3.0
			Audio.music("stage_1")
			queue_cards(waves[wave_i - 1].get("after", []))
		return
	if wave_i >= waves.size():
		return
	var w: Dictionary = waves[wave_i]
	if lead_x() >= float(w["at"]) * zone_w:
		_start_wave(w)


func _start_wave(w: Dictionary) -> void:
	wave_i += 1
	wave_live = true
	var vw := _view_w()
	var center := clampf(cam_x, vw * 0.5, zone_w - vw * 0.5)
	lock = Vector2(center - vw * 0.5, center + vw * 0.5)
	cam_x = center
	var n := 0
	for s in w["spawn"]:
		var side := 1.0 if str(s[1]) == "right" else -1.0
		var x := (lock.y + 70.0 + 50.0 * n) if side > 0.0 else (lock.x - 70.0 - 50.0 * n)
		var y := randf_range(walk_top + 10.0, walk_bottom - 10.0)
		var e := _spawn(str(s[0]), BrawlerAI.new(), Vector2(x, y))
		e.facing = -int(side)
		wave_enemies.append(e)
		if e.kit.get("elite", false):
			Audio.music("boss_1")   # 도살자의 북
		n += 1


func _check_exit() -> void:
	if wave_live or wave_i < waves.size():
		return
	if go_t <= 0.0 and int(elapsed * 2.0) % 8 == 0:
		go_t = 1.5
	if lead_x() < zone_w - HERO_EDGE - 20.0:
		return
	if zone_i + 1 < zones.size():
		_fade_to(zone_i + 1)
	else:
		Audio.music("victory")
		var exit_cards: Array = plan.get("exit", []).duplicate()
		exit_cards.append({"action": "end"})
		queue_cards(exit_cards)


func _fade_to(i: int) -> void:
	mode = "fade"
	var tw := create_tween()
	var t := 0.12 if auto else 0.45
	tw.tween_property(self, "fade", 1.0, t)
	tw.tween_callback(func():
		mode = "play"
		enter_zone(i))
	tw.tween_property(self, "fade", 0.0, t)


func _tick_revives(dt: float) -> void:
	for r in revive_q.duplicate():
		r[1] -= dt
		if r[1] <= 0.0:
			revive_q.erase(r)
			if is_instance_valid(r[0]):
				r[0].revive(0.6)


func _on_died(f: Fighter) -> void:
	if f.team == 0:
		revive_q.append([f, 2.5])
		return
	kills += 1
	# 파이터 자신의 트윈: 구역이 바뀌어 먼저 지워지면 함께 사라진다
	var tw := f.create_tween()
	tw.tween_interval(1.1)
	tw.tween_property(f, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_remove.bind(f))


# ------------------------------------------------------------ 2P ----
## 두 번째 패드(1P가 쓰지 않는 패드)의 Start나 A를 누르면 비에사를 넘겨받는다.
func _poll_p2() -> void:
	if viesa == null or p2_pad >= 0 or auto:
		return
	for pad in Input.get_connected_joypads():
		if p1_ctrl != null and pad == p1_ctrl.pad:
			continue
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_START) or Input.is_joy_button_pressed(pad, JOY_BUTTON_A):
			p2_pad = pad
			viesa.ctrl = LocalController.new(false, pad)
			return


# ------------------------------------------------------------ 아레나 (Fighter가 부른다) ----
func foes_of(f: Fighter) -> Array:
	var out: Array = []
	for o in fighters:
		if o.team != f.team and not o.dead:
			out.append(o)
	return out


func nearest_foe(f: Fighter) -> Fighter:
	var best: Fighter = null
	var bd := INF
	for o in foes_of(f):
		# 화면 밖에서 들어오는 적은 영웅 AI가 쫓지 않는다
		if f.team == 0 and lock != Vector2.ZERO and (o.position.x < lock.x or o.position.x > lock.y):
			continue
		var d: float = f.position.distance_squared_to(o.position)
		if d < bd:
			bd = d
			best = o
	return best


## 동시에 휘두르는 적을 둘로 제한한다
func may_attack(f: Fighter) -> bool:
	if f.team == 0:
		return true
	var n := 0
	for o in fighters:
		if o.team == f.team and o != f and o.st == "attack":
			n += 1
	return n < 2


func clamp_ground(f: Fighter, pos: Vector2) -> Vector2:
	pos.y = clampf(pos.y, walk_top, walk_bottom)
	if f.team == 0:
		var lo := HERO_EDGE
		var hi := zone_w - HERO_EDGE
		if lock != Vector2.ZERO:
			lo = lock.x + HERO_EDGE
			hi = lock.y - HERO_EDGE
		else:
			var vw := _view_w()
			lo = maxf(lo, cam_x - vw * 0.5 + HERO_EDGE)
		pos.x = clampf(pos.x, lo, hi)
	else:
		pos.x = clampf(pos.x, -300.0, zone_w + 300.0)
		# 화면 밖에서 들어온 적은 한 번 들어오면 잠긴 화면 안에 머문다
		if lock != Vector2.ZERO:
			if f.has_meta("entered") or (pos.x > lock.x + EDGE and pos.x < lock.y - EDGE):
				f.set_meta("entered", true)
				pos.x = clampf(pos.x, lock.x + EDGE * 0.5, lock.y - EDGE * 0.5)
	return pos


## AI가 설 자리로 쓸 수 있는 x인가 (잠긴 화면 밖이면 반대편으로 돌아 선다)
func spot_ok(x: float) -> bool:
	if lock == Vector2.ZERO:
		return x > EDGE and x < zone_w - EDGE
	return x > lock.x + EDGE and x < lock.y - EDGE


func zone_right() -> float:
	return zone_w


func walk_mid() -> float:
	return (walk_top + walk_bottom) * 0.5


func lead_x() -> float:
	var x := 0.0
	for h in heroes:
		if not h.dead:
			x = maxf(x, h.position.x)
	return x


func on_hit(attacker: Fighter, target: Fighter, info: Dictionary) -> void:
	var heavy: bool = info.get("knockdown", false)
	if attacker.team == 0:
		hits += 1
	freeze = maxf(freeze, 0.09 if heavy else 0.05)
	shake = maxf(shake, 7.0 if heavy else (3.0 if attacker.team == 0 else 4.0))
	var p := target.position + Vector2(-float(info["dir"]) * target.radius * 0.3, -target.z - target.height * 0.55)
	spark_list.append({"pos": p, "t": 0.0, "big": heavy, "hero": attacker.team == 0})


func elite() -> Fighter:
	for f in fighters:
		if f.team == 1 and f.kit.get("elite", false) and not f.dead:
			return f
	return null


# ------------------------------------------------------------ 카메라·효과 ----
## 전투 확대에서 보이는 월드 폭 (잠금 범위, 적 등장 위치, 영웅 이동 범위가 이 값을 쓴다)
func _view_w() -> float:
	return get_viewport().get_visible_rect().size.x / PLAY_ZOOM


func _zoom_to(z: float) -> void:
	if is_equal_approx(z, zoom_to):
		return
	zoom_from = zoom
	zoom_to = z
	zoom_t = 0.0


func _snap_zoom(z: float) -> void:
	zoom = z
	zoom_from = z
	zoom_to = z
	zoom_t = 1.0


func _update_camera(dt: float) -> void:
	var vw := _view_w()
	var target := cam_x
	if lock != Vector2.ZERO:
		target = (lock.x + lock.y) * 0.5
	else:
		var sum := 0.0
		var n := 0
		for h in heroes:
			if not h.dead:
				sum += h.position.x
				n += 1
		if n > 0:
			# 앞쪽을 조금 더 보여 준다
			target = maxf(cam_x, sum / float(n) + vw * 0.1)
	target = clampf(target, vw * 0.5, maxf(vw * 0.5, zone_w - vw * 0.5))
	cam_x = lerpf(cam_x, target, minf(1.0, dt * 6.0)) if lock == Vector2.ZERO else target
	shake = move_toward(shake, 0.0, dt * 30.0)
	zoom_t = minf(1.0, zoom_t + dt / ZOOM_TIME)
	zoom = lerpf(zoom_from, zoom_to, smoothstep(0.0, 1.0, zoom_t))
	# 지금 배율에서 보이는 크기. 아래(바닥 끝)를 배경 아래 끝에 붙이고, 가로는 구역 밖이 보이지 않게 한다
	var vs := get_viewport().get_visible_rect().size / zoom
	var cx := clampf(cam_x, vs.x * 0.5, maxf(vs.x * 0.5, zone_w - vs.x * 0.5))
	cam.zoom = Vector2(zoom, zoom)
	cam.position = Vector2(cx, 720.0 - vs.y * 0.5)
	cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake) * 0.6)


func _step_sparks(dt: float) -> void:
	for s in spark_list.duplicate():
		s["t"] += dt
		if s["t"] > 0.22:
			spark_list.erase(s)
	sparks.queue_redraw()


func _draw_sparks() -> void:
	for s in spark_list:
		var k: float = s["t"] / 0.22
		var r: float = (26.0 if s["big"] else 16.0) * (0.5 + k)
		var c := Color(1.0, 0.85, 0.55, 1.0 - k) if s["hero"] else Color(1.0, 0.35, 0.25, 1.0 - k)
		for a in 6:
			var ang := float(a) * TAU / 6.0 + float(s["pos"].x)
			sparks.draw_line(s["pos"], s["pos"] + Vector2(cos(ang), sin(ang)) * r, c, 3.0)
		sparks.draw_circle(s["pos"], r * 0.35, Color(1, 1, 1, 0.8 * (1.0 - k)))


# ------------------------------------------------------------ 입력 도우미 ----
func _pressed_any() -> bool:
	var down := Input.is_action_pressed("ui_accept") or Controls.key_down("attack") or Controls.key_down("jump")
	for pad in Input.get_connected_joypads():
		down = down or Input.is_joy_button_pressed(pad, JOY_BUTTON_A) or Input.is_joy_button_pressed(pad, JOY_BUTTON_X)
	return _edge("card", down)


func _pause_down() -> bool:
	var down := Input.is_physical_key_pressed(KEY_ESCAPE)
	if p1_ctrl != null and p1_ctrl.pad >= 0:
		down = down or Input.is_joy_button_pressed(p1_ctrl.pad, JOY_BUTTON_START)
	return down


func _edge(key: String, down: bool) -> bool:
	var was: bool = _held.get(key, false)
	_held[key] = down
	return down and not was
