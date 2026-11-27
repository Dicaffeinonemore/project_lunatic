class_name Projectile
extends Node2D
## 화살, 마력탄, 화염구, 망령, 적 투사체, 충격파 등.

var stage = null
var team := 0
var kind := "arrow"
var vel := Vector2.ZERO
var z := 50.0
var vz := 0.0
var gravity := 0.0
var life := 1.0
var info: Dictionary = {}
var pierce := false
var explode := 0.0
var homing := false
var radius := 14.0
var src = null
var hit_list: Array = []
var t := 0.0
var done := false


func _physics_process(delta: float) -> void:
	if done:
		return
	t += delta
	life -= delta
	if homing:
		_steer(delta)
	position += vel * delta
	z += vz * delta
	if gravity != 0.0:
		vz -= gravity * delta
	if z <= 0.0 and kind != "wave":
		z = 0.0
		_finish(true)
		return
	var s = src if is_instance_valid(src) else null
	for tgt in stage.get_targets(team):
		if hit_list.has(tgt) or tgt.invuln > 0.0:
			continue
		if absf(tgt.position.x - position.x) > radius + tgt.radius:
			continue
		if absf(tgt.position.y - position.y) > 26.0 + (14.0 if kind == "wave" else 0.0):
			continue
		if kind != "wave" and (z < tgt.z - 12.0 or z > tgt.z + tgt.height + 12.0):
			continue
		if kind == "wave" and tgt.z > 60.0:
			continue
		var i := info.duplicate()
		i["dir"] = signf(vel.x) if vel.x != 0.0 else 1.0
		if tgt.take_hit(i, s):
			hit_list.append(tgt)
			if s != null and s.has_method("register_hits"):
				s.register_hits([tgt], i, false)
			if explode > 0.0:
				_finish(false)
				return
			if not pierce:
				done = true
				queue_free()
				return
	if life <= 0.0:
		_finish(true)
		return
	queue_redraw()


func _steer(delta: float) -> void:
	var best = null
	var bd := 600.0
	for tgt in stage.get_targets(team):
		if tgt.is_prop or hit_list.has(tgt):
			continue
		var d: float = tgt.position.distance_to(position)
		if d < bd:
			bd = d
			best = tgt
	if best != null:
		var want: Vector2 = (best.position - position).normalized() * maxf(vel.length(), 420.0)
		vel = vel.lerp(want, clampf(delta * 3.5, 0.0, 1.0))
		z = lerpf(z, best.z + best.height * 0.55, delta * 3.0)


func _finish(expired: bool) -> void:
	if done:
		return
	done = true
	if explode > 0.0:
		var s = src if is_instance_valid(src) else null
		var hits: Array = stage.aoe(position, explode, info, team, s)
		if s != null and s.has_method("register_hits"):
			s.register_hits(hits, info, true)
		var col := Color(1.0, 0.5, 0.15) if kind == "fireball" else Color(0.75, 0.55, 1.0)
		if kind == "arrow":
			col = Color(1.0, 0.8, 0.4)
		stage.spawn_fx("explosion", position, {"radius": explode, "color": col})
		stage.add_shake(6.0 if explode > 90.0 else 3.0)
	elif expired and kind in ["dark_orb", "bolt", "bolt_big", "soul"]:
		stage.spawn_fx("hit", position + Vector2(0, -z), {"color": Color(0.7, 0.5, 1.0)})
	queue_free()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, radius * 0.8, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var p := Vector2(0, -z)
	var d := vel.normalized() if vel.length() > 1.0 else Vector2.RIGHT
	d = Vector2(d.x, d.y * 0.3 - vz / maxf(vel.length(), 1.0) * 0.5).normalized()
	match kind:
		"arrow", "enemy_arrow":
			var shaft := Color(0.72, 0.58, 0.38) if kind == "arrow" else Color(0.45, 0.2, 0.2)
			draw_line(p - d * 26.0, p + d * 8.0, shaft, 2.5)
			draw_colored_polygon(PackedVector2Array([p + d * 14.0, p + d * 6.0 + Vector2(-d.y, d.x) * 4.0, p + d * 6.0 - Vector2(-d.y, d.x) * 4.0]),
				Color(0.85, 0.85, 0.9) if kind == "arrow" else Color(0.9, 0.3, 0.25))
			draw_line(p - d * 26.0, p - d * 18.0 + Vector2(-d.y, d.x) * 4.0, Color(0.9, 0.9, 0.85, 0.8), 2.0)
			draw_line(p - d * 30.0, p - d * 60.0, Color(1, 1, 1, 0.12), 2.0)
		"pierce":
			draw_line(p - d * 90.0, p + d * 20.0, Color(1.0, 0.95, 0.7, 0.35), 14.0)
			draw_line(p - d * 60.0, p + d * 16.0, Color(1.0, 1.0, 0.9), 4.0)
			draw_circle(p + d * 16.0, 8.0, Color(1.0, 0.9, 0.5, 0.8))
		"bolt", "bolt_big":
			var r := 8.0 if kind == "bolt" else 14.0
			draw_line(p - d * r * 4.0, p, Color(0.6, 0.45, 1.0, 0.25), r * 1.4)
			draw_circle(p, r * 1.8, Color(0.6, 0.4, 1.0, 0.2))
			draw_circle(p, r, Color(0.75, 0.6, 1.0))
			draw_circle(p, r * 0.5, Color(1, 1, 1, 0.9))
		"fireball":
			var fl := 1.0 + 0.12 * sin(t * 40.0)
			draw_line(p - d * 60.0, p, Color(1.0, 0.4, 0.1, 0.25), 22.0)
			draw_circle(p, 26.0 * fl, Color(1.0, 0.35, 0.05, 0.3))
			draw_circle(p, 17.0 * fl, Color(1.0, 0.55, 0.15))
			draw_circle(p, 9.0, Color(1.0, 0.92, 0.6))
		"soul":
			draw_line(p - d * 40.0, p, Color(0.5, 1.0, 0.7, 0.2), 10.0)
			draw_circle(p, 12.0, Color(0.5, 1.0, 0.7, 0.25))
			draw_circle(p, 7.0, Color(0.75, 1.0, 0.85))
			draw_circle(p + Vector2(3, -2), 1.8, Color(0.05, 0.2, 0.1))
		"dark_orb":
			draw_circle(p, 20.0, Color(0.5, 0.1, 0.7, 0.25))
			draw_circle(p, 12.0, Color(0.35, 0.05, 0.45))
			draw_arc(p, 12.0, t * 8.0, t * 8.0 + 4.0, 10, Color(0.9, 0.4, 1.0), 2.0)
		"wave":
			var w := 40.0
			var h := 110.0
			draw_colored_polygon(PackedVector2Array([Vector2(-d.x * w, 0), Vector2(d.x * 10.0, -h * 0.5),
				Vector2(d.x * w * 0.6, -h), Vector2(d.x * w * 0.2, -h * 0.4), Vector2(-d.x * w * 0.4, 0)]), Color(1.0, 0.25, 0.2, 0.6))
			draw_line(Vector2(d.x * 10.0, -h * 0.5), Vector2(d.x * w * 0.6, -h), Color(1.0, 0.8, 0.7, 0.9), 3.0)
