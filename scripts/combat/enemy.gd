class_name Enemy
extends Actor
## 일반 적 AI: melee(근접), ranged(궁수), caster(장판 마법), brute(거구·돌진).
## 동시에 공격하는 적 수는 스테이지의 '공격 토큰'으로 제한해 공정한 난전을 만든다.

var data: Dictionary = {}
var eid := ""
var ai := "melee"
var reach := 80.0
var attack_cd := 1.5
var cd_timer := 1.0
var mode := "approach"
var mode_t := 0.0
var has_token := false
var exp_reward := 10
var gold_reward := 5
var guard := 0.0
var offset_pref := Vector2.ZERO
var weapon := "claw"
var size := 1.0
var aim := Vector2.ZERO
var charge_hit := false
var guarded_t := 0.0


func setup(id: String, d: Dictionary, mul: float) -> void:
	eid = id
	data = d
	team = 1
	max_hp = float(d["hp"]) * mul
	hp = max_hp
	atk = float(d["atk"]) * (1.0 + (mul - 1.0) * 0.7)
	defense = float(d.get("def", 0)) * mul
	speed = float(d["speed"]) * randf_range(0.9, 1.1)
	ai = d.get("ai", "melee")
	reach = float(d.get("reach", 80.0))
	attack_cd = float(d.get("cd", 1.5))
	cd_timer = randf_range(0.6, 1.6)
	exp_reward = int(float(d.get("exp", 10)) * mul)
	gold_reward = int(float(d.get("gold", 5)) * mul)
	undead = d.get("undead", false)
	grabbable = d.get("grabbable", true)
	super_armor = d.get("armor", false)
	size = float(d.get("size", 1.0))
	radius = 20.0 * size
	height = 86.0 * size
	guard = float(d.get("guard", 0.0))
	weapon = d.get("weapon", "claw")
	offset_pref = Vector2(randf_range(-40, 40), randf_range(-30, 30))


func can_launch() -> bool:
	return not bool(data.get("armor", false))


func on_grabbed() -> void:
	_cancel_attack()


func _cancel_attack() -> void:
	if mode != "approach":
		mode = "approach"
	if has_token and stage != null:
		stage.release_token(self)
	has_token = false


func modify_incoming(dmg: float, info: Dictionary, _src) -> float:
	if guard > 0.0 and mode == "approach" and not airborne and not knocked_down and frozen <= 0.0:
		var dir: float = info.get("dir", 1.0)
		if int(signf(dir)) == -facing and randf() < 0.55:
			guarded_t = 0.35
			if stage != null:
				stage.spawn_fx("text", position + Vector2(0, -height - 30), {"text": "방어", "color": Color(0.7, 0.8, 1.0), "size": 16})
			return dmg * (1.0 - guard)
	return dmg


func on_damaged(_dmg: float, _info: Dictionary, src) -> void:
	if src != null and is_instance_valid(src) and not is_prop:
		var dx: float = src.position.x - position.x
		if absf(dx) > 2.0:
			facing = 1 if dx > 0.0 else -1


func apply_reaction(info: Dictionary, src) -> void:
	if guarded_t > 0.0 and not info.get("knockdown", false) and float(info.get("launch", 0.0)) <= 0.0:
		knock.x = float(info.get("dir", 1.0)) * float(info.get("kb", 100.0)) * 0.4
		return
	super.apply_reaction(info, src)


func die(info: Dictionary, src) -> void:
	_cancel_attack()
	super.die(info, src)


func _physics_process(delta: float) -> void:
	_tick_status(delta)
	if guarded_t > 0.0:
		guarded_t -= delta
	moving = false
	if dead:
		vel = Vector2.ZERO
		physics_common(delta)
		return
	if grabbed_by != null:
		if not is_instance_valid(grabbed_by) or grabbed_by.dead:
			grabbed_by = null
		else:
			queue_redraw()
			return
	if frozen > 0.0:
		frozen -= delta
		vel = Vector2.ZERO
		physics_common(delta)
		return
	if airborne:
		vel = Vector2.ZERO
		_thrown_check(delta)
		physics_common(delta)
		return
	if knocked_down:
		vel = Vector2.ZERO
		downtime -= delta
		if downtime <= 0.0:
			knocked_down = false
			invuln = 0.4
		physics_common(delta)
		return
	if hitstun > 0.0:
		hitstun -= delta
		vel = Vector2.ZERO
		_cancel_attack()
		physics_common(delta)
		return
	run_ai(delta)
	if vel.length() > 5.0:
		moving = true
		walk_phase += delta * (14.0 if data.get("beast", false) else 10.0)
	physics_common(delta)


func _thrown_check(delta: float) -> void:
	if thrown <= 0.0 or stage == null:
		return
	thrown -= delta
	for o in stage.get_team(team):
		if o == self or o.dead or o.is_prop or throw_hits.has(o):
			continue
		if absf(o.position.x - position.x) < radius + o.radius + 6.0 and absf(o.position.y - position.y) < 34.0 and o.z < z + 70.0:
			var info := throw_info.duplicate()
			info["dir"] = signf(knock.x) if knock.x != 0.0 else 1.0
			throw_hits.append(o)
			if o.take_hit(info, stage.player) and stage.player != null:
				stage.player.register_hits([o], info, true)


func run_ai(delta: float) -> void:
	var p = stage.player
	if p == null or p.dead:
		vel = Vector2.ZERO
		mode = "approach"
		return
	cd_timer -= delta
	mode_t -= delta
	var dx: float = p.position.x - position.x
	var dy: float = p.position.y - position.y
	match mode:
		"approach":
			match ai:
				"ranged", "caster":
					_ai_ranged(p, dx, dy)
				_:
					_ai_melee(p, dx, dy)
		"windup":
			vel = Vector2.ZERO
			if mode_t <= 0.0:
				_strike(p)
		"recover":
			vel = Vector2.ZERO
			if mode_t <= 0.0:
				mode = "approach"
		"charge_wind":
			vel = Vector2(0.0, clampf(dy * 2.0, -120.0, 120.0))
			if mode_t <= 0.0:
				mode = "charge"
				mode_t = 0.75
				charge_hit = false
		"charge":
			vel = Vector2(float(facing) * speed * 5.0, 0.0)
			if not charge_hit and absf(dx) < radius + p.radius + 12.0 and absf(dy) < 32.0 and p.z < 40.0:
				charge_hit = true
				p.take_hit({"dmg": atk * 1.1, "knockdown": true, "kb": 420.0, "dir": float(facing)}, self)
			if mode_t <= 0.0:
				mode = "recover"
				mode_t = 0.8
				stage.release_token(self)
				has_token = false
				cd_timer = attack_cd


func _ai_melee(p, dx: float, dy: float) -> void:
	facing = 1 if dx > 0.0 else -1
	var engage: bool = has_token or stage.can_take_token()
	var side := -1.0 if dx > 0.0 else 1.0
	var want := Vector2.ZERO
	if engage:
		want = Vector2(p.position.x + side * (reach * 0.7 + p.radius), p.position.y + offset_pref.y * 0.25)
	else:
		want = Vector2(p.position.x + side * (230.0 + absf(offset_pref.x) * 2.0), p.position.y + offset_pref.y * 3.0)
	var to: Vector2 = want - position
	if to.length() > 10.0:
		vel = to.normalized() * speed
		vel.y *= 0.7
	else:
		vel = Vector2.ZERO
	# 거구: 멀리 있으면 돌진
	if ai == "brute" and cd_timer <= 0.0 and absf(dx) > 260.0 and absf(dx) < 700.0 and absf(dy) < 40.0 and randf() < 0.02:
		if stage.take_token(self):
			has_token = true
			mode = "charge_wind"
			mode_t = 0.6
			return
	if cd_timer <= 0.0 and absf(dx) <= reach + p.radius and absf(dy) < 24.0 and p.z < 70.0:
		if has_token or stage.take_token(self):
			has_token = true
			mode = "windup"
			mode_t = float(data.get("windup", 0.45))
			vel = Vector2.ZERO


func _ai_ranged(p, dx: float, dy: float) -> void:
	facing = 1 if dx > 0.0 else -1
	var side := -1.0 if dx > 0.0 else 1.0
	var desire := 420.0 if ai == "ranged" else 380.0
	var want := Vector2(p.position.x + side * desire, p.position.y + (0.0 if ai == "ranged" else offset_pref.y))
	if absf(dx) < 170.0:
		want.x = position.x + side * 200.0
	var to: Vector2 = want - position
	if to.length() > 14.0:
		vel = to.normalized() * speed
		vel.y *= 0.75
	else:
		vel = Vector2.ZERO
	var aligned := absf(dy) < 30.0 if ai == "ranged" else true
	if cd_timer <= 0.0 and aligned and absf(dx) < reach and absf(dx) > 110.0:
		mode = "windup"
		mode_t = float(data.get("windup", 0.5))
		aim = p.position
		vel = Vector2.ZERO


func _strike(p) -> void:
	match ai:
		"ranged":
			var pr = stage.spawn_proj("enemy_arrow", position + Vector2(float(facing) * 26.0, 0.0), 52.0 * size,
				Vector2(float(facing) * 640.0, 0.0), {"dmg": atk, "kb": 120.0, "stun": 0.35}, team, self)
			pr.life = 1.4
		"caster":
			stage.delayed_aoe(aim, 78.0, 0.9, {"dmg": atk * 1.2, "knockdown": true, "kb": 220.0}, team, self, "dark")
		_:
			var heavy := ai == "brute"
			var info := {"dmg": atk, "kb": 260.0 if heavy else 150.0, "stun": 0.4, "knockdown": heavy, "dir": float(facing)}
			if data.has("lunge"):
				knock = Vector2(float(facing) * float(data["lunge"]), 0.0)
			stage.hit_box(self, position + Vector2(float(facing) * reach * 0.5, 0.0), reach * 0.5 + 8.0, 28.0, z, z + height, info, [])
			stage.spawn_fx("slash", position + Vector2(float(facing) * 20.0 * size, -height * 0.55),
				{"facing": facing, "radius": reach * 0.7, "arc": "h", "color": Color(1.0, 0.3, 0.25)})
			if heavy:
				stage.add_shake(5.0)
	mode = "recover"
	mode_t = 0.45
	if has_token:
		stage.release_token(self)
	has_token = false
	cd_timer = attack_cd * randf_range(0.8, 1.4)


func _arm_pose() -> float:
	match mode:
		"windup":
			if ai == "ranged":
				return 0.0
			if ai == "caster":
				return -1.4
			return -1.9
		"recover":
			return 1.1 if ai != "ranged" else 0.0
		"charge_wind", "charge":
			return 1.2
	if ai == "ranged":
		return 0.3
	return 0.7 + sin(walk_phase) * 0.15


func draw_body() -> void:
	var o := fig_common()
	o["pos"] = Vector2(0, -z)
	o["scale"] = size
	o["body"] = data["color"]
	o["trim"] = data.get("trim", Color(0.4, 0.38, 0.36))
	o["skin"] = data.get("skin", Color(0.55, 0.5, 0.45))
	o["head"] = data.get("head", "bare")
	o["weapon"] = weapon
	o["eyes"] = data.get("eyes", Color(1.0, 0.15, 0.1))
	o["bulk"] = data.get("bulk", 1.0)
	o["walk"] = walk_phase
	o["amp"] = 1.0 if moving else 0.0
	o["crouch"] = float(data.get("crouch", 0.0)) + (0.3 if mode == "charge_wind" else 0.0)
	o["lean"] = float(data.get("lean", 0.0)) + (0.6 if mode == "charge" else 0.0)
	o["arm"] = _arm_pose()
	o["pull"] = 1.0 if mode == "windup" and ai == "ranged" else 0.0
	o["orb"] = data.get("eyes", Color(0.6, 0.4, 1.0))
	if knocked_down or (dead and z <= 0.5):
		o["rot"] = -float(facing) * PI * 0.5
		o["pos"] = Vector2(float(facing) * 42.0 * size, -z - 4.0)
		if data.get("beast", false):
			o["rot"] = PI * 0.1 * float(facing)
			o["pos"] = Vector2(0, -z + 8.0)
	elif airborne:
		o["rot"] = -float(facing) * (0.5 + 0.15 * float(juggle))
	if mode == "windup" or mode == "charge_wind":
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
		o["flash"] = maxf(float(o["flash"]), 0.15 * pulse)
		draw_circle(Vector2(0, -z - height - 18.0), 5.0, Color(1.0, 0.25, 0.15, 0.6 + 0.4 * pulse))
	if data.get("beast", false):
		Fig.beast(self, o)
	else:
		Fig.humanoid(self, o)
