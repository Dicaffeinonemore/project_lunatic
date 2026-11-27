class_name Actor
extends Node2D
## 2.5D 액터 기본형.
## position = 지면 위치 (x: 가로, y: 깊이),  z = 지면으로부터의 높이(에어본/점프).
## 그림자는 지면에, 몸체는 (0, -z) 위치에 그린다. 부모 노드의 y-sort 로 앞뒤가 정렬된다.

signal died(actor)

const GRAVITY := 2200.0

var stage = null
var team := 0
var is_prop := false
var max_hp := 100.0
var hp := 100.0
var atk := 10.0
var defense := 0.0
var speed := 200.0
var facing := 1
var z := 0.0
var vz := 0.0
var vel := Vector2.ZERO
var knock := Vector2.ZERO
var hitstun := 0.0
var airborne := false
var knocked_down := false
var downtime := 0.0
var invuln := 0.0
var flash := 0.0
var juggle := 0
var super_armor := false
var grabbable := true
var grabbed_by = null
var frozen := 0.0
var burn := 0.0
var burn_dps := 0.0
var burn_tick := 0.0
var radius := 22.0
var height := 90.0
var dead := false
var undead := false
var thrown := 0.0
var throw_info: Dictionary = {}
var throw_hits: Array = []
var walk_phase := 0.0
var moving := false


func _tick_status(delta: float) -> void:
	if invuln > 0.0:
		invuln -= delta
	if flash > 0.0:
		flash -= delta
	if burn > 0.0 and not dead:
		burn -= delta
		burn_tick -= delta
		if burn_tick <= 0.0:
			burn_tick = 0.5
			take_dot(burn_dps * 0.5)


func take_dot(amount: float) -> void:
	if dead or amount <= 0.0:
		return
	hp -= amount
	if stage != null:
		stage.spawn_number(position + Vector2(randf_range(-8, 8), -z - height), amount, team, false, Color(1.0, 0.55, 0.2))
	if hp <= 0.0:
		hp = 0.0
		die({}, null)


func physics_common(delta: float) -> void:
	if z > 0.0 or vz != 0.0:
		var g := GRAVITY
		if airborne:
			g *= 0.72
		vz -= g * delta
		z += vz * delta
		if z <= 0.0:
			z = 0.0
			_on_land()
	position += (vel + knock) * delta
	var decay := 520.0 if (airborne or z > 0.0) else 1500.0
	knock = knock.move_toward(Vector2.ZERO, decay * delta)
	if stage != null:
		position = stage.clamp_pos(position, self)
	queue_redraw()


func _on_land() -> void:
	vz = 0.0
	if airborne:
		airborne = false
		juggle = 0
		thrown = 0.0
		knock *= 0.3
		if dead:
			return
		knocked_down = true
		downtime = 0.75
		if stage != null:
			stage.spawn_fx("dust", position, {})


func can_launch() -> bool:
	return true


func can_knockdown() -> bool:
	return true


func is_armored() -> bool:
	return super_armor


func modify_incoming(dmg: float, _info: Dictionary, _src) -> float:
	return dmg


func on_damaged(_dmg: float, _info: Dictionary, _src) -> void:
	pass


## 피격 처리. 맞았으면 true.
func take_hit(info: Dictionary, src) -> bool:
	if dead or invuln > 0.0:
		return false
	var raw: float = info.get("dmg", 1.0)
	if info.get("holy", false) and undead:
		raw *= float(info.get("holy_mul", 1.5))
	var dmg := maxf(1.0, raw - defense * 0.5) * randf_range(0.92, 1.08)
	dmg = modify_incoming(dmg, info, src)
	hp -= dmg
	flash = 0.12
	if stage != null:
		stage.spawn_number(position + Vector2(randf_range(-12, 12), -z - height - 8), dmg, team, bool(info.get("crit", false)))
		var fxc: Color = info.get("fx_color", Color(1.0, 0.9, 0.7))
		stage.spawn_fx("hit", position + Vector2(-float(info.get("dir", 1.0)) * radius * 0.3, -z - height * 0.55), {"color": fxc})
	if info.has("burn"):
		burn = float(info["burn"])
		burn_dps = maxf(burn_dps, raw * 0.25)
		burn_tick = 0.5
	on_damaged(dmg, info, src)
	if hp <= 0.0:
		hp = 0.0
		die(info, src)
		return true
	if info.has("freeze") and not is_prop:
		frozen = maxf(frozen, float(info["freeze"]))
		return true
	apply_reaction(info, src)
	return true


func apply_reaction(info: Dictionary, _src) -> void:
	if grabbed_by != null:
		return
	var dir: float = info.get("dir", 1.0)
	var kb: float = info.get("kb", 100.0)
	var launch: float = info.get("launch", 0.0)
	var kd: bool = info.get("knockdown", false)
	if frozen > 0.0:
		if launch <= 0.0 and not kd:
			return
		frozen = 0.0
	if airborne:
		juggle += 1
		var decay := maxf(0.2, 1.0 - float(juggle) * 0.1)
		var pop := maxf(launch * 0.6, float(info.get("pop", 330.0)))
		vz = maxf(vz, pop * decay)
		knock.x = dir * kb * 0.4
		return
	if launch > 0.0 and can_launch():
		airborne = true
		juggle = 0
		vz = launch
		z = maxf(z, 2.0)
		knock.x = dir * kb * 0.3
		hitstun = 0.0
		return
	if kd and can_knockdown():
		airborne = true
		juggle = 3
		vz = 430.0
		z = maxf(z, 2.0)
		knock.x = dir * maxf(kb, 280.0)
		hitstun = 0.0
		return
	if is_armored():
		return
	hitstun = maxf(hitstun, float(info.get("stun", 0.3)))
	knock.x = dir * kb


func die(info: Dictionary, _src) -> void:
	if dead:
		return
	dead = true
	hitstun = 0.0
	grabbed_by = null
	frozen = 0.0
	if not is_prop:
		airborne = true
		vz = maxf(vz, 520.0)
		z = maxf(z, 2.0)
		knock.x = float(info.get("dir", float(-facing))) * 300.0
	died.emit(self)
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(queue_free)


func fig_common() -> Dictionary:
	return {"facing": float(facing), "flash": flash * 7.0, "frozen": frozen > 0.0, "burn": burn > 0.0}


func _draw() -> void:
	var sh := clampf(1.0 - z / 420.0, 0.35, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, radius * 1.35 * sh, Color(0, 0, 0, 0.42))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_body()
	if frozen > 0.0 and not dead:
		var r := Rect2(Vector2(-radius - 6, -z - height - 6), Vector2(radius * 2 + 12, height + 10))
		draw_rect(r, Color(0.6, 0.85, 1.0, 0.22))
		draw_rect(r, Color(0.8, 0.95, 1.0, 0.6), false, 2.0)


func draw_body() -> void:
	pass
