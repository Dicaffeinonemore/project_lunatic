class_name Boss
extends Enemy
## 보스: 패턴(smash, charge, summon, orb_fan, teleport, curse_aoe, slash_wave, pounce),
## 슈퍼아머 + 경직(스태거) 게이지, HP 50% 이하 광폭화.

var moves: Array = []
var move_cd := 1.8
var stagger := 0.0
var stagger_max := 300.0
var phase2 := false
var mv := ""
var mv_t := 0.0
var mv_step := 0
var mv_mark := 0.0
var summon_id := ""
var boss_name := ""
var charge_dir := 1.0
var land_target := Vector2.ZERO


func setup(id: String, d: Dictionary, mul: float) -> void:
	super.setup(id, d, mul)
	moves = d.get("moves", ["smash"])
	summon_id = d.get("summon", "")
	boss_name = d.get("name", "보스")
	stagger_max = max_hp * 0.12
	grabbable = false
	super_armor = true
	radius = 17.0 * size
	height = 84.0 * size


func can_launch() -> bool:
	return false


func can_knockdown() -> bool:
	return false


func modify_incoming(dmg: float, _info: Dictionary, _src) -> float:
	return dmg * (1.3 if knocked_down else 1.0)


func take_hit(info: Dictionary, src) -> bool:
	var r := super.take_hit(info, src)
	if frozen > 0.8:
		frozen = 0.8  # 보스는 빙결 저항
	return r


func on_damaged(dmg: float, info: Dictionary, src) -> void:
	if mv == "":
		super.on_damaged(dmg, info, src)  # 패턴 중에는 방향 고정
	var w := 1.5 if (info.get("knockdown", false) or float(info.get("launch", 0.0)) > 0.0) else 1.0
	if not knocked_down:
		stagger += dmg * w
		if stagger >= stagger_max:
			stagger = 0.0
			knocked_down = true
			downtime = 2.2
			mv = ""
			vel = Vector2.ZERO
			modulate.a = 1.0
			if stage != null:
				stage.spawn_fx("text", position + Vector2(0, -height - 40), {"text": "경직!", "color": Color(1.0, 0.85, 0.4), "size": 26})
				stage.add_shake(8.0)
	if not phase2 and hp < max_hp * 0.5 and hp > 0.0:
		phase2 = true
		speed *= 1.2
		if stage != null:
			stage.spawn_fx("text", position + Vector2(0, -height - 60), {"text": "광폭화", "color": Color(1.0, 0.25, 0.2), "size": 28})
			stage.flash_screen(Color(0.8, 0.0, 0.0, 0.25))


func on_grabbed() -> void:
	mv = ""
	modulate.a = 1.0


func die(info: Dictionary, src) -> void:
	modulate.a = 1.0
	super.die(info, src)


func run_ai(delta: float) -> void:
	var p = stage.player
	if p == null or p.dead:
		vel = Vector2.ZERO
		return
	var dx: float = p.position.x - position.x
	var dy: float = p.position.y - position.y
	if mv == "":
		facing = 1 if dx > 0.0 else -1
		move_cd -= delta
		var want := Vector2(p.position.x - signf(dx) * 190.0, p.position.y)
		var to: Vector2 = want - position
		if to.length() > 24.0:
			vel = to.normalized() * speed
			vel.y *= 0.8
		else:
			vel = Vector2.ZERO
		if move_cd <= 0.0:
			_choose_move(absf(dx), absf(dy))
	else:
		mv_t += delta
		_run_move(p, dx, dy, delta)


func _choose_move(adx: float, ady: float) -> void:
	var cands: Array = []
	for m in moves:
		match m:
			"smash":
				if adx < 240.0 and ady < 50.0:
					cands.append(m)
					cands.append(m)
			"summon":
				if summon_id != "" and stage.alive_enemies() < 4:
					cands.append(m)
			"charge", "slash_wave":
				if ady < 60.0 and adx > 140.0:
					cands.append(m)
			_:
				cands.append(m)
	if cands.is_empty():
		move_cd = 0.3
		return
	mv = cands.pick_random()
	mv_t = 0.0
	mv_step = 0
	vel = Vector2.ZERO


func _end_move() -> void:
	mv = ""
	modulate.a = 1.0
	move_cd = randf_range(1.0, 1.7) * (0.6 if phase2 else 1.0)
	vel = Vector2.ZERO


func _run_move(p, dx: float, dy: float, delta: float) -> void:
	var fdir := float(facing)
	match mv:
		"smash":
			vel = Vector2.ZERO
			var wind := 0.55 if phase2 else 0.75
			if mv_step == 0 and mv_t >= wind:
				mv_step = 1
				var r := 80.0 * size
				stage.hit_box(self, position + Vector2(fdir * r * 0.6, 0.0), r * 0.6 + 10.0, 50.0, -10.0, 260.0,
					{"dmg": atk * 1.4, "knockdown": true, "kb": 420.0, "dir": fdir}, [])
				stage.spawn_fx("ring", position + Vector2(fdir * r, 0.0), {"radius": 150.0, "color": Color(1.0, 0.4, 0.3)})
				stage.add_shake(10.0)
			if mv_t >= wind + 0.7:
				_end_move()
		"charge":
			if mv_step == 0:
				vel = Vector2(0.0, clampf(dy * 3.0, -220.0, 220.0))
				if mv_t >= 0.6:
					mv_step = 1
					charge_hit = false
					charge_dir = fdir
					mv_mark = mv_t
			elif mv_step == 1:
				vel = Vector2(charge_dir * (1050.0 if phase2 else 900.0), 0.0)
				if not charge_hit and absf(dx) < radius + p.radius + 16.0 and absf(dy) < 40.0 and p.z < 60.0:
					charge_hit = true
					p.take_hit({"dmg": atk * 1.2, "knockdown": true, "kb": 520.0, "dir": charge_dir}, self)
				var at_edge: bool = (charge_dir > 0.0 and position.x > stage.room_right - 80.0) or (charge_dir < 0.0 and position.x < stage.room_left + 80.0)
				if mv_t - mv_mark >= 0.8 or at_edge:
					mv_step = 2
					mv_mark = mv_t
					if at_edge:
						stage.add_shake(6.0)
			else:
				vel = vel.move_toward(Vector2.ZERO, 3000.0 * delta)
				if mv_t - mv_mark >= 0.7:
					_end_move()
		"summon":
			vel = Vector2.ZERO
			if mv_step == 0 and mv_t >= 0.8:
				mv_step = 1
				stage.summon_adds(summon_id, 2)
				stage.spawn_fx("ring", position, {"radius": 120.0, "color": Color(0.6, 0.2, 0.8)})
			if mv_t >= 1.4:
				_end_move()
		"orb_fan":
			vel = Vector2.ZERO
			if mv_step == 0 and mv_t >= 0.6:
				mv_step = 1
				var n := 7 if phase2 else 5
				for i in n:
					var vy := (float(i) - float(n - 1) * 0.5) * 85.0
					var pr = stage.spawn_proj("dark_orb", position + Vector2(fdir * 40.0, 0.0), 70.0 * size * 0.6,
						Vector2(fdir * 420.0, vy), {"dmg": atk * 0.9, "kb": 160.0, "stun": 0.4}, team, self)
					pr.life = 2.2
			if mv_t >= 1.2:
				_end_move()
		"teleport":
			if mv_step == 0:
				vel = Vector2.ZERO
				invuln = 0.1
				modulate.a = clampf(1.0 - mv_t / 0.4, 0.05, 1.0)
				if mv_t >= 0.4:
					mv_step = 1
					position = stage.clamp_pos(p.position + Vector2(-float(p.facing) * 140.0, 0.0), self)
					facing = 1 if p.position.x > position.x else -1
					stage.spawn_fx("ring", position, {"radius": 90.0, "color": Color(0.6, 0.2, 0.9)})
			elif mv_step == 1:
				modulate.a = clampf((mv_t - 0.4) / 0.3, 0.05, 1.0)
				if mv_t >= 0.75:
					mv_step = 2
					modulate.a = 1.0
					stage.hit_box(self, position + Vector2(fdir * 70.0, 0.0), 80.0, 40.0, -10.0, 220.0,
						{"dmg": atk, "kb": 300.0, "stun": 0.5, "dir": fdir}, [])
					stage.spawn_fx("slash", position + Vector2(fdir * 30.0, -height * 0.5), {"facing": facing, "radius": 120.0, "arc": "h", "color": Color(0.8, 0.3, 1.0)})
			elif mv_t >= 1.3:
				_end_move()
		"curse_aoe":
			vel = Vector2.ZERO
			if mv_step == 0 and mv_t >= 0.5:
				mv_step = 1
				var offs := [-300.0, -150.0, 0.0, 150.0, 300.0] if phase2 else [-160.0, 0.0, 160.0]
				for o in offs:
					var c: Vector2 = p.position + Vector2(o, randf_range(-30.0, 30.0))
					stage.delayed_aoe(c, 82.0, 0.9, {"dmg": atk * 1.3, "knockdown": true, "kb": 260.0}, team, self, "dark")
			if mv_t >= 1.1:
				_end_move()
		"slash_wave":
			vel = Vector2.ZERO
			if mv_step == 0 and mv_t >= 0.55:
				mv_step = 1
				var w = stage.spawn_proj("wave", position + Vector2(fdir * 50.0, 0.0), 0.0, Vector2(fdir * 650.0, 0.0),
					{"dmg": atk * 1.1, "knockdown": true, "kb": 360.0}, team, self)
				w.pierce = true
				w.life = 1.6
				w.radius = 30.0
				stage.add_shake(5.0)
			if mv_t >= 1.1:
				_end_move()
		"pounce":
			if mv_step == 0:
				vel = Vector2.ZERO
				if mv_t >= 0.45:
					mv_step = 1
					land_target = p.position
					vz = 1100.0
					z = 1.0
					vel = (land_target - position) / 1.0
			elif mv_step == 1:
				if z <= 0.0 and vz == 0.0:
					_pounce_impact()
			else:
				vel = Vector2.ZERO
				if mv_t - mv_mark >= 0.7:
					_end_move()
		_:
			_end_move()


func _on_land() -> void:
	super._on_land()
	if mv == "pounce" and mv_step == 1:
		_pounce_impact()


func _pounce_impact() -> void:
	mv_step = 2
	mv_mark = mv_t
	vel = Vector2.ZERO
	stage.aoe(position, 140.0, {"dmg": atk * 1.3, "knockdown": true, "kb": 360.0}, team, self)
	stage.spawn_fx("ring", position, {"radius": 140.0, "color": Color(1.0, 0.5, 0.3)})
	stage.add_shake(12.0)


func _arm_pose() -> float:
	match mv:
		"smash":
			return -2.3 if mv_step == 0 else 1.3
		"charge":
			return 1.2
		"summon", "curse_aoe", "orb_fan":
			return -1.5 if mv_step == 0 else -0.4
		"teleport":
			return -1.8 if mv_step < 2 else 1.2
		"slash_wave":
			return -2.2 if mv_step == 0 else 1.2
	return 0.7 + sin(walk_phase) * 0.12


func draw_body() -> void:
	var telegraph := mv != "" and mv_step == 0
	if telegraph:
		var a := 0.12 + 0.08 * sin(Time.get_ticks_msec() * 0.025)
		draw_circle(Vector2(0, -z - height * 0.5), height * 0.55, Color(1.0, 0.15, 0.1, a))
	draw_circle(Vector2(0, -z - height * 0.5), height * 0.62, Color(0.5, 0.0, 0.1, 0.07 + (0.06 if phase2 else 0.0)))
	super.draw_body()
	if mv == "charge" and mv_step == 0 or mv == "pounce" and mv_step == 0:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.03)
		draw_circle(Vector2(0, -z - height - 22.0), 7.0, Color(1.0, 0.25, 0.15, 0.6 + 0.4 * pulse))
