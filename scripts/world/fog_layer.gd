class_name FogLayer
extends Node2D
## 전경 안개 + 구역 봉쇄 결계 + 갈림길 표지판.

var stage = null
var pal: Dictionary = {}
var t := 0.0
var y_min := 445.0
var y_max := 675.0


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	if stage == null or stage.cam == null:
		return
	var vs := get_viewport_rect().size
	var cx: float = stage.cam.position.x
	var left := cx - vs.x * 0.5 - 300.0
	var span := vs.x + 600.0
	var fog: Color = pal.get("fog", Color(0.5, 0.5, 0.6, 0.08))
	for i in 9:
		var x := left + fposmod(float(i) * 290.0 + t * (12.0 + float(i % 3) * 7.0), span)
		var y := y_max + 20.0 - float(i % 3) * 55.0
		draw_colored_polygon(Fig.ellipse(Vector2(x, y), 260.0, 26.0 + float(i % 2) * 10.0, 16), fog)
	var f: Font = GameState.font
	# 봉쇄 결계
	if stage.has_method("is_locked") and stage.is_locked():
		for side in [stage.room_left + 8.0, stage.room_right - 8.0]:
			for k in 6:
				var yy: float = y_min - 40.0 + float(k) * 45.0
				var wob := sin(t * 4.0 + float(k)) * 6.0
				draw_line(Vector2(side + wob, yy), Vector2(side - wob, yy + 45.0), Color(0.8, 0.1, 0.2, 0.35), 3.0)
			draw_rect(Rect2(side - 10.0, y_min - 40.0, 20.0, y_max - y_min + 60.0), Color(0.6, 0.05, 0.15, 0.08))
	# 갈림길
	if stage.has_method("fork_pending") and stage.fork_pending():
		var x2: float = stage.room_right - 150.0
		var mid: float = (y_min + y_max) * 0.5
		draw_line(Vector2(x2 - 200.0, mid), Vector2(stage.room_right, mid), Color(0.3, 0.25, 0.2, 0.6), 6.0)
		for k in 8:
			draw_circle(Vector2(x2 - 200.0 + float(k) * 50.0, mid + sin(float(k)) * 4.0), 9.0, Color(0.25, 0.22, 0.2))
		_sign(f, Vector2(x2, y_min + 30.0), "▲ 보물고", Color(1.0, 0.85, 0.45))
		_sign(f, Vector2(x2, y_max - 20.0), "▼ 행상인 야영지", Color(0.7, 0.9, 1.0))


func _sign(f: Font, p: Vector2, text: String, col: Color) -> void:
	draw_rect(Rect2(p + Vector2(-3, -60), Vector2(6, 60)), Color(0.2, 0.15, 0.1))
	draw_rect(Rect2(p + Vector2(-80, -86), Vector2(160, 30)), Color(0.12, 0.09, 0.07, 0.95))
	draw_rect(Rect2(p + Vector2(-80, -86), Vector2(160, 30)), Color(0.5, 0.4, 0.25), false, 1.5)
	draw_string(f, p + Vector2(-80, -64), text, HORIZONTAL_ALIGNMENT_CENTER, 160, 16, col)
