class_name BmkHeroMoves
extends RefCounted

const GRIP_STATES := ["grab_hold", "grab_strike", "grab_throw"]
const HOLD_TICKS := 20
const STRIKE_TICKS := 32
const THROW_TICKS := 38
const TRAP_PLACE := 32
const TRAP_FINISH := 50
const TRAP_LIFE := 8000.0


static func try_grab(s: BmkSimulation, dx: int, dy: int) -> bool:
	var p := s.player
	if p.z > 0.0 or p.vz != 0.0 or (dx == 0 and dy == 0): return false
	var target: BmkActorState
	var nearest := INF
	for e: BmkActorState in s.enemies:
		if (e is BmkStageActor and (e as BmkStageActor).boss) or e.training or e.z > 0.0 or not s.combat.can_hit(e): continue
		if e.st not in ["chase", "rec", "hurt", "wind", "act"]: continue
		var offset := Vector2(e.x - p.x, e.y - p.y)
		var reach := (10.8 if p.is_viesa() else 12.0) + e.hw + 2.0
		if absf(offset.x) > reach or absf(offset.y) > 13.0 or offset.dot(Vector2(dx, dy)) < 0.0: continue
		var distance := absf(offset.x) + absf(offset.y)
		if distance < nearest:
			nearest = distance
			target = e
	if target == null: return false
	if target.x != p.x: p.face = 1 if target.x > p.x else -1
	p.x = clampf(p.x, s.cam_x + 20.0, minf(s.cam_x + 620.0, s.stage_length - 20.0))
	p.y = clampf(p.y, s.walk_top + 10.0, 500.0)
	p.held_enemy = target
	p.st = "grab_hold"
	p.t = 0
	p.walk = false
	p.running = false
	p.combo = 0
	p.combo_t = 0
	p.buf = 0.0
	p.dash_grace = 0
	hold(p, target)
	return true


static func hold(p: BmkActorState, e: BmkActorState) -> void:
	e.x = p.x + p.face * (e.hw + 10)
	e.y = p.y + 1
	e.st = "player_held"
	e.face = -p.face
	e.walk = false
	e.vx = 0.0
	e.vz = 0.0
	e.t = 0
	e.pat = ""
	e.mv = null
	if e is BmkStageActor: (e as BmkStageActor).dive = null


static func release(p: BmkActorState) -> void:
	var e := p.held_enemy
	if e != null and e.st == "player_held":
		e.st = "rec"
		e.t = 0
		e.recovery_t = 24
		e.inv = 12
	p.held_enemy = null


static func step_grab(s: BmkSimulation) -> bool:
	var p := s.player
	if p.st not in GRIP_STATES:
		if p.held_enemy != null: release(p)
		return false
	s.input.dash_request = 0
	var e := p.held_enemy
	if e != null and (e.st != "player_held" or not s.enemies.has(e)):
		p.held_enemy = null
	if p.held_enemy == null and p.st != "grab_throw":
		p.st = "free"
		p.t = 0
		return true
	p.t += 1
	if p.st == "grab_hold":
		var attack := s.input.hit(["KeyH", "KeyJ"]) if p.is_viesa() else s.input.hit(["KeyJ", "KeyZ"])
		if not attack: return true
		p.throw_dir = Vector2(
			int(s.input.down(["ArrowRight", "KeyD"])) - int(s.input.down(["ArrowLeft", "KeyA"])),
			int(s.input.down(["ArrowDown", "KeyS"])) - int(s.input.down(["ArrowUp", "KeyW"]))
		)
		p.st = "grab_strike" if p.throw_dir == Vector2.ZERO else "grab_throw"
		p.t = 0
		s.sound("swing", 1)
		return true
	var throwing := p.st == "grab_throw"
	var impact_tick := 24 if throwing else (23 if p.is_viesa() else 14)
	if p.held_enemy != null and p.t == impact_tick:
		var damage := s.js_round(s.data.attack("c1").damage * (1.8 if throwing else 1.0) * (1.5 if p.buff > 0 else 1.0))
		s.combat.damage_enemy(s, e, damage, throwing, 2 if throwing else 1, false, "grabThrow" if throwing else "grabStrike")
		p.sp = minf(100.0, p.sp + (8.0 if throwing else 5.0))
		if throwing:
			e.vx = p.throw_dir.x * 10.0
			e.throw_depth = p.throw_dir.y * 5.0
			e.vz = 6.0
			e.hit_direction = int(p.throw_dir.x) if p.throw_dir.x != 0.0 else p.face
			p.held_enemy = null
		elif e.st != "dead":
			hold(p, e)
		else:
			p.held_enemy = null
	if p.t >= (THROW_TICKS if throwing else STRIKE_TICKS):
		p.st = "free" if p.held_enemy == null else "grab_hold"
		p.t = 0 if p.held_enemy == null else HOLD_TICKS
	return true


static func step_enemy(s: BmkSimulation, e: BmkActorState) -> bool:
	if e.st == "player_held":
		e.flash = maxi(0, e.flash - 1)
		return true
	if e.throw_depth != 0.0:
		e.y = clampf(e.y + e.throw_depth, s.walk_top + 10.0, 500.0)
		e.throw_depth = e.throw_depth * 0.91 if e.z > 0.0 or e.vz > 0.0 else 0.0
	return false


static func place_trap(s: BmkSimulation) -> void:
	var p := s.player
	var trap := BmkProjectileState.new()
	trap.kind = "viesa_trap"
	trap.seq = s.next_hazard_seq()
	trap.x = clampf(p.x + p.face * 36.0, s.cam_x + 14.0, minf(s.stage_length, s.cam_x + 640.0) - 14.0)
	trap.y = p.y
	trap.damage = s.js_round(30.0 * (1.5 if p.buff > 0 else 1.0))
	s.hazards.append(trap)


static func update_trap(s: BmkSimulation, trap: BmkProjectileState) -> void:
	if trap.dead: return
	if trap.age > TRAP_LIFE:
		trap.dead = true
		return
	for e: BmkActorState in s.enemies:
		if not s.combat.can_hit(e) or e.z > 4.0 or absf(e.x - trap.x) > 34.0 or absf(e.y - trap.y) > 18.0: continue
		trap.dead = true
		s.combat.damage_enemy(s, e, trap.damage, true, 2, false, "viesaTrap", "viesaSkill")
		s.player.sp = minf(100.0, s.player.sp + 7.0)
		s.impact(trap.x, trap.y, 4, 2)
		return
