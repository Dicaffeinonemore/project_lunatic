class_name Fighter
extends Node2D
## 새 전투 코어의 몸. 영웅과 적이 같은 클래스를 쓰고, 조종은 FighterController(입력/AI)가 맡는다.
## position = 발밑 지면점 (x, 깊이). z = 지면에서의 높이. 몸은 (0, -z)에, 그림자는 원점에 그린다.
## 갱신은 아레나(프롤로그 화면)가 step()을 불러 한다. 히트스톱 중에는 부르지 않는다.
##
## 아레나가 제공해야 하는 것 (덕 타이핑):
##   foes_of(f) -> Array, nearest_foe(f) -> Fighter, may_attack(f) -> bool,
##   clamp_ground(f, pos) -> Vector2, zone_right() -> float, walk_mid() -> float,
##   on_hit(attacker, target, info), on_died(f)

signal died(f: Fighter)

const GRAVITY := 2600.0
const LAUNCH_GRAVITY := 1900.0
const SHADER := preload("res://scripts/fight/hero_lighting.gdshader")
## kit["sfx"]로 소리를 고르는 사건. 표에 없으면 소리를 내지 않는다
const SFX_EVENTS := ["swing", "hit", "hurt", "hurtH", "die", "jump", "dash"]

var kit_id := ""
var kit: Dictionary = {}
var art := ""            ## 영웅 아틀라스 이름. 비어 있으면 fig.gd 임시 그림
var team := 0
var ctrl: FighterController = null
var arena = null

var max_hp := 100.0
var hp := 100.0
var height := 130.0
var radius := 24.0
var facing := 1
var z := 0.0
var vz := 0.0
var air_vel := Vector2.ZERO
var knock := Vector2.ZERO

var st := "free"         ## free, dash, jump, attack, air_attack, charge, hurt, launched, down, dead
var st_t := 0.0
var anim_t := 0.0
var attack: Dictionary = {}
var combo_i := 0
var buffered := false
var hit_done: Array = []
var hit_win := -1         ## 지금 열린 판정 구간 (hits가 있는 공격)
var hurt_len := 0.3
var juggle := 0
var poise := 0.0
var invuln := 0.0
var flash := 0.0
var last_hit_age := 99.0
var dead := false
var moving := false
var running := false
var run_dir := 0
var dash_dir := 1
var charge_stage := 0    ## 차지 샷에서 모은 단계 (0 = 활을 당기는 중)
var charge_loop := 0.0   ## 모으기 반복 클립의 진행 (바퀴 수). 단계마다 속도가 바뀌어 따로 쌓는다
var skill_cd := 0.0      ## 차지 샷 재사용 대기 (초)
var ult_cd := 0.0        ## 필살기 재사용 대기 (초)
var beam_t := 0.0        ## 차지 샷 화살 줄기를 그리는 남은 시간

var body: Node2D
var body_mat: ShaderMaterial = null


func setup(id: String, controller: FighterController) -> Fighter:
	kit_id = id
	kit = FighterKit.get_kit(id)
	art = str(kit.get("art", ""))
	team = int(kit.get("team", 1))
	ctrl = controller
	max_hp = float(kit.get("hp", 100.0))
	hp = max_hp
	height = float(kit.get("height", 130.0))
	radius = float(kit.get("radius", 24.0))
	poise = float(kit.get("poise", 0.0))
	name = id
	return self


func _ready() -> void:
	body = Node2D.new()
	body.name = "Body"
	add_child(body)
	body.draw.connect(_draw_body)
	if art != "":
		body_mat = ShaderMaterial.new()
		body_mat.shader = SHADER
		body.material = body_mat


## 구역 조명 (zones.json lighting[영웅])
func set_lighting(cfg: Dictionary) -> void:
	if body_mat == null:
		return
	var tc: Array = cfg.get("tintColor", [1, 1, 1])
	var rc: Array = cfg.get("rimColor", [1, 0.5, 0.2])
	var ld: Array = cfg.get("lightDir", [0.18, -0.98])
	body_mat.set_shader_parameter("tint_color", Vector3(tc[0], tc[1], tc[2]))
	body_mat.set_shader_parameter("tint_strength", float(cfg.get("tintStrength", 0.0)))
	body_mat.set_shader_parameter("rim_color", Vector3(rc[0], rc[1], rc[2]))
	body_mat.set_shader_parameter("rim_strength", float(cfg.get("rimStrength", 0.0)))
	# rimWidth는 구 게임 아틀라스 px 기준이다. 지금 아틀라스는 같은 몸이 4/3배 큰 px로 담겨 있어
	# (서 있는 키 204 → 273px) 몸에 대한 테두리 두께를 맞추려고 4/3을 곱한다.
	body_mat.set_shader_parameter("rim_width", float(cfg.get("rimWidth", 2.0)) * 4.0 / 3.0)
	body_mat.set_shader_parameter("light_dir", Vector2(ld[0], ld[1]))


# ------------------------------------------------------------ 갱신 ----
func step(dt: float) -> void:
	invuln = maxf(0.0, invuln - dt)
	flash = maxf(0.0, flash - dt)
	last_hit_age += dt
	skill_cd = maxf(0.0, skill_cd - dt)
	ult_cd = maxf(0.0, ult_cd - dt)
	beam_t = maxf(0.0, beam_t - dt)
	st_t += dt
	anim_t += dt
	if ctrl != null and not dead:
		ctrl.update(self, dt)
	match st:
		"free": _step_free(dt)
		"dash": _step_dash(dt)
		"jump", "air_attack": _step_air(dt)
		"attack": _step_attack(dt)
		"charge": _step_charge(dt)
		"hurt":
			if st_t >= hurt_len:
				_enter("free")
		"launched": _step_launched(dt)
		"down":
			if st_t >= float(kit.get("down_ms", 1200)) / 1000.0:
				_enter("free")
				invuln = 0.5
		"dead":
			pass
	position += knock * dt
	knock = knock.move_toward(Vector2.ZERO, (500.0 if z > 0.0 else 1500.0) * dt)
	if arena != null:
		position = arena.clamp_ground(self, position)
	queue_redraw()
	body.queue_redraw()


func _enter(state: String) -> void:
	st = state
	st_t = 0.0
	charge_stage = 0
	if state == "free":
		attack = {}
		combo_i = 0
		buffered = false


func _step_free(dt: float) -> void:
	var mv := ctrl.move if ctrl != null else Vector2.ZERO
	var dir := int(signf(mv.x))
	if ctrl != null and ctrl.run_tap != 0:
		running = true
		run_dir = ctrl.run_tap
	if dir != run_dir:
		running = false
	var speed_x: float = kit.get("run", 400.0) if running else kit.get("walk", 200.0)
	var vel := Vector2(mv.x * speed_x, mv.y * float(kit.get("walk_depth", 140.0)))
	if dir != 0:
		facing = dir
	elif ctrl != null and ctrl.aim_x != 0:
		facing = ctrl.aim_x
	position += vel * dt
	var was_moving := moving
	moving = vel.length() > 1.0
	if moving != was_moving:
		anim_t = 0.0
	if ctrl == null:
		return
	if ctrl.attack:
		ctrl.use("attack")
		# 영웅은 콤보 1타부터, 적은 가진 공격 중 하나
		var list := _combo_list()
		_start_attack(list[0] if kit.has("combo") else list.pick_random(), 0)
	elif ctrl.ult and kit.has("ult") and ult_cd <= 0.0:
		ctrl.use("ult")
		var u: Dictionary = kit["ult"]
		ult_cd = float(u.get("cooldown", 10.0))
		_start_attack(u, 0)
		if u.get("invuln", false):
			invuln = float(u["ms"]) / 1000.0
	elif ctrl.skill and kit.has("charge") and skill_cd <= 0.0:
		ctrl.use("skill")
		_start_charge()
	elif ctrl.jump and kit.has("jump"):
		ctrl.use("jump")
		_sfx("jump")
		air_vel = Vector2(vel.x, vel.y * 0.6)
		vz = float(kit["jump"])
		z = 1.0
		_enter("jump")
	elif ctrl.dash and kit.has("dash"):
		ctrl.use("dash")
		_sfx("dash")
		dash_dir = dir if dir != 0 else facing
		facing = dash_dir
		invuln = float(kit["dash"].get("invuln_ms", 0)) / 1000.0
		_enter("dash")


func _step_dash(dt: float) -> void:
	var d: Dictionary = kit["dash"]
	var p := st_t * 1000.0 / float(d["ms"])
	position.x += float(dash_dir) * float(d["speed"]) * (1.0 - p * 0.6) * dt
	if ctrl != null:
		position.y += ctrl.move.y * float(kit.get("walk_depth", 140.0)) * 0.5 * dt
	if p >= 1.0:
		_enter("free")
		# 대시 끝에 같은 방향을 누르고 있으면 달리기로 잇는다
		if ctrl != null and int(signf(ctrl.move.x)) == dash_dir:
			running = true
			run_dir = dash_dir


func _step_air(dt: float) -> void:
	vz -= GRAVITY * dt
	z += vz * dt
	position += air_vel * dt
	if ctrl != null and ctrl.move.x != 0.0 and st == "jump":
		air_vel.x = move_toward(air_vel.x, ctrl.move.x * float(kit.get("walk", 200.0)), 900.0 * dt)
	if st == "air_attack":
		_hit_check()
		if st_t * 1000.0 >= float(attack["ms"]):
			st = "jump"
	elif ctrl != null and ctrl.attack and kit.has("air") and st_t > 0.08:
		ctrl.use("attack")
		attack = kit["air"]
		_sfx(str(attack.get("sfx", "swing")), int(attack.get("sfx_v", 0)))
		hit_done.clear()
		hit_win = -1
		st = "air_attack"
		st_t = 0.0
	if z <= 0.0:
		z = 0.0
		vz = 0.0
		_enter("free")


func _combo_list() -> Array:
	return kit.get("combo", kit.get("attacks", []))


func _start_attack(a: Dictionary, index: int) -> void:
	attack = a
	combo_i = index
	buffered = false
	hit_done.clear()
	hit_win = -1
	moving = false
	running = false
	_sfx(str(a.get("sfx", "swing")), int(a.get("sfx_v", mini(index, 2))))
	if ctrl != null:
		var d := int(signf(ctrl.move.x))
		if d == 0:
			d = ctrl.aim_x
		if d != 0:
			facing = d
	st = "attack"
	st_t = 0.0


func _step_attack(dt: float) -> void:
	var ms := st_t * 1000.0
	var lunge: Array = attack.get("lunge", [])
	if not lunge.is_empty() and ms < float(lunge[1]):
		position.x += float(facing) * float(lunge[0]) * dt
	_hit_check()
	if ctrl != null and ctrl.attack and ms > 60.0:
		ctrl.use("attack")
		buffered = true
	var combo: Array = kit.get("combo", [])
	if buffered and attack.has("chain") and ms >= float(attack["chain"]) and combo_i + 1 < combo.size():
		_start_attack(combo[combo_i + 1], combo_i + 1)
		return
	if ms >= float(attack["ms"]):
		_enter("free")


## 차지 샷: 활을 당기고(charge_draw) 3단계를 모은 뒤(charge_loop 반복, 단계마다 빨라짐) 저절로 쏜다.
## 모으는 중에 맞으면 끊긴다(피격 상태로 바뀐다).
func _start_charge() -> void:
	attack = {}
	moving = false
	running = false
	charge_loop = 0.0
	if ctrl != null:
		var d := int(signf(ctrl.move.x))
		if d == 0:
			d = ctrl.aim_x
		if d != 0:
			facing = d
	_enter("charge")


func _step_charge(dt: float) -> void:
	var c: Dictionary = kit["charge"]
	if ctrl != null and ctrl.move.x != 0.0:
		facing = int(signf(ctrl.move.x))   # 모으는 동안 방향만 돌릴 수 있다
	var t := st_t - float(c["draw_ms"]) / 1000.0
	if t < 0.0:
		return
	var stage_len := float(c["stage_ms"]) / 1000.0
	var fps: Array = c["loop_fps"]
	if t >= stage_len * fps.size():
		skill_cd = float(c.get("cooldown", 0.0))
		_start_attack(c["release"], 0)
		beam_t = 0.3
		return
	charge_stage = mini(int(t / stage_len) + 1, fps.size())
	var frames := HeroAtlas.clip(art, "charge_loop").size() if art != "" else 10
	charge_loop += dt * float(fps[charge_stage - 1]) / float(maxi(frames, 1))


## 지금 살아 있는 판정 (없으면 빈 사전). hits 구간 값은 공격의 기본값을 덮는다
func _active_hit() -> Dictionary:
	var ms := st_t * 1000.0
	if attack.has("hits"):
		var hits: Array = attack["hits"]
		for i in hits.size():
			var h: Dictionary = hits[i]
			var at: Array = h["at"]
			if ms >= float(at[0]) and ms <= float(at[1]):
				if i != hit_win:
					hit_win = i
					hit_done.clear()
				return h.merged(attack)
		return {}
	var win: Array = attack.get("hit", [])
	if win.is_empty() or ms < float(win[0]) or ms > float(win[1]):
		return {}
	return attack


func _hit_check() -> void:
	if attack.is_empty() or arena == null:
		return
	var a := _active_hit()
	if a.is_empty():
		return
	var reach: Array = a["reach"]
	for t: Fighter in arena.foes_of(self):
		if hit_done.has(t) or t.dead:
			continue
		var dx := (t.position.x - position.x) * float(facing)
		if dx < float(reach[0]) - t.radius or dx > float(reach[1]) + t.radius:
			continue
		if absf(t.position.y - position.y) > float(a["depth"]):
			continue
		# 높이 겹침: 공격자 몸 구간과 대상 몸 구간
		if t.z > z + height or t.z + t.height < z:
			continue
		hit_done.append(t)
		var info := {"dmg": a["dmg"], "kb": a.get("kb", 100.0), "stun": a.get("stun", 0.3),
			"knockdown": a.get("knockdown", false), "dir": float(facing)}
		if t.take_hit(info, self):
			_sfx(str(a.get("hit_sfx", "hit")), 2 if info["knockdown"] else 0)
			arena.on_hit(self, t, info)


# ------------------------------------------------------------ 피격 ----
func take_hit(info: Dictionary, _src: Fighter) -> bool:
	if dead or invuln > 0.0 or st == "down":
		return false
	var dmg: float = info["dmg"]
	hp -= dmg
	flash = 0.12
	last_hit_age = 0.0
	var dir: float = info["dir"]
	facing = -int(dir)
	if hp <= 0.0:
		hp = 0.0
		_sfx("die")
		_die(dir)
		return true
	_sfx("hurtH" if info.get("knockdown", false) else "hurt")
	var airborne := st == "launched" or z > 0.0
	if not airborne and kit.has("poise"):
		poise -= dmg
		if poise > 0.0:
			return true   # 갑옷: 경직 없이 버틴다
		poise = float(kit["poise"])
		_launch(dir, 520.0, 260.0)
		return true
	if airborne or info.get("knockdown", false):
		_launch(dir, 560.0 if not airborne else 380.0, maxf(float(info["kb"]), 240.0))
		return true
	attack = {}
	hurt_len = float(info.get("stun", 0.3))
	knock.x = dir * float(info["kb"])
	_enter("hurt")
	return true


func _launch(dir: float, up: float, kb: float) -> void:
	if st == "launched":
		juggle += 1
		vz = maxf(vz, up * maxf(0.35, 1.0 - 0.2 * float(juggle)))
	else:
		juggle = 0
		vz = up
	z = maxf(z, 1.0)
	knock.x = dir * kb
	attack = {}
	_enter("launched")


func _step_launched(dt: float) -> void:
	vz -= LAUNCH_GRAVITY * dt
	z += vz * dt
	if z <= 0.0:
		z = 0.0
		vz = 0.0
		knock *= 0.3
		_enter("dead" if dead else "down")


func _die(dir: float) -> void:
	dead = true
	_launch(dir, 600.0, 300.0)
	died.emit(self)


## 영웅 부활 (뼈대: 이어하기 규칙이 정해지기 전까지 쓰러지면 잠시 뒤 일어난다)
func revive(ratio: float = 1.0) -> void:
	dead = false
	hp = max_hp * ratio
	invuln = 2.0
	modulate.a = 1.0
	_enter("free")


## 효과음. SFX_EVENTS의 사건은 kit["sfx"]에서 소리 이름을 찾고(없으면 소리 없음),
## 그 밖의 이름은 소리 이름 그대로 재생한다 (공격 사전의 "sfx": "viesaSnipe" 등).
func _sfx(event: String, variant: int = 0) -> void:
	var name := event
	if event in SFX_EVENTS:
		name = str(kit.get("sfx", {}).get(event, ""))
	if name != "" and is_inside_tree():
		Audio.sfx(name, variant)


# ------------------------------------------------------------ 그리기 ----
func _draw() -> void:
	var sh := clampf(1.0 - z / 400.0, 0.4, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, radius * 1.4 * sh, Color(0, 0, 0, 0.42))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if st == "charge" and charge_stage > 0:
		# 모은 단계: 머리 위 마름모 3개
		var n: int = kit["charge"]["loop_fps"].size()
		for i in n:
			var c := Vector2((float(i) - float(n - 1) * 0.5) * 16.0, -z - height - 18.0)
			var pts := PackedVector2Array([c + Vector2(0, -6), c + Vector2(5, 0), c + Vector2(0, 6), c + Vector2(-5, 0)])
			draw_colored_polygon(pts, Color(0.75, 1.0, 0.35) if i < charge_stage else Color(0, 0, 0, 0.5))
	if beam_t > 0.0:
		# 차지 샷 화살 줄기 (시트의 발사 장에는 화살이 그려져 있지 않다)
		var reach: Array = kit["charge"]["release"]["reach"]
		var a := beam_t / 0.3
		var y := -z - height * 0.62
		var from := Vector2(float(facing) * 40.0, y)
		var to := Vector2(float(facing) * float(reach[1]), y)
		draw_line(from, to, Color(0.6, 1.0, 0.3, 0.35 * a), 14.0 * a)
		draw_line(from, to, Color(0.95, 1.0, 0.8, 0.9 * a), 3.0)
	if team == 1 and not dead and last_hit_age < 2.5 and not kit.get("elite", false):
		var w := 64.0
		var top := Vector2(-w * 0.5, -z - height - 22.0)
		draw_rect(Rect2(top, Vector2(w, 6)), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(top + Vector2(1, 1), Vector2((w - 2) * hp / max_hp, 4)), Color(0.85, 0.2, 0.15))


func _draw_body() -> void:
	if art != "":
		_draw_hero()
	else:
		_draw_fig()


## 지금 그릴 클립과 진행도(0~1)
func pose() -> Array:
	match st:
		"free":
			if moving:
				# walk_fps/run_fps가 있으면 클립을 초당 그 장 수로, 없으면 walk_ms/run_ms에 한 바퀴
				var gait := "run" if running else "walk"
				var period := float(kit.get(gait + "_ms", 800)) / 1000.0
				if kit.has(gait + "_fps") and art != "":
					period = float(HeroAtlas.clip(art, gait).size()) / float(kit[gait + "_fps"])
				return [gait, fmod(anim_t, period) / period]
			var idle := float(kit.get("idle_ms", 1333)) / 1000.0
			return ["idle", fmod(anim_t, idle) / idle]
		"dash":
			return ["dash", st_t * 1000.0 / float(kit["dash"]["ms"])]
		"jump":
			var v := float(kit.get("jump", 900.0))
			return ["jump", clampf((v - vz) / (2.0 * v), 0.0, 0.999)]
		"attack", "air_attack":
			return [str(attack.get("clip", "")), st_t * 1000.0 / float(attack.get("ms", 500))]
		"charge":
			var draw_s := float(kit["charge"]["draw_ms"]) / 1000.0
			if st_t < draw_s:
				return ["charge_draw", st_t / draw_s]
			return ["charge_loop", fmod(charge_loop, 1.0)]
		"hurt":
			return ["hurt", st_t / maxf(hurt_len, 0.05)]
		"launched", "down", "dead":
			# 넘어짐 클립: 공중에서는 바닥에 닿기 전 장에 머물고, 착지 뒤 나머지(눕기 → 일어서기)를 재생한다
			var count := HeroAtlas.clip(art, "down").size() if art != "" else 10
			var land := float(kit.get("down_land_frame", 4)) / float(maxi(count, 1))
			if st == "launched":
				return ["down", minf(st_t / 0.4, 1.0) * (land - 0.01)]
			if st == "dead":
				return ["down", land + 0.1]
			return ["down", land + (1.0 - land) * st_t / (float(kit.get("down_ms", 1200)) / 1000.0)]
	return ["idle", 0.0]


func _draw_hero() -> void:
	var p := pose()
	var fr := HeroAtlas.frame_at(art, str(p[0]), float(p[1]))
	if fr.is_empty():
		fr = HeroAtlas.frame_at(art, "idle", 0.0)
		if fr.is_empty():
			return
	if body_mat != null:
		body_mat.set_shader_parameter("facing", float(facing))
		body_mat.set_shader_parameter("flash", flash * 6.0)
	var ps := HeroAtlas.pixel_scale(art)
	var region: Rect2 = fr["region"]
	var pivot: Vector2 = fr["pivot"]
	var blink := invuln > 0.0 and st == "free" and fmod(invuln, 0.16) < 0.08
	body.draw_set_transform(Vector2(0, -z), 0.0, Vector2(float(facing) * ps, ps))
	body.draw_texture_rect_region(fr["tex"], Rect2(-pivot, region.size), region,
		Color(1, 1, 1, 0.45 if blink else 1.0))
	body.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_fig() -> void:
	var f: Dictionary = kit.get("fig", {})
	var o := f.duplicate()
	o["pos"] = Vector2(0, -z)
	o["facing"] = float(facing)
	o["flash"] = flash * 7.0
	o["walk"] = anim_t * 9.0
	o["amp"] = 1.0 if moving else 0.0
	var arm := 0.6
	if st == "attack":
		var p := st_t * 1000.0
		var win: Array = attack["hit"]
		if p < float(win[0]):
			arm = lerpf(0.6, -2.2, minf(1.0, p / 180.0))   # 치켜든다 (예고)
			var pulse := 0.5 + 0.5 * sin(st_t * 30.0)
			body.draw_circle(Vector2(0, -z - height - 16.0), 5.0, Color(1.0, 0.3, 0.15, 0.6 + 0.4 * pulse))
		elif p <= float(win[1]) + 60.0:
			arm = 0.25
		else:
			arm = 0.5
		o["lean"] = 0.5 if p >= float(win[0]) else -0.2
	elif st == "hurt":
		o["lean"] = -0.6
	if st in ["launched", "down", "dead"]:
		var lying := st != "launched"
		o["rot"] = -float(facing) * (PI * 0.5 if lying else 0.6)
		if lying:
			o["pos"] = Vector2(float(facing) * height * 0.32, -z - 6.0)
		if f.get("kind", "") == "beast":
			o["rot"] = PI * 0.15 * float(facing)
			o["pos"] = Vector2(0, -z + 6.0)
	o["arm"] = arm
	if f.get("kind", "") == "beast":
		o["crouch"] = 0.6 if st == "attack" and st_t * 1000.0 < float(attack["hit"][0]) else 0.0
		Fig.beast(body, o)
	else:
		Fig.humanoid(body, o)
