class_name Player
extends Actor
## 플레이어: 기본 공격 콤보, 띄우기(에어본), 공중 공격, 잡기/던지기, 대시, 스킬(MP), 퀵슬롯 아이템.

const ACTIONS := ["attack", "jump", "grab", "launch", "dash", "skill1", "skill2", "skill3", "slot_prev", "slot_next", "slot_use"]
const ARMORED_SKILLS := ["w_whirl", "bz_frenzy", "b_charge", "jg_quake", "b_slam", "ex_execute"]

var cls_id := "warrior"
var cdata: Dictionary = {}
var stats: Dictionary = {}
var max_mp := 60.0
var mp := 60.0
var mp_regen := 2.0
var crit := 0.05
var passive := ""
var skills: Array = []
var cooldowns: Dictionary = {}
var peaceful := false
var input_locked := false
var buf: Dictionary = {}

var act := ""
var act_t := 0.0
var act_dur := 0.0
var act_data: Dictionary = {}
var act_hit := false
var hit_list: Array = []
var combo_step := 0
var combo_next := 0
var combo_window := 0.0
var combo_buffer := false
var air_attacks := 0
var held = null
var pummels := 0
var item_cd := 0.0
var armor_buff := 0.0
var combo_hits := 0
var combo_timer := 0.0
var skill_id := ""
var sk: Dictionary = {}
var anim_arm := 0.7
var crouch := 0.0
var lean := 0.0
var vis_flip := 1.0
var slot_flash := 0.0
var clock := 0.0


func setup_from_state() -> void:
	team = 0
	cls_id = GameState.class_id
	cdata = DB.CLASSES[cls_id]
	max_hp = 0.0
	refresh_stats(true)


func refresh_stats(full_heal: bool = false) -> void:
	var hp_ratio := 1.0 if max_hp <= 0.0 else hp / max_hp
	var mp_ratio := 1.0 if max_mp <= 0.0 else mp / max_mp
	stats = GameState.get_stats()
	max_hp = stats["hp"]
	max_mp = stats["mp"]
	atk = stats["atk"]
	defense = stats["def"]
	speed = stats["speed"]
	mp_regen = stats["mp_regen"]
	crit = stats["crit"]
	passive = stats["passive"]
	skills = stats["skills"]
	if full_heal:
		hp = max_hp
		mp = max_mp
	else:
		hp = max_hp * hp_ratio
		mp = max_mp * mp_ratio
	radius = 26.0 if cls_id == "bruiser" else 22.0
	height = 96.0 if cls_id == "bruiser" else 90.0


func on_level_up() -> void:
	refresh_stats(true)
	if stage != null:
		stage.spawn_fx("levelup", position, {})


# --------------------------------------------------------------- 입력 ----
func _input(event: InputEvent) -> void:
	if input_locked or peaceful or dead:
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	for a in ACTIONS:
		if event.is_action_pressed(a):
			buf[a] = 0.2


func pressed(a: String) -> bool:
	if buf.has(a):
		buf.erase(a)
		return true
	return false


func _tick_player(delta: float) -> void:
	clock += delta
	for k in cooldowns.keys():
		cooldowns[k] = maxf(0.0, float(cooldowns[k]) - delta)
	for k in buf.keys():
		buf[k] = float(buf[k]) - delta
		if float(buf[k]) <= 0.0:
			buf.erase(k)
	if input_locked:
		buf.clear()
	if not dead and not peaceful:
		mp = minf(max_mp, mp + mp_regen * delta)
	if item_cd > 0.0:
		item_cd -= delta
	if combo_window > 0.0:
		combo_window -= delta
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_hits = 0
	if armor_buff > 0.0:
		armor_buff -= delta
	if slot_flash > 0.0:
		slot_flash -= delta


# ------------------------------------------------------------- 메인 루프 ----
func _physics_process(delta: float) -> void:
	_tick_status(delta)
	_tick_player(delta)
	vis_flip = 1.0
	if peaceful:
		_peaceful_move(delta)
		physics_common(delta)
		_anim()
		return
	if dead:
		vel = Vector2.ZERO
		physics_common(delta)
		_anim()
		return
	if held != null and (not is_instance_valid(held) or held.dead):
		_release_hold(false)
	if knocked_down:
		vel = Vector2.ZERO
		downtime -= delta
		if downtime <= 0.0:
			knocked_down = false
			invuln = 1.0
			act = ""
		physics_common(delta)
		_anim()
		return
	if airborne or hitstun > 0.0:
		if hitstun > 0.0:
			hitstun -= delta
		vel = Vector2.ZERO
		physics_common(delta)
		_anim()
		return
	var mv := Vector2.ZERO
	if not input_locked:
		mv = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if pressed("slot_prev"):
		quick_cycle(-1)
	if pressed("slot_next"):
		quick_cycle(1)
	if act == "":
		_free(mv, delta)
	else:
		_update_act(mv, delta)
	physics_common(delta)
	_anim()


func _peaceful_move(delta: float) -> void:
	var mv := Vector2.ZERO
	if not input_locked:
		mv = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	vel = Vector2(mv.x * speed, mv.y * speed * 0.62)
	moving = mv.length() > 0.1
	if moving:
		walk_phase += delta * 11.0
	if mv.x > 0.1:
		facing = 1
	elif mv.x < -0.1:
		facing = -1


func _free(mv: Vector2, delta: float) -> void:
	vel = Vector2(mv.x * speed, mv.y * speed * 0.62)
	moving = mv.length() > 0.1
	if moving:
		walk_phase += delta * 11.0
	if mv.x > 0.1:
		facing = 1
	elif mv.x < -0.1:
		facing = -1
	if pressed("attack"):
		var idx := combo_next if combo_window > 0.0 else 0
		start_combo(idx, mv)
	elif pressed("launch"):
		start_attack(cdata["launcher"], "launch")
	elif pressed("jump"):
		start_jump()
	elif pressed("grab"):
		try_grab()
	elif pressed("dash"):
		start_dash(mv)
	elif pressed("skill1"):
		try_skill(0)
	elif pressed("skill2"):
		try_skill(1)
	elif pressed("skill3"):
		try_skill(2)
	elif pressed("slot_use"):
		use_quick()


func _update_act(mv: Vector2, delta: float) -> void:
	act_t += delta
	match act:
		"attack", "launch":
			_upd_attack(mv, delta)
		"jump":
			_upd_jump(mv, delta)
		"air":
			_upd_air(mv, delta)
		"grab":
			_upd_grab(mv, delta)
		"grab_miss", "throw", "item":
			vel = vel.move_toward(Vector2.ZERO, 3000.0 * delta)
			if act_t >= act_dur:
				act = ""
		"dash":
			_upd_dash(mv, delta)
		"skill":
			_upd_skill(mv, delta)
		_:
			act = ""


# ------------------------------------------------------------- 기본 공격 ----
func start_combo(idx: int, mv: Vector2) -> void:
	var combo: Array = cdata["combo"]
	if idx >= combo.size():
		idx = 0
	combo_step = idx
	if mv.x > 0.1:
		facing = 1
	elif mv.x < -0.1:
		facing = -1
	var d: Dictionary = combo[idx]
	start_attack(d, "attack")
	_auto_align(d)


func start_attack(d: Dictionary, kind: String) -> void:
	act = kind
	act_t = 0.0
	act_data = d
	act_dur = float(d.get("dur", 0.3))
	act_hit = false
	hit_list = []
	combo_buffer = false


func _auto_align(d: Dictionary) -> void:
	if stage == null:
		return
	var best = null
	var bd := 99999.0
	var rng := 620.0 if d.has("proj") else float(d.get("reach", 100.0)) + 70.0
	for t in stage.get_targets(team):
		if t.is_prop:
			continue
		var dx: float = (t.position.x - position.x) * float(facing)
		var dy: float = absf(t.position.y - position.y)
		if dx < -10.0 or dx > rng or dy > 60.0:
			continue
		if dx + dy * 2.0 < bd:
			bd = dx + dy * 2.0
			best = t
	if best != null:
		position.y = move_toward(position.y, best.position.y, 16.0)


func _upd_attack(mv: Vector2, delta: float) -> void:
	var d := act_data
	var th: float = d.get("t", 0.08)
	var lunge: float = d.get("lunge", 60.0)
	if z <= 0.0:
		if act_t <= th + 0.03:
			vel = Vector2(float(facing) * lunge * (1.0 - act_t / maxf(act_dur, 0.01)), 0.0)
		else:
			vel = vel.move_toward(Vector2.ZERO, 2400.0 * delta)
	else:
		vel = Vector2(mv.x * speed * 0.4, 0.0)
	if not act_hit and act_t >= th:
		act_hit = true
		_strike(d)
	if pressed("attack"):
		combo_buffer = true
	if act_hit and act_t >= th + 0.05:
		if act == "attack":
			if pressed("launch"):
				start_attack(cdata["launcher"], "launch")
				return
			var n: int = (cdata["combo"] as Array).size()
			if combo_buffer and combo_step + 1 < n and act_t >= th + 0.07:
				start_combo(combo_step + 1, mv)
				return
		elif act == "launch" and z > 0.0 and combo_buffer:
			start_air()
			return
		if z <= 0.0 and pressed("jump"):
			start_jump()
			return
		if pressed("dash"):
			start_dash(mv)
			return
		for i in 3:
			if pressed("skill%d" % (i + 1)):
				if try_skill(i):
					return
	if act_t >= act_dur:
		var was := act
		act = "jump" if z > 0.0 else ""
		if act == "jump":
			act_t = 0.0
			act_dur = 9.0
		if was == "attack":
			var n2: int = (cdata["combo"] as Array).size()
			combo_next = combo_step + 1 if combo_step + 1 < n2 else 0
			combo_window = 0.32 if combo_next != 0 else 0.0


func make_info(d: Dictionary, mult: float = 1.0) -> Dictionary:
	var is_crit := randf() < crit
	var dmg := atk * float(d.get("dmg", 1.0)) * mult
	if passive == "rage" and hp < max_hp * 0.5:
		dmg *= 1.3
	if is_crit:
		dmg *= 2.2 if passive == "deadeye" else 1.75
	var info := {
		"dmg": dmg, "crit": is_crit, "kb": float(d.get("kb", 100.0)), "stun": float(d.get("stun", 0.35)),
		"launch": float(d.get("launch", 0.0)), "knockdown": bool(d.get("knockdown", false)),
		"pop": float(d.get("pop", 340.0)), "dir": float(facing),
	}
	for k in ["burn", "freeze", "holy", "holy_mul", "lifesteal"]:
		if d.has(k):
			info[k] = d[k]
	if passive == "holy_guard" and not info.has("holy"):
		info["holy"] = true
		info["holy_mul"] = 1.25
	return info


func _slash_color() -> Color:
	match cls_id:
		"warrior":
			return Color(1.0, 0.9, 0.8) if passive != "rage" else Color(1.0, 0.3, 0.25)
		"bruiser":
			return Color(1.0, 0.75, 0.45)
		"mage":
			return Color(0.75, 0.6, 1.0)
	return Color(0.85, 1.0, 0.8)


func _strike(d: Dictionary) -> void:
	if d.has("proj"):
		_fire(d)
		return
	var reach: float = d.get("reach", 100.0)
	var center := position + Vector2(float(facing) * reach * 0.5, 0.0)
	var info := make_info(d)
	var zlo := z - float(d.get("zlo", 12.0))
	var zhi := z + height + float(d.get("zhi", 30.0))
	if act == "air":
		zlo = z - 60.0
		zhi = z + height + 50.0
	var hits: Array = stage.hit_box(self, center, reach * 0.5 + 8.0, float(d.get("depth", 36.0)), zlo, zhi, info, hit_list)
	stage.spawn_fx("slash", position + Vector2(float(facing) * 26.0, -z - height * 0.55),
		{"facing": facing, "radius": reach * 0.78, "arc": d.get("arc", "h"), "color": _slash_color()})
	var heavy: bool = d.get("heavy", false)
	if d.has("shock"):
		var sc := position + Vector2(float(facing) * reach * 0.8, 0.0)
		var sinfo := make_info({"dmg": 0.6, "knockdown": true, "kb": 300})
		var sh: Array = stage.aoe(sc, float(d["shock"]), sinfo, team, self)
		for h in sh:
			if not hits.has(h):
				hits.append(h)
		stage.spawn_fx("ring", sc, {"radius": float(d["shock"])})
		stage.add_shake(8.0)
	if act == "launch" and d.has("rise") and not hits.is_empty():
		vz = float(d["rise"])
		z = maxf(z, 1.0)
		air_attacks = 0
	if act == "air" and not hits.is_empty():
		vz = maxf(vz, 260.0)
	register_hits(hits, info, heavy)


func _fire(d: Dictionary) -> void:
	var spd: float = d.get("spd", 1100.0)
	var kind: String = d["proj"]
	var info := make_info(d)
	var origin := position + Vector2(float(facing) * 30.0, 0.0)
	var pz := z + 52.0
	var p = stage.spawn_proj(kind, origin, pz, Vector2(float(facing) * spd, 0.0), info, team, self)
	p.pierce = bool(d.get("pierce", false))
	p.explode = float(d.get("explode", 0.0))
	p.life = float(d.get("life", 0.9))
	if d.has("vz"):
		p.vz = float(d["vz"])
	if passive == "multishot" and kind == "arrow":
		for dy in [-24.0, 24.0]:
			var q = stage.spawn_proj(kind, origin + Vector2(0, dy), pz, Vector2(float(facing) * spd, dy * 2.2), make_info(d, 0.55), team, self)
			q.life = p.life
			q.vz = p.vz
	if z > 0.0:
		vz = maxf(vz, 140.0)


func register_hits(hits: Array, info: Dictionary, heavy: bool = false) -> void:
	if hits.is_empty():
		return
	combo_hits += hits.size()
	combo_timer = 2.2
	mp = minf(max_mp, mp + 1.2 * hits.size())
	var dmg: float = info.get("dmg", 0.0)
	if passive == "rage":
		hp = minf(max_hp, hp + dmg * 0.03 * hits.size())
	if info.has("lifesteal"):
		hp = minf(max_hp, hp + dmg * float(info["lifesteal"]) * hits.size())
	if stage != null:
		stage.hitstop(0.085 if heavy else 0.04)
		stage.add_shake(7.0 if heavy else 2.5)


func on_kill() -> void:
	if passive == "soul_drain":
		hp = minf(max_hp, hp + max_hp * 0.03)
		mp = minf(max_mp, mp + max_mp * 0.06)


# ----------------------------------------------------------- 점프 / 공중 ----
func start_jump() -> void:
	act = "jump"
	act_t = 0.0
	act_dur = 9.0
	vz = 860.0
	z = maxf(z, 1.0)
	air_attacks = 0
	if stage != null:
		stage.spawn_fx("dust", position, {})


func _upd_jump(mv: Vector2, _delta: float) -> void:
	vel = Vector2(mv.x * speed * 0.85, mv.y * speed * 0.35)
	if mv.x > 0.1:
		facing = 1
	elif mv.x < -0.1:
		facing = -1
	if pressed("attack") and air_attacks < 3:
		start_air()
	elif z <= 0.0 and vz == 0.0:
		act = ""


func start_air() -> void:
	air_attacks += 1
	start_attack(cdata["air"], "air")


func _upd_air(mv: Vector2, _delta: float) -> void:
	vel = Vector2(mv.x * speed * 0.4, 0.0)
	var d := act_data
	var th: float = d.get("t", 0.06)
	if not act_hit and act_t >= th:
		act_hit = true
		_strike(d)
	if pressed("attack"):
		combo_buffer = true
	if act_t >= act_dur:
		if z > 0.0:
			act = "jump"
			act_t = 0.0
			act_dur = 9.0
			if combo_buffer and air_attacks < 3:
				start_air()
		else:
			act = ""


func _on_land() -> void:
	if airborne:
		super._on_land()
		act = ""
		_release_hold(false)
		return
	vz = 0.0
	if act in ["jump", "air", "launch"]:
		act = ""
		air_attacks = 0
		if stage != null:
			stage.spawn_fx("dust", position, {})
	elif act == "skill":
		_skill_land()


# --------------------------------------------------------------- 잡기 ----
func grab_power() -> float:
	return float(stats.get("grab", 1.0)) * (1.6 if passive == "grab_master" else 1.0)


func try_grab() -> void:
	var best = null
	var bd := 9999.0
	for t in stage.get_targets(team):
		if t.is_prop or t.z > 20.0 or t.knocked_down or t.airborne or t is Boss:
			continue
		if not t.grabbable and passive != "grab_master":
			continue
		var dx: float = (t.position.x - position.x) * float(facing)
		var dy: float = absf(t.position.y - position.y)
		if dx < -10.0 or dx > radius + t.radius + 45.0 or dy > 30.0:
			continue
		if dx < bd:
			bd = dx
			best = t
	if best == null:
		act = "grab_miss"
		act_t = 0.0
		act_dur = 0.28
		vel = Vector2(float(facing) * 140.0, 0.0)
		return
	held = best
	best.grabbed_by = self
	best.hitstun = 0.0
	best.vel = Vector2.ZERO
	best.knock = Vector2.ZERO
	if best.has_method("on_grabbed"):
		best.on_grabbed()
	act = "grab"
	act_t = 0.0
	act_dur = 2.2
	pummels = 0
	stage.spawn_fx("hit", best.position + Vector2(0, -50), {"color": Color(1, 1, 1)})


func _upd_grab(mv: Vector2, _delta: float) -> void:
	vel = Vector2.ZERO
	if held == null or not is_instance_valid(held) or held.dead:
		_release_hold(false)
		return
	held.position = position + Vector2(float(facing) * (radius + held.radius + 2.0), 1.0)
	held.z = 18.0
	held.vz = 0.0
	held.facing = -facing
	if pressed("attack"):
		pummels += 1
		var info := make_info({"dmg": 0.5 * grab_power(), "stun": 0.0, "kb": 0.0})
		var h = held
		h.take_hit(info, self)
		register_hits([h], info)
		act_t = minf(act_t, 1.2)
		if pummels >= 3 and is_instance_valid(h) and not h.dead:
			_throw(float(facing), cls_id == "bruiser")
		return
	if pressed("grab"):
		var dir := float(facing)
		if absf(mv.x) > 0.5:
			dir = signf(mv.x)
		_throw(dir, cls_id == "bruiser" and absf(mv.x) <= 0.5)
		return
	if act_t >= act_dur:
		_release_hold(true)


func _throw(dir: float, slam: bool) -> void:
	var h = held
	_release_hold(false)
	if h == null or not is_instance_valid(h) or h.dead:
		act = ""
		return
	facing = int(dir)
	act = "throw"
	act_t = 0.0
	act_dur = 0.4
	h.position = position + Vector2(float(facing) * (radius + h.radius), 0.0)
	if slam:
		h.z = 0.0
		var info := make_info({"dmg": 2.6 * grab_power(), "knockdown": true, "kb": 200})
		h.take_hit(info, self)
		var ainfo := make_info({"dmg": 1.0 * grab_power(), "knockdown": true, "kb": 320})
		var hits: Array = stage.aoe(h.position, 130.0, ainfo, team, self)
		stage.spawn_fx("ring", h.position, {"radius": 130.0})
		stage.add_shake(12.0)
		hits.append(h)
		register_hits(hits, info, true)
	else:
		var info2 := make_info({"dmg": 1.8 * grab_power(), "launch": 520.0, "kb": 100.0})
		info2["dir"] = dir
		h.take_hit(info2, self)
		if is_instance_valid(h) and not h.dead:
			h.knock = Vector2(dir * 680.0, 0.0)
			h.thrown = 0.9
			h.throw_info = make_info({"dmg": 1.2 * grab_power(), "knockdown": true, "kb": 380.0})
			h.throw_hits = []
		register_hits([h], info2, true)


func _release_hold(break_free: bool) -> void:
	if held != null and is_instance_valid(held):
		held.grabbed_by = null
		if break_free and not held.dead:
			held.knock = Vector2(float(facing) * 260.0, 0.0)
			held.hitstun = 0.2
	held = null
	if act == "grab":
		act = ""


# --------------------------------------------------------------- 대시 ----
func start_dash(mv: Vector2) -> void:
	var dir := float(facing)
	if absf(mv.x) > 0.2:
		dir = signf(mv.x)
		facing = int(dir)
	act = "dash"
	act_t = 0.0
	act_dur = 0.24
	invuln = maxf(invuln, 0.2)
	vel = Vector2(dir * speed * 2.7, mv.y * speed * 0.8)
	if stage != null:
		stage.spawn_fx("dust", position, {})


func _upd_dash(_mv: Vector2, _delta: float) -> void:
	if pressed("attack"):
		start_attack(cdata["dash_attack"], "attack")
		combo_step = 100
		return
	if act_t >= act_dur:
		act = ""


# --------------------------------------------------------------- 스킬 ----
func try_skill(i: int) -> bool:
	if i >= skills.size():
		if stage != null and i == 2:
			stage.hud.toast("2차 전직 후 사용할 수 있습니다")
		return false
	var id: String = skills[i]
	var sd: Dictionary = DB.SKILLS[id]
	if float(cooldowns.get(id, 0.0)) > 0.0:
		return false
	if mp < float(sd["mp"]):
		stage.hud.toast("MP가 부족합니다")
		return false
	mp -= float(sd["mp"])
	cooldowns[id] = float(sd["cd"])
	act = "skill"
	skill_id = id
	act_t = 0.0
	act_dur = float(sd["dur"])
	sk = {}
	hit_list = []
	act_hit = false
	vel = Vector2.ZERO
	stage.spawn_fx("cast", position + Vector2(float(facing) * 10.0, -z - 55.0), {"color": _slash_color()})
	return true


func _once(key: String, at: float) -> bool:
	if not sk.has(key) and act_t >= at:
		sk[key] = true
		return true
	return false


func _box(reach: float, depth: float, d: Dictionary, around: bool = false) -> Array:
	var info := make_info(d)
	var center := position if around else position + Vector2(float(facing) * reach * 0.5, 0.0)
	var hw := reach if around else reach * 0.5 + 8.0
	var hits: Array = stage.hit_box(self, center, hw, depth, z - 20.0, z + height + 30.0, info, hit_list)
	register_hits(hits, info, bool(d.get("heavy", false)))
	return hits


func _area(center: Vector2, r: float, d: Dictionary) -> Array:
	var info := make_info(d)
	var hits: Array = stage.aoe(center, r, info, team, self)
	register_hits(hits, info, true)
	return hits


func _upd_skill(mv: Vector2, delta: float) -> void:
	var fdir := float(facing)
	match skill_id:
		"w_rush":
			if act_t < 0.1:
				vel = Vector2.ZERO
			elif act_t < 0.36:
				vel = Vector2(fdir * 1150.0, 0.0)
				invuln = maxf(invuln, 0.05)
				if _once("fx", 0.1):
					stage.spawn_fx("slash", position + Vector2(fdir * 30.0, -50), {"facing": facing, "radius": 90.0, "arc": "t", "color": _slash_color()})
				_box(70.0, 42.0, {"dmg": 2.2, "knockdown": true, "kb": 480, "heavy": true})
			else:
				vel = vel.move_toward(Vector2.ZERO, 4000.0 * delta)
		"w_whirl":
			vel = Vector2(mv.x * speed * 0.45, mv.y * speed * 0.3)
			vis_flip = -1.0 if int(act_t * 16.0) % 2 == 1 else 1.0
			for k in 4:
				if _once("t%d" % k, 0.08 + k * 0.14):
					hit_list = []
					_box(118.0, 48.0, {"dmg": 0.7, "kb": 140, "stun": 0.45}, true)
					stage.spawn_fx("slash", position + Vector2(0, -50), {"facing": facing, "radius": 110.0, "arc": "spin", "color": _slash_color()})
			if _once("fin", 0.66):
				hit_list = []
				_box(128.0, 52.0, {"dmg": 1.2, "launch": 840, "kb": 100, "heavy": true}, true)
				stage.spawn_fx("slash", position + Vector2(0, -50), {"facing": facing, "radius": 125.0, "arc": "spin", "color": Color(1, 0.6, 0.4)})
		"bz_frenzy":
			var hit_now := false
			for k in 8:
				if _once("t%d" % k, 0.06 + k * 0.13):
					hit_list = []
					hit_now = true
					var last := k == 7
					vel = Vector2(fdir * 380.0, 0.0)
					var d := {"dmg": 2.0 if last else 0.75, "knockdown": last, "kb": 460 if last else 60, "stun": 0.5, "heavy": last, "lifesteal": 0.05}
					_box(122.0, 44.0, d)
					stage.spawn_fx("slash", position + Vector2(fdir * 26.0, -52), {"facing": facing, "radius": 100.0, "arc": "h" if k % 2 == 0 else "h2", "color": Color(1.0, 0.25, 0.2)})
			if not hit_now:
				vel = vel.move_toward(Vector2.ZERO, 2500.0 * delta)
		"pl_judgment":
			vel = Vector2.ZERO
			if _once("p", 0.28):
				for k in 3:
					var c := position + Vector2(fdir * (130.0 + k * 140.0), 0.0)
					stage.delayed_aoe(c, 80.0, 0.1 + k * 0.12, make_info({"dmg": 2.6, "knockdown": true, "holy": true, "holy_mul": 1.6, "kb": 200}), team, self, "holy")
				hp = minf(max_hp, hp + max_hp * 0.12)
				stage.spawn_fx("heal", position, {"color": Color(1.0, 0.9, 0.5)})
		"a_multishot":
			vel = Vector2.ZERO
			if _once("f", 0.15):
				for k in 5:
					var vy := (float(k) - 2.0) * 150.0
					var p = stage.spawn_proj("arrow", position + Vector2(fdir * 30.0, 0), z + 52.0, Vector2(fdir * 1150.0, vy), make_info({"dmg": 1.05, "kb": 120}), team, self)
					p.life = 0.8
		"a_backstep":
			if _once("j", 0.0):
				vz = 620.0
				z = maxf(z, 1.0)
				vel = Vector2(-fdir * 520.0, 0.0)
				invuln = maxf(invuln, 0.35)
			if _once("f", 0.2):
				for k in 3:
					var p2 = stage.spawn_proj("arrow", position + Vector2(fdir * 30.0, (float(k) - 1.0) * 14.0), z + 50.0,
						Vector2(fdir * 900.0, (float(k) - 1.0) * 70.0), make_info({"dmg": 1.3, "knockdown": true, "kb": 300}), team, self)
					p2.vz = -380.0
					p2.explode = 46.0
					p2.life = 1.2
		"sn_pierce":
			if act_t < 0.45:
				vel = Vector2.ZERO
			if _once("f", 0.45):
				var p3 = stage.spawn_proj("pierce", position + Vector2(fdir * 30.0, 0), z + 52.0, Vector2(fdir * 1900.0, 0.0),
					make_info({"dmg": 5.5, "knockdown": true, "kb": 420}), team, self)
				p3.pierce = true
				p3.life = 1.0
				vel = Vector2(-fdir * 260.0, 0.0)
				stage.add_shake(6.0)
			if act_t > 0.45:
				vel = vel.move_toward(Vector2.ZERO, 900.0 * delta)
		"rg_rain":
			vel = Vector2.ZERO
			if _once("f", 0.25):
				stage.spawn_zone("rain", position + Vector2(fdir * 300.0, 0.0), 150.0, 1.6, 0.16, make_info({"dmg": 0.5, "stun": 0.3, "kb": 20}), team, self)
		"b_slam":
			if _once("j", 0.05):
				vz = 560.0
				z = maxf(z, 1.0)
				vel = Vector2(fdir * 180.0, 0.0)
			if act_t > 0.6 and z <= 0.0 and not sk.has("impact"):
				_skill_land()
		"b_charge":
			if act_t >= 0.1 and act_t < 0.55:
				vel = Vector2(fdir * 820.0, 0.0)
				_box(70.0, 44.0, {"dmg": 1.6, "knockdown": true, "kb": 600, "heavy": true})
				if _once("fx", 0.1):
					stage.spawn_fx("dust", position, {})
			else:
				vel = vel.move_toward(Vector2.ZERO, 3000.0 * delta)
		"jg_quake":
			vel = Vector2.ZERO
			if _once("buff", 0.3):
				armor_buff = 6.0
			for k in 3:
				if _once("q%d" % k, 0.3 + k * 0.18):
					var c2 := position + Vector2(fdir * (90.0 + k * 120.0), 0.0)
					_area(c2, 112.0, {"dmg": 2.1, "knockdown": true, "kb": 260})
					stage.spawn_fx("ring", c2, {"radius": 112.0, "color": Color(1.0, 0.7, 0.4)})
					stage.add_shake(10.0)
		"ex_execute":
			_upd_execute(delta)
			return
		"m_fireball":
			vel = Vector2.ZERO
			if _once("f", 0.25):
				var p4 = stage.spawn_proj("fireball", position + Vector2(fdir * 30.0, 0), z + 55.0, Vector2(fdir * 650.0, 0.0),
					make_info({"dmg": 3.0, "knockdown": true, "burn": 3.0, "kb": 320}), team, self)
				p4.explode = 110.0
				p4.life = 1.2
		"m_nova":
			vel = Vector2.ZERO
			if _once("f", 0.2):
				_area(position, 200.0, {"dmg": 1.4, "freeze": 2.5, "kb": 0, "stun": 0.2})
				stage.spawn_fx("ice_ring", position, {"radius": 200.0})
		"el_meteor":
			vel = Vector2.ZERO
			if _once("f", 0.3):
				var c3 := position + Vector2(fdir * 300.0, 0.0)
				stage.spawn_fx("meteor", c3, {"life": 0.6})
				stage.delayed_aoe(c3, 170.0, 0.6, make_info({"dmg": 6.0, "knockdown": true, "burn": 4.0, "kb": 420}), team, self, "fire")
		"wl_souls":
			vel = Vector2.ZERO
			if _once("f", 0.2):
				for k in 4:
					var off := float(k) - 1.5
					var p5 = stage.spawn_proj("soul", position + Vector2(fdir * 20.0, off * 30.0), z + 60.0, Vector2(fdir * 320.0, off * 140.0),
						make_info({"dmg": 1.6, "kb": 120, "lifesteal": 0.25}), team, self)
					p5.homing = true
					p5.life = 2.5
	if act_t >= act_dur:
		act = "jump" if z > 0.0 else ""
		if act == "jump":
			act_t = 0.0
			act_dur = 9.0


func _skill_land() -> void:
	if skill_id == "b_slam" and not sk.has("impact"):
		sk["impact"] = true
		var c := position + Vector2(float(facing) * 60.0, 0.0)
		_area(c, 150.0, {"dmg": 2.4, "launch": 860, "kb": 120})
		stage.spawn_fx("ring", c, {"radius": 150.0, "color": Color(1.0, 0.75, 0.45)})
		stage.add_shake(11.0)


func _upd_execute(delta: float) -> void:
	var fdir := float(facing)
	if not sk.has("caught"):
		if act_t < 0.4:
			vel = Vector2(fdir * 950.0, 0.0)
			for t in stage.get_targets(team):
				if t.is_prop or t.z > 30.0:
					continue
				var dx: float = (t.position.x - position.x) * fdir
				if dx > -10.0 and dx < radius + t.radius + 22.0 and absf(t.position.y - position.y) < 32.0:
					sk["caught"] = t
					sk["ct"] = act_t
					t.grabbed_by = self
					if t.has_method("on_grabbed"):
						t.on_grabbed()
					stage.hitstop(0.08)
					break
		else:
			vel = vel.move_toward(Vector2.ZERO, 3000.0 * delta)
			if act_t >= 0.6:
				act = ""
		return
	vel = Vector2.ZERO
	var t2 = sk["caught"]
	if not is_instance_valid(t2) or t2.dead:
		act = ""
		return
	var lt: float = act_t - float(sk["ct"])
	t2.position = position + Vector2(fdir * (radius + t2.radius), 0.0)
	if not sk.has("slam"):
		t2.z = clampf(lt * 400.0, 0.0, 150.0)
		t2.vz = 0.0
	if lt >= 0.45 and not sk.has("slam"):
		sk["slam"] = true
		t2.grabbed_by = null
		t2.z = 0.0
		var info := make_info({"dmg": 7.0 * (grab_power() / 1.6), "knockdown": true, "kb": 200})
		t2.take_hit(info, self)
		var hits: Array = stage.aoe(t2.position if is_instance_valid(t2) else position, 120.0, make_info({"dmg": 1.5, "knockdown": true, "kb": 300}), team, self)
		hits.append(t2)
		register_hits(hits, info, true)
		stage.spawn_fx("ring", position + Vector2(fdir * 40.0, 0.0), {"radius": 140.0, "color": Color(1.0, 0.4, 0.3)})
		stage.add_shake(14.0)
		stage.hitstop(0.15)
	if lt >= 0.8:
		act = ""


func is_armored() -> bool:
	if armor_buff > 0.0:
		return true
	if act == "skill" and skill_id in ARMORED_SKILLS:
		return true
	if passive == "armor" and act in ["attack", "launch", "skill"]:
		return true
	return false


# ------------------------------------------------------------- 아이템 ----
func quick_cycle(dir: int) -> void:
	var owned := GameState.owned_quick_items()
	if owned.is_empty():
		return
	var idx := owned.find(GameState.quick_selected())
	if idx < 0:
		idx = 0
	GameState.quick_id = owned[posmod(idx + dir, owned.size())]
	slot_flash = 1.5


func use_quick() -> void:
	var id := GameState.quick_selected()
	if id == "":
		stage.hud.toast("퀵슬롯이 비어 있습니다")
		return
	if item_cd > 0.0:
		return
	if not GameState.consume_item(id):
		return
	item_cd = 0.6
	act = "item"
	act_t = 0.0
	act_dur = 0.28
	vel = Vector2.ZERO
	_apply_item(id)
	GameState.quick_selected()
	slot_flash = 1.2


func _apply_item(id: String) -> void:
	var em := 1.6 if passive == "element_master" else 1.0
	var base := (34.0 + 7.0 * float(GameState.level)) * em
	var fdir := float(facing)
	match id:
		"hp_potion":
			hp = minf(max_hp, hp + max_hp * 0.4)
			stage.spawn_fx("heal", position, {"color": Color(1.0, 0.4, 0.4)})
		"mp_potion":
			mp = minf(max_mp, mp + max_mp * 0.6)
			stage.spawn_fx("heal", position, {"color": Color(0.45, 0.6, 1.0)})
		"elixir":
			hp = max_hp
			mp = max_mp
			stage.spawn_fx("heal", position, {"color": Color(1.0, 0.9, 0.5)})
		"scroll_fire":
			for k in 5:
				var c := position + Vector2(fdir * (90.0 + k * 85.0), 0.0)
				stage.delayed_aoe(c, 74.0, 0.05 + k * 0.09, {"dmg": base, "burn": 3.0, "knockdown": k == 4, "kb": 180.0, "stun": 0.5,
					"dir": fdir, "fx_color": Color(1.0, 0.5, 0.2)}, team, self, "fire")
		"scroll_ice":
			var hits: Array = stage.aoe(position, 460.0, {"dmg": base * 0.5, "freeze": 3.0, "stun": 0.3, "kb": 0.0, "fx_color": Color(0.7, 0.9, 1.0)}, team, self)
			stage.spawn_fx("ice_ring", position, {"radius": 460.0})
			register_hits(hits, {"dmg": base * 0.5}, true)
		"scroll_thunder":
			var cands: Array = []
			for t in stage.get_targets(team):
				if not t.is_prop and t.position.distance_to(position) < 720.0:
					cands.append(t)
			cands.sort_custom(func(a, b): return a.position.distance_to(position) < b.position.distance_to(position))
			var hits2: Array = []
			for i in mini(6, cands.size()):
				var t2 = cands[i]
				stage.spawn_fx("bolt", t2.position, {})
				var info := {"dmg": base * 1.4, "stun": 1.0, "kb": 40.0, "dir": signf(t2.position.x - position.x), "fx_color": Color(1.0, 1.0, 0.6)}
				if t2.take_hit(info, self):
					hits2.append(t2)
			stage.add_shake(9.0)
			stage.flash_screen(Color(1.0, 1.0, 0.85, 0.35))
			register_hits(hits2, {"dmg": base}, true)
		"scroll_holy":
			hp = minf(max_hp, hp + max_hp * 0.25)
			var hits3: Array = stage.aoe(position, 280.0, {"dmg": base * 0.9, "holy": true, "holy_mul": 2.0, "knockdown": true, "kb": 220.0, "fx_color": Color(1, 1, 0.8)}, team, self)
			stage.spawn_fx("pillar", position, {"radius": 120.0, "color": Color(1.0, 0.95, 0.7)})
			stage.spawn_fx("heal", position, {"color": Color(1.0, 0.95, 0.6)})
			register_hits(hits3, {"dmg": base}, true)
	stage.hud.toast(str(DB.ITEMS[id]["name"]) + " 사용")


# ------------------------------------------------------------- 피격 ----
func modify_incoming(dmg: float, _info: Dictionary, _src) -> float:
	var m := 1.0
	if passive == "holy_guard":
		m *= 0.85
	if passive == "armor":
		m *= 0.8
	if armor_buff > 0.0:
		m *= 0.75
	return dmg * m


func on_damaged(_dmg: float, _info: Dictionary, _src) -> void:
	if stage != null:
		stage.add_shake(5.0)
	invuln = maxf(invuln, 0.15)
	if not is_armored():
		_release_hold(false)
		if act == "skill" and skill_id == "ex_execute" and sk.has("caught"):
			var t = sk["caught"]
			if is_instance_valid(t):
				t.grabbed_by = null
		act = ""
		sk = {}


func die(_info: Dictionary, _src) -> void:
	if dead:
		return
	dead = true
	act = ""
	_release_hold(false)
	airborne = true
	vz = 480.0
	z = maxf(z, 2.0)
	if stage != null and stage.has_method("on_player_dead"):
		stage.on_player_dead()


# ------------------------------------------------------------- 그리기 ----
func _anim() -> void:
	crouch = 0.0
	lean = 0.0
	var idle_arm := 0.75 + sin(clock * 3.0) * 0.05
	if cdata.get("weapon", "") == "bow":
		idle_arm = 0.35
	match act:
		"":
			anim_arm = idle_arm + (sin(walk_phase) * 0.15 if moving else 0.0)
		"attack", "air", "launch":
			var arc: String = act_data.get("arc", "h")
			var th: float = act_data.get("t", 0.08)
			var k := clampf(act_t / maxf(th + 0.06, 0.01), 0.0, 1.0)
			match arc:
				"h":
					anim_arm = lerpf(-1.9, 1.1, k)
				"h2":
					anim_arm = lerpf(1.1, -1.5, k)
				"v":
					anim_arm = lerpf(-2.5, 1.4, k)
					crouch = 0.35 * k
				"up":
					anim_arm = lerpf(1.3, -2.2, k)
				"t":
					anim_arm = 0.05
					lean = 0.5 * sin(k * PI)
				"shoot":
					anim_arm = 0.0
					lean = -0.1
				"cast":
					anim_arm = lerpf(-0.7, -0.05, k)
				"spin":
					anim_arm = 0.0
			lean += 0.3 * sin(k * PI)
		"grab", "throw":
			anim_arm = -0.1 if act == "grab" else lerpf(-1.8, 1.0, clampf(act_t / 0.2, 0.0, 1.0))
			lean = 0.3
		"grab_miss":
			anim_arm = 0.0
			lean = 0.4
		"dash":
			lean = 0.7
			anim_arm = 1.3
		"jump":
			anim_arm = -0.6
			crouch = 0.1
		"item":
			anim_arm = -1.3
		"skill":
			var k2 := clampf(act_t / 0.3, 0.0, 1.0)
			anim_arm = lerpf(-2.0, 1.2, k2)
			if skill_id in ["w_whirl"]:
				anim_arm = 0.0
			elif skill_id in ["a_multishot", "a_backstep", "sn_pierce", "rg_rain"]:
				anim_arm = -0.5 if skill_id == "rg_rain" else 0.0
			elif skill_id in ["m_fireball", "m_nova", "el_meteor", "wl_souls", "pl_judgment"]:
				anim_arm = lerpf(-1.6, -0.3, k2)
	if hitstun > 0.0:
		lean = -0.5
		anim_arm = 1.4


func draw_body() -> void:
	var o := fig_common()
	var job: Dictionary = DB.JOBS.get(GameState.job_id, {})
	o["pos"] = Vector2(0, -z)
	o["facing"] = float(facing) * vis_flip
	o["body"] = job.get("color", cdata["color"])
	o["trim"] = job.get("trim", cdata["trim"])
	o["cape"] = cdata.get("cape", null)
	o["skin"] = Color(0.86, 0.72, 0.6)
	o["head"] = job.get("head", cdata["head"])
	o["weapon"] = job.get("weapon", cdata["weapon"])
	o["bulk"] = cdata.get("bulk", 1.0)
	o["walk"] = walk_phase
	o["amp"] = 1.0 if moving and act == "" else 0.0
	o["arm"] = anim_arm
	o["crouch"] = crouch
	o["lean"] = lean
	o["orb"] = Color(0.95, 0.5, 0.2) if passive == "element_master" else (Color(0.4, 1.0, 0.6) if passive == "soul_drain" else Color(0.6, 0.4, 1.0))
	var pulling := act == "attack" and str(act_data.get("proj", "")) == "arrow" and act_t < float(act_data.get("t", 0.1))
	o["pull"] = 1.0 if pulling or (act == "skill" and skill_id == "sn_pierce" and act_t < 0.45) else 0.0
	if knocked_down or (dead and z <= 0.5):
		o["rot"] = -float(facing) * PI * 0.5
		o["pos"] = Vector2(float(facing) * 44.0, -z - 6.0)
	elif airborne:
		o["rot"] = -float(facing) * 0.6
	if invuln > 0.0 and not knocked_down and act != "dash" and int(invuln * 20.0) % 2 == 0:
		o["alpha"] = 0.55
	if armor_buff > 0.0 or (passive == "rage" and hp < max_hp * 0.5):
		var ac := Color(1.0, 0.65, 0.3, 0.13) if armor_buff > 0.0 else Color(1.0, 0.15, 0.1, 0.13)
		ac.a += 0.05 * sin(clock * 8.0)
		draw_circle(Vector2(0, -z - 46), 54.0, ac)
	Fig.humanoid(self, o)
