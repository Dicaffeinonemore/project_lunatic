class_name Fx
extends Node2D
## 일회성 시각 효과. on_end 콜백으로 지연 장판(경고 → 폭발)에도 쓰인다.

const DEFAULT_LIFE := {
	"hit": 0.18, "slash": 0.16, "ring": 0.4, "explosion": 0.45, "num": 0.8, "text": 1.2, "dust": 0.35,
	"warn": 0.9, "bolt": 0.32, "pillar": 0.55, "heal": 0.7, "cast": 0.3, "ice_ring": 0.55, "meteor": 0.6,
	"levelup": 1.2, "sparkle": 0.7,
}

var kind := "hit"
var life := 0.25
var max_life := 0.25
var color := Color.WHITE
var radius := 60.0
var fdir := 1
var arc := "h"
var text := ""
var vel := Vector2.ZERO
var fsize := 22
var on_end: Callable = Callable()
var seed_v := 0.0
var ended := false


func setup(o: Dictionary) -> void:
	life = float(o.get("life", DEFAULT_LIFE.get(kind, 0.3)))
	max_life = maxf(life, 0.01)
	color = o.get("color", _default_color())
	radius = float(o.get("radius", radius))
	fdir = int(o.get("facing", 1))
	arc = str(o.get("arc", "h"))
	text = str(o.get("text", ""))
	fsize = int(o.get("size", 22))
	vel = o.get("vel", Vector2.ZERO)
	seed_v = randf() * 100.0
	if kind == "num" or kind == "text":
		vel = Vector2(randf_range(-18.0, 18.0), -75.0)
	z_index = 5 if kind == "warn" else 0


func _default_color() -> Color:
	match kind:
		"ring":
			return Color(1.0, 0.8, 0.6)
		"explosion":
			return Color(1.0, 0.5, 0.2)
		"warn":
			return Color(0.8, 0.1, 0.25)
		"pillar":
			return Color(1.0, 0.95, 0.7)
		"heal":
			return Color(0.5, 1.0, 0.6)
		"ice_ring":
			return Color(0.6, 0.88, 1.0)
		"dust":
			return Color(0.6, 0.55, 0.5)
		"levelup":
			return Color(1.0, 0.85, 0.4)
	return Color(1.0, 0.95, 0.8)


func _process(delta: float) -> void:
	if ended:
		return
	life -= delta
	position += vel * delta
	if kind == "num":
		vel.y += 90.0 * delta
	if life <= 0.0:
		ended = true
		if on_end.is_valid():
			on_end.call()
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var p := clampf(1.0 - life / max_life, 0.0, 1.0)
	var a := 1.0 - p
	var f: Font = GameState.font
	match kind:
		"hit":
			for i in 7:
				var ang := seed_v + float(i) * TAU / 7.0
				var v := Vector2(cos(ang), sin(ang))
				var r1 := 6.0 + p * 26.0
				draw_line(v * r1, v * (r1 + 16.0 * (1.0 - p)), Color(color, a), 3.0)
			draw_circle(Vector2.ZERO, 12.0 * (1.0 - p), Color(1, 1, 1, a * 0.8))
		"slash":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(fdir), 0.8))
			var a0 := -1.6
			var a1 := 1.0
			match arc:
				"h2":
					a0 = -1.4
					a1 = 1.0
				"v":
					a0 = -2.2
					a1 = 1.5
				"up":
					a0 = -2.0
					a1 = 1.3
				"spin":
					a0 = seed_v
					a1 = seed_v + TAU * 0.85
			if arc == "t" or arc == "shoot" or arc == "cast":
				draw_line(Vector2(-10, 0), Vector2(radius * 1.2, 0), Color(color, a * 0.8), 10.0 * a + 2.0)
				draw_line(Vector2(0, 0), Vector2(radius * 1.25, 0), Color(1, 1, 1, a), 2.0)
			else:
				var mid := lerpf(a0, a1, minf(1.0, p * 1.6))
				draw_arc(Vector2.ZERO, radius, a0, mid, 20, Color(color, a * 0.85), 12.0 * a + 2.0)
				draw_arc(Vector2.ZERO, radius * 0.92, a0, mid, 20, Color(1, 1, 1, a), 2.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"ring":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.36))
			draw_arc(Vector2.ZERO, radius * (0.25 + 0.75 * p), 0.0, TAU, 40, Color(color, a), 10.0 * a + 2.0)
			draw_arc(Vector2.ZERO, radius * (0.15 + 0.6 * p), 0.0, TAU, 40, Color(color, a * 0.4), 4.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for i in 6:
				var x := cos(seed_v + i) * radius * 0.8 * p
				draw_circle(Vector2(x, -p * 40.0 - float(i % 3) * 10.0), 5.0 * a, Color(0.55, 0.5, 0.45, a * 0.6))
		"explosion":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2.ZERO, radius * (0.4 + 0.6 * p), Color(color, a * 0.45))
			draw_arc(Vector2.ZERO, radius * (0.5 + 0.5 * p), 0.0, TAU, 36, Color(color, a), 6.0 * a + 1.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for i in 5:
				var off := Vector2(cos(seed_v + i * 1.7) * radius * 0.4, -p * radius * 0.9 - float(i) * 8.0)
				draw_circle(off, radius * 0.3 * (1.0 - p * 0.6), Color(color.lightened(0.3), a * 0.55))
			draw_circle(Vector2(0, -radius * 0.25), radius * 0.35 * a, Color(1, 0.95, 0.8, a))
		"num":
			var sz := int(float(fsize) * (1.0 + 0.35 * maxf(0.0, 1.0 - p * 5.0)))
			var col := Color(color, minf(1.0, a * 2.0))
			draw_string_outline(f, Vector2(-40, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 80, sz, 5, Color(0, 0, 0, col.a * 0.85))
			draw_string(f, Vector2(-40, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 80, sz, col)
		"text":
			var col2 := Color(color, minf(1.0, a * 2.0))
			draw_string_outline(f, Vector2(-120, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 240, fsize, 5, Color(0, 0, 0, col2.a * 0.85))
			draw_string(f, Vector2(-120, 0), text, HORIZONTAL_ALIGNMENT_CENTER, 240, fsize, col2)
		"dust":
			for i in 4:
				var x2 := (float(i) - 1.5) * 12.0 * (1.0 + p * 2.0)
				draw_circle(Vector2(x2, -6.0 - p * 12.0), 7.0 * (0.5 + p) * a + 1.0, Color(color, a * 0.45))
		"warn":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.42))
			draw_circle(Vector2.ZERO, radius, Color(color, 0.1 + 0.08 * p))
			draw_circle(Vector2.ZERO, radius * p, Color(color, 0.25))
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(color.lightened(0.3), 0.7 + 0.3 * sin(p * 30.0)), 3.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"bolt":
			var pts := PackedVector2Array()
			var y := -720.0
			var x3 := 0.0
			while y < -20.0:
				pts.append(Vector2(x3, y))
				y += randf_range(40.0, 80.0)
				x3 = randf_range(-22.0, 22.0)
			pts.append(Vector2(0, -20))
			draw_polyline(pts, Color(1.0, 1.0, 0.6, a * 0.35), 14.0)
			draw_polyline(pts, Color(1.0, 1.0, 0.9, a), 3.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
			draw_circle(Vector2.ZERO, 50.0 * a, Color(1.0, 1.0, 0.7, a * 0.5))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"pillar":
			var w := radius * (0.6 + 0.4 * sin(p * PI))
			draw_rect(Rect2(-w * 0.5, -720, w, 720), Color(color, a * 0.35))
			draw_rect(Rect2(-w * 0.18, -720, w * 0.36, 720), Color(1, 1, 1, a * 0.6))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
			draw_circle(Vector2.ZERO, w, Color(color, a * 0.45))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"heal":
			for i in 10:
				var ang2 := seed_v + float(i) * 0.9
				var pos := Vector2(cos(ang2) * 26.0, -20.0 - p * 90.0 - float(i % 4) * 14.0)
				draw_circle(pos, 4.0 * a + 1.0, Color(color, a))
			draw_arc(Vector2(0, -45), 30.0 + p * 20.0, 0.0, TAU, 24, Color(color, a * 0.5), 2.0)
		"cast":
			draw_arc(Vector2.ZERO, 14.0 + p * 34.0, 0.0, TAU, 24, Color(color, a), 3.0)
			draw_circle(Vector2.ZERO, 8.0 * a, Color(1, 1, 1, a * 0.7))
		"ice_ring":
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
			draw_circle(Vector2.ZERO, radius * (0.3 + 0.7 * p), Color(color, a * 0.25))
			draw_arc(Vector2.ZERO, radius * (0.3 + 0.7 * p), 0.0, TAU, 48, Color(0.9, 0.97, 1.0, a), 4.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			for i in 10:
				var ang3 := seed_v + float(i) * TAU / 10.0
				var base := Vector2(cos(ang3) * radius * 0.7 * p, sin(ang3) * radius * 0.28 * p)
				draw_colored_polygon(PackedVector2Array([base + Vector2(-6, 0), base + Vector2(0, -34 * a - 6), base + Vector2(6, 0)]), Color(0.8, 0.95, 1.0, a * 0.8))
		"meteor":
			var start := Vector2(320, -760)
			var pos2 := start.lerp(Vector2(0, -20), p)
			draw_line(pos2, pos2 + (start - pos2).normalized() * 140.0, Color(1.0, 0.5, 0.1, 0.4), 30.0)
			draw_circle(pos2, 40.0, Color(1.0, 0.45, 0.1, 0.35))
			draw_circle(pos2, 26.0, Color(0.35, 0.18, 0.1))
			draw_circle(pos2, 16.0, Color(1.0, 0.6, 0.2))
		"levelup":
			draw_arc(Vector2(0, -50), 40.0 + p * 40.0, 0.0, TAU, 32, Color(color, a), 3.0)
			for i in 12:
				var ang4 := seed_v + float(i) * TAU / 12.0
				draw_circle(Vector2(cos(ang4) * 40.0, -10.0 - p * 120.0 + sin(ang4) * 10.0), 3.5 * a + 1.0, Color(color, a))
			draw_string_outline(f, Vector2(-100, -130 - p * 30.0), "LEVEL UP", HORIZONTAL_ALIGNMENT_CENTER, 200, 24, 5, Color(0, 0, 0, a))
			draw_string(f, Vector2(-100, -130 - p * 30.0), "LEVEL UP", HORIZONTAL_ALIGNMENT_CENTER, 200, 24, Color(color, a))
		"sparkle":
			for i in 6:
				var ang5 := seed_v + float(i) * TAU / 6.0
				var pos3 := Vector2(cos(ang5), sin(ang5) * 0.6) * (10.0 + p * 40.0) + Vector2(0, -30)
				draw_line(pos3 - Vector2(5, 0) * a, pos3 + Vector2(5, 0) * a, Color(color, a), 2.0)
				draw_line(pos3 - Vector2(0, 5) * a, pos3 + Vector2(0, 5) * a, Color(color, a), 2.0)
