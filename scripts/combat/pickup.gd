class_name Pickup
extends Node2D
## 드롭 아이템: 금화, 소모품, 미감정 보물. 가까이 가면 자동으로 줍는다.

var stage = null
var kind := "gold"
var amount := 1
var item_id := ""
var z := 30.0
var vz := 320.0
var vel := Vector2.ZERO
var t := 0.0
var magnet := false


func _physics_process(delta: float) -> void:
	t += delta
	if z > 0.0 or vz != 0.0:
		vz -= 1800.0 * delta
		z += vz * delta
		if z <= 0.0:
			z = 0.0
			vz = -vz * 0.4 if absf(vz) > 200.0 else 0.0
	position += vel * delta
	vel = vel.move_toward(Vector2.ZERO, 500.0 * delta)
	var p = stage.player
	if p != null and is_instance_valid(p) and not p.dead and t > 0.45:
		var d: float = position.distance_to(p.position)
		if magnet or d < 120.0:
			position = position.move_toward(p.position, (700.0 if magnet else 260.0) * delta)
		if d < 36.0:
			_collect()
			return
	queue_redraw()


func _collect() -> void:
	match kind:
		"gold":
			stage.run_gold += amount
			stage.spawn_fx("text", position + Vector2(0, -40), {"text": "+%d G" % amount, "color": Color(1.0, 0.85, 0.4), "size": 16})
		"item":
			if GameState.add_item(item_id):
				stage.spawn_fx("text", position + Vector2(0, -40), {"text": str(DB.ITEMS[item_id]["name"]), "color": Color(0.8, 1.0, 0.8), "size": 16})
			else:
				stage.run_gold += 20
				stage.spawn_fx("text", position + Vector2(0, -40), {"text": "가득 참 → +20 G", "color": Color(1.0, 0.85, 0.4), "size": 16})
		"treasure":
			stage.run_treasure += 1
			stage.spawn_fx("text", position + Vector2(0, -40), {"text": "미감정 보물!", "color": Color(0.85, 0.6, 1.0), "size": 18})
	queue_free()


func _draw() -> void:
	var bob := sin(t * 5.0) * 3.0 if z <= 0.0 else 0.0
	var p := Vector2(0, -z - 10.0 + bob)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 10.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	match kind:
		"gold":
			var w := absf(cos(t * 6.0)) * 7.0 + 1.5
			draw_set_transform(p, 0.0, Vector2(w / 8.0, 1.0))
			draw_circle(Vector2.ZERO, 8.0, Color(0.95, 0.75, 0.25))
			draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.88, 0.45))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"item":
			draw_circle(p, 18.0, Color(1, 1, 1, 0.08))
			Fig.item_icon(self, item_id, p, 26.0)
		"treasure":
			draw_circle(p, 20.0, Color(0.7, 0.4, 1.0, 0.15 + 0.08 * sin(t * 6.0)))
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -12), p + Vector2(10, -2), p + Vector2(0, 12), p + Vector2(-10, -2)]), Color(0.7, 0.45, 1.0))
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -12), p + Vector2(4, -2), p + Vector2(0, 6), p + Vector2(-4, -2)]), Color(0.92, 0.82, 1.0))
