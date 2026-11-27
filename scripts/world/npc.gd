class_name Npc
extends Node2D
## 상호작용 가능한 NPC (행상인). 커다란 짐보따리와 흔들리는 등불.

var label_text := "행상인"
var campfire := false
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.42))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if campfire:
		_draw_fire(Vector2(130, 14))
	# 짐보따리
	draw_colored_polygon(Fig.ellipse(Vector2(-22, -70), 26.0, 34.0), Color(0.32, 0.24, 0.16))
	draw_line(Vector2(-40, -92), Vector2(-4, -50), Color(0.2, 0.14, 0.1), 3.0)
	draw_rect(Rect2(-44, -46, 18, 14), Color(0.4, 0.3, 0.2))
	Fig.humanoid(self, {"pos": Vector2.ZERO, "facing": -1.0, "body": Color(0.26, 0.2, 0.18), "trim": Color(0.6, 0.5, 0.3),
		"head": "hood", "weapon": "none", "arm": 0.9 + sin(t * 2.0) * 0.05, "crouch": 0.2, "lean": 0.3,
		"eyes": Color(1.0, 0.8, 0.4), "cape": Color(0.18, 0.13, 0.11)})
	# 등불
	var sway := sin(t * 2.4) * 0.25
	var top := Vector2(-30, -60)
	var lamp := top + Vector2(sin(sway), cos(sway)) * 22.0
	draw_line(top, lamp, Color(0.2, 0.18, 0.16), 2.0)
	for i in 4:
		draw_circle(lamp, 18.0 + i * 16.0, Color(1.0, 0.7, 0.3, 0.06))
	draw_rect(Rect2(lamp + Vector2(-6, -2), Vector2(12, 14)), Color(1.0, 0.78, 0.35))
	var f: Font = GameState.font
	draw_string_outline(f, Vector2(-80, -132), label_text, HORIZONTAL_ALIGNMENT_CENTER, 160, 16, 4, Color(0, 0, 0, 0.9))
	draw_string(f, Vector2(-80, -132), label_text, HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Color(1.0, 0.85, 0.5))


func _draw_fire(p: Vector2) -> void:
	for i in 5:
		draw_circle(p + Vector2(0, -20), 30.0 + float(i) * 26.0, Color(1.0, 0.55, 0.2, 0.05))
	draw_line(p + Vector2(-22, 0), p + Vector2(22, -6), Color(0.25, 0.15, 0.08), 6.0)
	draw_line(p + Vector2(-20, -6), p + Vector2(20, 2), Color(0.3, 0.18, 0.1), 6.0)
	for k in 3:
		var fl := 0.8 + 0.2 * sin(t * 14.0 + float(k) * 2.0)
		var x := (float(k) - 1.0) * 9.0
		draw_colored_polygon(PackedVector2Array([p + Vector2(x - 8, -4), p + Vector2(x + 8, -4), p + Vector2(x, -34.0 * fl - float(k % 2) * 8.0)]),
			Color(1.0, 0.5 + 0.2 * float(k % 2), 0.15, 0.9))
	draw_circle(p + Vector2(0, -8), 6.0, Color(1.0, 0.9, 0.6))