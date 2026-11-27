extends Node2D
## 던전 스테이지.
## 구역(방) 단위 진행: 전투 구역은 결계로 봉쇄 → 웨이브 전멸 시 해제 → 다음 구역으로 스크롤.
## 갈림길 구역에서 위/아래 길을 골라 보물고 또는 행상인 야영지로 샌다. 마지막은 보스.

const ROOM_W := 1600.0
const Y_MIN := 445.0
const Y_MAX := 675.0

var params: Dictionary = {}
var stage_idx := 0
var route := "A"
var sdata: Dictionary = {}
var rdata: Dictionary = {}
var rooms: Array = []
var room_i := -1
var room_left := 0.0
var room_right := ROOM_W
var locked := false
var waves: Array = []
var wave_i := 0
var wave_pending := -1.0
var room_cleared := false
var fork_open := false
var level_mul := 1.0
var chain := 0
var max_tokens := 2
var tokens: Array = []

var player: Player = null
var world: Node2D
var fx_layer: Node2D
var backdrop: Backdrop
var fog: FogLayer
var cam: Camera2D
var ui: CanvasLayer
var hud: Hud
var modal: MenuPanel = null
var boss = null
var npc: Npc = null
var npc_stock: Array = []
var npc_data: Dictionary = {}

var shake := 0.0
var hs_left := 0.0
var slow_left := 0.0
var run_gold := 0
var run_treasure := 0
var run_kills := 0
var finished := false
var dead_handled := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	stage_idx = int(params.get("stage", 0))
	route = str(params.get("route", "A"))
	chain = GameState.chain
	sdata = DB.STAGES[stage_idx]
	rdata = sdata["routes"][route]
	rooms = (rdata["rooms"] as Array).duplicate(true)
	level_mul = 1.0 + float(stage_idx) * 0.45 + (0.2 if route == "B" else 0.0)
	max_tokens = 2 + stage_idx
	_build()
	_enter_room(0)
	hud.banner(str(sdata["name"]), "%s — %s" % [rdata["name"], "루트 " + route], 3.0)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _build() -> void:
	cam = Camera2D.new()
	cam.position = Vector2(640, 360)
	add_child(cam)
	cam.make_current()
	backdrop = Backdrop.new()
	backdrop.theme_id = rdata["theme"]
	backdrop.cam = cam
	backdrop.y_min = Y_MIN
	backdrop.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(backdrop)
	world = Node2D.new()
	world.y_sort_enabled = true
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	fx_layer = Node2D.new()
	fx_layer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fx_layer)
	fog = FogLayer.new()
	fog.stage = self
	fog.pal = DB.THEMES[rdata["theme"]]
	fog.y_min = Y_MIN
	fog.y_max = Y_MAX
	fog.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fog)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	hud = Hud.new()
	hud.stage = self
	hud.mode = "stage"
	ui.add_child(hud)
	player = Player.new()
	player.stage = self
	player.position = Vector2(220, 560)
	world.add_child(player)
	player.setup_from_state()
	if GameState.carry_hp > 0.0:
		player.hp = maxf(1.0, player.max_hp * GameState.carry_hp)
		player.mp = player.max_mp * GameState.carry_mp
	hud.player = player


# ------------------------------------------------------------- 진행 ----
func is_locked() -> bool:
	return locked


func fork_pending() -> bool:
	return fork_open


func show_go() -> bool:
	return not locked and not finished and not fork_open and room_i + 1 < rooms.size() and room_cleared


func _enter_room(i: int) -> void:
	room_i = i
	room_left = float(i) * ROOM_W
	room_right = room_left + ROOM_W
	tokens.clear()
	npc = null
	var r: Dictionary = rooms[i]
	match str(r["type"]):
		"battle":
			locked = true
			room_cleared = false
			waves = r["waves"]
			wave_i = 0
			wave_pending = 0.5
		"boss":
			locked = true
			room_cleared = false
			waves = []
			wave_pending = -1.0
			_start_boss(r)
		"treasure":
			locked = false
			room_cleared = true
			for k in 3:
				var c := Chest.new()
				c.stage = self
				c.rich = k == 1
				c.position = Vector2(room_left + 560.0 + float(k) * 260.0, randf_range(Y_MIN + 30.0, Y_MAX - 30.0))
				world.add_child(c)
			for k in 2:
				drop_pickup("treasure", Vector2(room_left + 900.0 + float(k) * 120.0, Y_MIN + 60.0 + float(k) * 80.0), 1, "")
			hud.banner("숨겨진 보물고", "상자를 부수어 보물을 챙겨라", 2.4)
		"peddler":
			locked = false
			room_cleared = true
			npc = Npc.new()
			npc.position = Vector2(room_left + 820.0, Y_MIN + 50.0)
			npc.label_text = "행상인"
			world.add_child(npc)
			npc_stock = _roll_stage_stock()
			npc_data = {}
			npc.campfire = true
			hud.banner("행상인의 야영지", "[F] 행상인과 거래 · 모닥불 휴식", 2.6)
		"fork":
			locked = false
			room_cleared = true
			fork_open = true
			hud.banner("갈림길", "위쪽 길: 보물고   ·   아래쪽 길: 행상인 야영지", 3.0)


func _roll_stage_stock() -> Array:
	var out: Array = [{"id": "hp_potion", "price": 55, "qty": 3}]
	var pool := ["mp_potion", "elixir", "scroll_fire", "scroll_ice", "scroll_thunder", "scroll_holy"]
	pool.shuffle()
	for k in 3:
		var id: String = pool[k]
		out.append({"id": id, "price": int(float(DB.ITEMS[id]["price"]) * randf_range(1.0, 1.35)), "qty": randi_range(1, 2)})
	return out


func _start_boss(r: Dictionary) -> void:
	var bid: String = r.get("boss", rdata["boss"])
	var b := _make_enemy(bid)
	b.position = Vector2(room_left + ROOM_W * 0.5 + 420.0, (Y_MIN + Y_MAX) * 0.5)
	b.facing = -1
	boss = b
	hud.banner(str(DB.ENEMIES[bid]["name"]), "— 보스 —", 2.6)
	add_shake(6.0)


func _make_enemy(eid: String) -> Enemy:
	var d: Dictionary = DB.ENEMIES[eid]
	var e: Enemy = Boss.new() if d.get("boss", false) else Enemy.new()
	e.stage = self
	e.setup(eid, d, level_mul)
	e.died.connect(_on_enemy_died)
	world.add_child(e)
	return e


func _spawn_wave(list: Array) -> void:
	var half := get_viewport_rect().size.x * 0.5
	var i := 0
	for eid in list:
		var e := _make_enemy(str(eid))
		var side := 1.0 if i % 3 != 2 else -1.0
		if e.ai == "ranged" or e.ai == "caster":
			side = 1.0
		var x := cam.position.x + side * (half + 60.0 + float(i) * 45.0)
		x = clampf(x, room_left - 250.0, room_right + 250.0)
		e.position = Vector2(x, randf_range(Y_MIN + 20.0, Y_MAX - 20.0))
		i += 1


func summon_adds(eid: String, n: int) -> void:
	for k in n:
		var e := _make_enemy(eid)
		var side := -1.0 if k % 2 == 0 else 1.0
		e.position = Vector2(clampf(player.position.x + side * 520.0, room_left + 40.0, room_right - 40.0), randf_range(Y_MIN + 20.0, Y_MAX - 20.0))
		e.exp_reward = int(e.exp_reward * 0.3)
		e.gold_reward = int(e.gold_reward * 0.3)
		spawn_fx("ring", e.position, {"radius": 70.0, "color": Color(0.6, 0.2, 0.8)})


func alive_enemies() -> int:
	var n := 0
	for c in world.get_children():
		if c is Enemy and not c.dead:
			n += 1
	return n


func _room_clear() -> void:
	locked = false
	room_cleared = true
	for c in world.get_children():
		if c is Pickup:
			c.magnet = true
	if room_i + 1 < rooms.size():
		hud.banner("구역 돌파", "", 1.4)


func _physics_process(delta: float) -> void:
	if get_tree().paused or player == null:
		return
	if locked and not finished:
		if wave_pending > 0.0:
			wave_pending -= delta
			if wave_pending <= 0.0:
				wave_pending = -1.0
				_spawn_wave(waves[wave_i])
		elif boss == null and alive_enemies() == 0:
			wave_i += 1
			if wave_i < waves.size():
				wave_pending = 0.8
			else:
				_room_clear()
	# 갈림길 선택
	if fork_open and player.position.x > room_right - 130.0:
		fork_open = false
		var mid := (Y_MIN + Y_MAX) * 0.5
		var pick := "treasure" if player.position.y < mid else "peddler"
		rooms.insert(room_i + 1, {"type": pick})
		hud.toast("보물고로 향한다" if pick == "treasure" else "행상인 야영지로 향한다")
	# 다음 구역 진입
	if not locked and not finished and room_i + 1 < rooms.size() and player.position.x > room_right + 30.0:
		_enter_room(room_i + 1)
	# 행상인 상호작용
	hud.prompt_text = ""
	if npc != null and is_instance_valid(npc) and modal == null and not player.dead:
		if player.position.distance_to(npc.position) < 130.0:
			hud.prompt_text = "[F] 행상인과 거래"
			if Input.is_action_just_pressed("interact"):
				_open_peddler()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_update_time_scale(delta)
	if player == null:
		return
	var half := get_viewport_rect().size.x * 0.5
	var lo := room_left + half
	var hi := room_right - half
	if not locked and room_i + 1 < rooms.size():
		hi = room_right + ROOM_W - half
	var tx := clampf(player.position.x, lo, maxf(lo, hi))
	cam.position.x = lerpf(cam.position.x, tx, 1.0 - exp(-delta * 6.0 / maxf(Engine.time_scale, 0.05)))
	shake = maxf(0.0, shake - delta * 40.0 / maxf(Engine.time_scale, 0.05))
	cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and modal == null and not finished:
		get_viewport().set_input_as_handled()
		_open_pause()


func clamp_pos(p: Vector2, a) -> Vector2:
	var out := p
	out.y = clampf(out.y, Y_MIN, Y_MAX)
	if a == player:
		var right_lim := room_right - 30.0
		if not locked and room_i + 1 < rooms.size():
			right_lim = room_right + ROOM_W - 30.0
		out.x = clampf(out.x, room_left + 30.0, right_lim)
	elif a is Enemy:
		var inside: bool = p.x > room_left + 20.0 and p.x < room_right - 20.0
		if locked and inside:
			out.x = clampf(out.x, room_left + 20.0, room_right - 20.0)
		else:
			out.x = clampf(out.x, room_left - 320.0, room_right + 320.0)
	return out


# ------------------------------------------------------------- 전투 API ----
func get_targets(team: int) -> Array:
	var out: Array = []
	for c in world.get_children():
		if c is Actor and c.team != team and not c.dead:
			out.append(c)
	return out


func get_team(team: int) -> Array:
	var out: Array = []
	for c in world.get_children():
		if c is Actor and c.team == team and not c.dead:
			out.append(c)
	return out


func hit_box(attacker, center: Vector2, half_w: float, depth: float, z_lo: float, z_hi: float, info: Dictionary, exclude: Array) -> Array:
	var hits: Array = []
	for t in get_targets(attacker.team):
		if exclude.has(t) or t.invuln > 0.0:
			continue
		if absf(t.position.x - center.x) > half_w + t.radius:
			continue
		if absf(t.position.y - center.y) > depth:
			continue
		if t.z > z_hi or t.z + t.height < z_lo:
			continue
		var i := info.duplicate()
		var d := signf(t.position.x - attacker.position.x)
		if d == 0.0:
			d = float(attacker.facing)
		i["dir"] = d
		if t.take_hit(i, attacker):
			hits.append(t)
			exclude.append(t)
	return hits


func aoe(center: Vector2, r: float, info: Dictionary, team: int, src, z_max: float = 400.0) -> Array:
	var hits: Array = []
	var ry := r * 0.45
	for t in get_targets(team):
		if t.invuln > 0.0 or t.z > z_max:
			continue
		var dx := maxf(0.0, absf(t.position.x - center.x) - float(t.radius))
		var dy: float = t.position.y - center.y
		if (dx * dx) / (r * r) + (dy * dy) / (ry * ry) > 1.0:
			continue
		var i := info.duplicate()
		var d := signf(t.position.x - center.x)
		if d == 0.0:
			d = 1.0
		i["dir"] = d
		if t.take_hit(i, src):
			hits.append(t)
	return hits


func delayed_aoe(center: Vector2, r: float, delay: float, info: Dictionary, team: int, src, style: String) -> void:
	var col := Color(0.8, 0.1, 0.25)
	if team == 0:
		col = Color(1.0, 0.6, 0.2) if style == "fire" else Color(1.0, 0.9, 0.5)
	var f := spawn_fx("warn", center, {"radius": r, "life": delay, "color": col})
	f.on_end = _detonate.bind(center, r, info, team, src, style)


func _detonate(center: Vector2, r: float, info: Dictionary, team: int, src, style: String) -> void:
	var s = src if is_instance_valid(src) else null
	var hits := aoe(center, r, info, team, s)
	match style:
		"holy":
			spawn_fx("pillar", center, {"radius": r, "color": Color(1.0, 0.92, 0.6)})
		"fire":
			spawn_fx("explosion", center, {"radius": r, "color": Color(1.0, 0.45, 0.12)})
		_:
			spawn_fx("explosion", center, {"radius": r, "color": Color(0.6, 0.15, 0.7)})
	add_shake(5.0 if r < 120.0 else 12.0)
	if s != null and s.has_method("register_hits"):
		s.register_hits(hits, info, true)


func spawn_fx(kind: String, pos: Vector2, opts: Dictionary = {}) -> Fx:
	var f := Fx.new()
	f.kind = kind
	f.position = pos
	f.setup(opts)
	fx_layer.add_child(f)
	return f


func spawn_number(pos: Vector2, amount: float, target_team: int, crit: bool, col = null) -> void:
	var c: Color
	if col != null:
		c = col
	elif target_team == 0:
		c = Color(1.0, 0.35, 0.3)
	elif crit:
		c = Color(1.0, 0.65, 0.2)
	else:
		c = Color(1.0, 0.97, 0.9)
	var t := str(int(round(amount)))
	if crit:
		t += "!"
	spawn_fx("num", pos, {"text": t, "color": c, "size": 28 if crit else 20})


func spawn_proj(kind: String, pos: Vector2, pz: float, v: Vector2, info: Dictionary, team: int, src) -> Projectile:
	var p := Projectile.new()
	p.stage = self
	p.kind = kind
	p.position = pos
	p.z = pz
	p.vel = v
	p.info = info
	p.team = team
	p.src = src
	if kind == "fireball" or kind == "bolt_big":
		p.radius = 22.0
	elif kind == "dark_orb":
		p.radius = 18.0
	world.add_child(p)
	return p


func spawn_zone(kind: String, pos: Vector2, r: float, dur: float, tick: float, info: Dictionary, team: int, src) -> void:
	var z := Zone.new()
	z.stage = self
	z.kind = kind
	z.position = pos
	z.radius = r
	z.dur = dur
	z.tick = tick
	z.info = info
	z.team = team
	z.src = src
	fx_layer.add_child(z)


func drop_pickup(kind: String, pos: Vector2, amount: int, item_id: String) -> void:
	var p := Pickup.new()
	p.stage = self
	p.kind = kind
	p.amount = amount
	p.item_id = item_id
	p.position = Vector2(pos.x, clampf(pos.y + randf_range(-20.0, 20.0), Y_MIN, Y_MAX))
	p.vel = Vector2(randf_range(-160.0, 160.0), randf_range(-40.0, 40.0))
	p.vz = randf_range(260.0, 420.0)
	world.add_child(p)


func can_take_token() -> bool:
	_clean_tokens()
	return tokens.size() < max_tokens


func take_token(e) -> bool:
	_clean_tokens()
	if tokens.has(e):
		return true
	if tokens.size() < max_tokens:
		tokens.append(e)
		return true
	return false


func release_token(e) -> void:
	tokens.erase(e)


func _clean_tokens() -> void:
	tokens = tokens.filter(func(t): return is_instance_valid(t) and not t.dead)


func hitstop(dur: float) -> void:
	hs_left = maxf(hs_left, dur)


func add_shake(v: float) -> void:
	shake = maxf(shake, v)


func flash_screen(c: Color) -> void:
	hud.flash(c)


## 히트스톱/슬로모션. 시간은 time_scale 의 영향을 받지 않는 실제 경과 시간으로 센다.
func _update_time_scale(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	hs_left = maxf(0.0, hs_left - real)
	slow_left = maxf(0.0, slow_left - real)
	var ts := 1.0
	if slow_left > 0.0:
		ts = 0.3
	if hs_left > 0.0:
		ts = 0.08
	Engine.time_scale = ts


# ------------------------------------------------------------- 보상 ----
func _on_enemy_died(e) -> void:
	tokens.erase(e)
	run_kills += 1
	var mult := 1.0 + 0.25 * float(chain)
	var gained := GameState.add_xp(int(float(e.exp_reward) * mult))
	if gained > 0 and player != null and not player.dead:
		player.on_level_up()
		hud.banner("LEVEL UP!", "Lv.%d%s" % [GameState.level, "  — 마을의 전직의 전당에서 2차 전직 가능!" if GameState.can_advance() else ""], 2.0)
	if player != null:
		player.on_kill()
	var g: int = e.gold_reward
	var pieces := clampi(g / 6, 1, 5)
	for k in pieces:
		drop_pickup("gold", e.position, maxi(1, g / pieces), "")
	if randf() < 0.1:
		drop_pickup("item", e.position, 1, DB.QUICK_ORDER.pick_random())
	if e == boss:
		_on_boss_dead()


func _on_boss_dead() -> void:
	finished = true
	boss = null
	locked = false
	for c in world.get_children():
		if c is Enemy and not c.dead:
			c.die({}, null)
		if c is Pickup:
			c.magnet = true
	for k in 3:
		drop_pickup("treasure", player.position + Vector2(80.0 + float(k) * 40.0, 0), 1, "")
	slow_left = 1.5
	hud.banner("STAGE CLEAR", "%s — %s" % [sdata["name"], rdata["name"]], 3.0)
	GameState.mark_cleared(stage_idx, route)
	get_tree().create_timer(2.8, true, false, true).timeout.connect(_show_results)


func _show_results() -> void:
	if modal != null:
		modal.close()
	var mult := 1.0 + 0.25 * float(chain)
	var gold := int(float(run_gold) * mult)
	var lines: Array = [
		"처치한 적  %d" % run_kills,
		"획득 골드  %d G%s" % [gold, "  (연속 진행 보너스 x%.2f)" % mult if chain > 0 else ""],
		"미감정 보물  %d개  — 마을 상점에서 감정할 수 있다" % run_treasure,
	]
	var buttons: Array = [["마을로 귀환", "town"]]
	var nxt := stage_idx + 1
	if nxt < DB.STAGES.size():
		lines.append("")
		lines.append("마을에 들르지 않고 다음 스테이지로 연속 진행하면 보상 배율이 x%.2f로 오른다. (HP·MP 회복 없음)" % (mult + 0.25))
		var ns: Dictionary = DB.STAGES[nxt]
		buttons.append(["연속 진행: %s — 루트 A" % ns["name"], "next_A"])
		if GameState.route_unlocked(nxt, "B"):
			buttons.append(["연속 진행: %s — 루트 B" % ns["name"], "next_B"])
	else:
		lines.append("")
		lines.append("광월의 밤이 잠시 걷혔다… 하지만 붉은 달은 다시 떠오른다.")
	_open_modal("dialog", {"title": "스테이지 클리어", "lines": lines, "buttons": buttons}, false)


func _bank_run(gold_ratio: float, keep_treasure: bool) -> void:
	var mult := 1.0 + 0.25 * float(chain)
	GameState.gold += int(float(run_gold) * mult * gold_ratio)
	if keep_treasure:
		GameState.treasures += run_treasure
	run_gold = 0
	run_treasure = 0


func on_player_dead() -> void:
	if dead_handled:
		return
	dead_handled = true
	finished = true
	slow_left = 1.5
	hud.banner("쓰러졌다…", "", 2.4)
	get_tree().create_timer(2.4, true, false, true).timeout.connect(_show_death)


func _show_death() -> void:
	if modal != null:
		modal.close()
	_open_modal("dialog", {"title": "패배", "lines": [
		"붉은 달 아래 의식이 멀어진다…",
		"이번 출정에서 얻은 골드의 절반과 미감정 보물을 잃는다.",
	], "buttons": [["같은 스테이지 재도전", "retry"], ["마을로 귀환", "town_lost"]]}, false)


# ------------------------------------------------------------- 메뉴 ----
func _open_modal(kind: String, data: Dictionary = {}, closable: bool = true, stock: Array = []) -> MenuPanel:
	var m := MenuPanel.new()
	m.kind = kind
	m.stock = stock
	m.data = data
	m.closable = closable
	m.player = player
	m.stage_ref = self
	m.closed.connect(_on_modal_closed)
	m.action.connect(_on_modal_action)
	modal = m
	player.input_locked = true
	ui.add_child(m)
	return m


func _open_pause() -> void:
	get_tree().paused = true
	Engine.time_scale = 1.0
	_open_modal("pause")


func _open_peddler() -> void:
	_open_modal("stage_peddler", npc_data, true, npc_stock)


func _on_modal_closed() -> void:
	modal = null
	get_tree().paused = false
	if player != null:
		player.set_deferred("input_locked", false)


func _on_modal_action(id: String) -> void:
	match id:
		"town":
			_bank_run(1.0, true)
			GameState.chain = 0
			GameState.carry_hp = -1.0
			GameState.roll_peddler()
			GameState.save_game()
			GameState.goto("town", {"from_stage": true})
		"next_A", "next_B":
			_bank_run(1.0, true)
			GameState.chain = chain + 1
			GameState.carry_hp = player.hp / player.max_hp
			GameState.carry_mp = player.mp / player.max_mp
			GameState.save_game()
			GameState.goto("stage", {"stage": stage_idx + 1, "route": id.substr(5, 1)})
		"retry":
			_bank_run(0.5, false)
			GameState.chain = 0
			GameState.carry_hp = -1.0
			GameState.save_game()
			GameState.goto("stage", {"stage": stage_idx, "route": route})
		"town_lost", "abandon":
			_bank_run(0.5, false)
			GameState.chain = 0
			GameState.carry_hp = -1.0
			GameState.roll_peddler()
			GameState.save_game()
			GameState.goto("town", {"from_stage": true})
