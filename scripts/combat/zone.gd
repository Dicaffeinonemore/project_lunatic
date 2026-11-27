class_name Zone
extends Node2D
## 지속형 장판 (화살비 등). tick 마다 범위 피해.

var stage = null
var kind := "rain"
var radius := 140.0
var dur := 1.5
var tick := 0.2
var tick_t := 0.0
var info: Dictionary = {}
var team := 0
var src = null
var t := 0.0


func _physics_process(delta: float) -> void:
	t += delta
	tick_t -= delta
	if tick_t <= 0.0:
		tick_t = tick
		var s = src if is_instance_valid(src) else null
		var hits: Array = stage.aoe(position, radius, info, team, s)
		if s != null and s.has_method("register_hits"):
			s.register_hits(hits, info, false)
	if t >= dur:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a := clampf(minf(t * 4.0, (dur - t) * 4.0), 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, radius, Color(0.9, 0.9, 0.7, 0.08 * a))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(0.9, 0.85, 0.6, 0.35 * a), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if kind == "rain":
		for i in 14:
			var k := float(i)
			var ph := fposmod(t * 3.2 + k * 0.137, 1.0)
			var x := (fposmod(k * 47.3, 2.0) - 1.0) * radius * 0.9
			var gy := (fposmod(k * 23.7, 2.0) - 1.0) * radius * 0.36
			var y := lerpf(-560.0, gy, ph)
			draw_line(Vector2(x - 6.0, y - 36.0), Vector2(x, y), Color(0.95, 0.9, 0.75, 0.8 * a), 2.0)
