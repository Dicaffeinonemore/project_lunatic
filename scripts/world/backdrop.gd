class_name Backdrop
extends Node2D
## 다층 패럴랙스 배경: 하늘 그라데이션, 달, 원경 실루엣, 중경 장식, 원근 바닥, 소품.

var theme_id := "graveyard"
var pal: Dictionary = {}
var cam: Camera2D = null
var y_min := 445.0
var t := 0.0


func _ready() -> void:
	pal = DB.THEMES.get(theme_id, DB.THEMES["graveyard"])
	z_index = -10


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


static func hsh(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + 78.233) * 43758.5453, 1.0)


func _elements(cx: float, left: float, right: float, f: float, spacing: float) -> Array:
	var out: Array = []
	var off := cx * (1.0 - f)
	var i0 := int(floor((left - off) / spacing)) - 1
	var i1 := int(ceil((right - off) / spacing)) + 1
	for i in range(i0, i1 + 1):
		out.append(Vector2(float(i), float(i) * spacing + off + hsh(i) * spacing * 0.4))
	return out


func _draw() -> void:
	if cam == null:
		return
	var vs := get_viewport_rect().size
	var cx := cam.position.x
	var cy := cam.position.y
	var left := cx - vs.x * 0.5 - 60.0
	var right := cx + vs.x * 0.5 + 60.0
	var top := cy - vs.y * 0.5 - 60.0
	var bottom := cy + vs.y * 0.5 + 60.0
	var st: Color = pal["sky_top"]
	var sb: Color = pal["sky_bot"]
	draw_polygon(PackedVector2Array([Vector2(left, top), Vector2(right, top), Vector2(right, y_min), Vector2(left, y_min)]),
		PackedColorArray([st, st, sb, sb]))
	_draw_moon(cx, cy, vs)
	_draw_far(cx, left, right)
	_draw_mid(cx, left, right)
	_draw_ground(cx, left, right, bottom)
	_draw_props(cx, left, right)


func _draw_moon(cx: float, cy: float, vs: Vector2) -> void:
	var mc: Color = pal["moon"]
	if mc.a <= 0.01:
		return
	var p := Vector2(cx + vs.x * 0.22, cy - vs.y * 0.5 + 150.0)
	for i in range(7, 0, -1):
		draw_circle(p, 54.0 + float(i) * 20.0, Color(mc.r, mc.g, mc.b, 0.035))
	draw_circle(p, 54.0, mc)
	draw_circle(p + Vector2(16, -8), 47.0, Color(mc.darkened(0.18), 0.55))
	draw_circle(p + Vector2(-18, 10), 9.0, Color(mc.darkened(0.3), 0.5))
	draw_circle(p + Vector2(10, 22), 6.0, Color(mc.darkened(0.3), 0.5))
	draw_circle(p + Vector2(-6, -24), 5.0, Color(mc.darkened(0.3), 0.4))
	var sk: Color = pal["sky_top"]
	for i in 4:
		var cxo := fposmod(t * (10.0 + float(i) * 4.0) + float(i) * 230.0, 900.0) - 450.0
		draw_colored_polygon(Fig.ellipse(p + Vector2(cxo, 30.0 + float(i) * 22.0), 130.0, 9.0 + float(i) * 2.0, 14), Color(sk, 0.55))


func _draw_far(cx: float, left: float, right: float) -> void:
	var f := 0.12
	var col: Color = pal["far"]
	var off := cx * (1.0 - f)
	var step := 50.0
	var base := y_min - 10.0
	var kind: String = pal["far_kind"]
	if kind == "wall_arches":
		draw_rect(Rect2(left, y_min - 330.0, right - left, 330.0), col)
		for e in _elements(cx, left, right, 0.3, 260.0):
			var x: float = e.y
			draw_rect(Rect2(x - 55.0, y_min - 250.0, 110.0, 250.0), Color(0.02, 0.015, 0.02))
			draw_circle(Vector2(x, y_min - 250.0), 55.0, Color(0.02, 0.015, 0.02))
			draw_rect(Rect2(x - 80.0, y_min - 330.0, 20.0, 330.0), col.lightened(0.05))
		return
	var pts := PackedVector2Array()
	pts.append(Vector2(left, base))
	var u := floorf((left - off) / step) * step
	while u <= right - off + step:
		var i := int(u / step)
		var hgt := 70.0 + 50.0 * sin(u * 0.004) + 30.0 * sin(u * 0.011 + 1.3) + 18.0 * hsh(i)
		if kind == "pines":
			hgt += 60.0 * hsh(i * 7) * float(posmod(i, 2))
		pts.append(Vector2(u + off, base - hgt))
		u += step
	pts.append(Vector2(right, base))
	draw_colored_polygon(pts, col)
	var lit := Color(1.0, 0.6, 0.3, 0.55)
	match kind:
		"hills_castle", "castle":
			var spacing := 1500.0 if kind == "hills_castle" else 220.0
			for e in _elements(cx, left, right, 0.16, spacing):
				var i2 := int(e.x)
				if kind == "castle" and hsh(i2 * 3) < 0.3:
					continue
				var x2: float = e.y
				var w := 40.0 + hsh(i2 * 5) * 40.0
				var h := 140.0 + hsh(i2 * 11) * 120.0
				var bt := base - 60.0
				draw_rect(Rect2(x2 - w * 0.5, bt - h, w, h + 60.0), col.darkened(0.2))
				draw_colored_polygon(PackedVector2Array([Vector2(x2 - w * 0.6, bt - h), Vector2(x2 + w * 0.6, bt - h), Vector2(x2, bt - h - 60.0)]), col.darkened(0.25))
				if hsh(i2 * 13) > 0.4:
					draw_rect(Rect2(x2 - 3.0, bt - h + 30.0, 6.0, 10.0), lit)
				if kind == "hills_castle":
					for k in 3:
						var x3 := x2 + (float(k) - 1.0) * 90.0
						draw_rect(Rect2(x3 - 24.0, bt - 90.0, 48.0, 150.0), col.darkened(0.2))
						draw_rect(Rect2(x3 - 3.0, bt - 70.0, 6.0, 9.0), lit)
		"spires":
			for e in _elements(cx, left, right, 0.16, 160.0):
				var i3 := int(e.x)
				var x4: float = e.y
				var h2 := 160.0 + hsh(i3 * 3) * 200.0
				draw_colored_polygon(PackedVector2Array([Vector2(x4 - 22.0, base), Vector2(x4 + 22.0, base), Vector2(x4 + 12.0, base - h2), Vector2(x4, base - h2 - 70.0), Vector2(x4 - 12.0, base - h2)]), col.darkened(0.2))
				if hsh(i3 * 9) > 0.5:
					draw_circle(Vector2(x4, base - h2 * 0.6), 6.0, Color(0.9, 0.2, 0.4, 0.5))
		"pines":
			for e in _elements(cx, left, right, 0.2, 70.0):
				var x5: float = e.y
				var h3 := 120.0 + hsh(int(e.x) * 3) * 90.0
				draw_colored_polygon(PackedVector2Array([Vector2(x5 - 30.0, base), Vector2(x5 + 30.0, base), Vector2(x5, base - h3)]), col.darkened(0.15))


func _draw_mid(cx: float, left: float, right: float) -> void:
	var col: Color = pal["mid"]
	var base := y_min - 6.0
	var kind: String = pal["mid_kind"]
	for e in _elements(cx, left, right, 0.45, 260.0):
		var i := int(e.x)
		var x: float = e.y
		var r := hsh(i * 3)
		match kind:
			"dead_trees":
				if r < 0.35:
					continue
				var h := 180.0 + r * 160.0
				draw_colored_polygon(PackedVector2Array([Vector2(x - 12.0, base), Vector2(x + 12.0, base), Vector2(x + 4.0, base - h), Vector2(x - 4.0, base - h)]), col)
				for k in 5:
					var by := base - h * (0.35 + 0.13 * float(k))
					var dir := 1.0 if (i + k) % 2 == 0 else -1.0
					var blen := 40.0 + hsh(i * 7 + k) * 60.0
					var end := Vector2(x + dir * blen, by - blen * 0.6)
					draw_line(Vector2(x, by), end, col, 6.0 - float(k))
					draw_line(end, end + Vector2(dir * 18.0, -22.0), col, 2.0)
			"houses":
				if r < 0.25:
					continue
				var w := 150.0 + r * 60.0
				var h2 := 110.0 + hsh(i * 5) * 60.0
				draw_rect(Rect2(x - w * 0.5, base - h2, w, h2), col)
				draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.6, base - h2), Vector2(x + w * 0.6, base - h2), Vector2(x, base - h2 - 70.0)]), col.darkened(0.2))
				draw_rect(Rect2(x + w * 0.2, base - h2 - 60.0, 16.0, 40.0), col)
				for k in 2:
					var flick := 0.75 + 0.25 * sin(t * 3.0 + float(i * 3 + k))
					draw_rect(Rect2(x - w * 0.3 + float(k) * w * 0.4, base - h2 * 0.65, 18.0, 22.0), Color(1.0, 0.65, 0.3, 0.7 * flick))
			"pillars":
				if r < 0.3:
					continue
				draw_rect(Rect2(x - 26.0, base - 420.0, 52.0, 420.0), col)
				draw_rect(Rect2(x - 36.0, base - 420.0, 72.0, 22.0), col.lightened(0.04))
				draw_rect(Rect2(x - 36.0, base - 22.0, 72.0, 22.0), col.lightened(0.04))
				if r > 0.7:
					var sway := sin(t * 1.2 + float(i)) * 6.0
					draw_line(Vector2(x + 30.0, base - 380.0), Vector2(x + 50.0 + sway, base - 220.0), Color(0.15, 0.13, 0.13), 3.0)
			"arches":
				if r < 0.2:
					continue
				draw_rect(Rect2(x - 70.0, base - 380.0, 140.0, 380.0), col)
				var glass := Color(0.55, 0.1, 0.25, 0.35 + 0.1 * sin(t + float(i)))
				draw_rect(Rect2(x - 34.0, base - 300.0, 68.0, 180.0), glass)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 34.0, base - 300.0), Vector2(x + 34.0, base - 300.0), Vector2(x, base - 360.0)]), glass)
				draw_line(Vector2(x, base - 355.0), Vector2(x, base - 120.0), col, 4.0)
				draw_line(Vector2(x - 34.0, base - 220.0), Vector2(x + 34.0, base - 220.0), col, 4.0)


func _draw_ground(cx: float, left: float, right: float, bottom: float) -> void:
	var g: Color = pal["ground"]
	var g2: Color = pal["ground2"]
	draw_rect(Rect2(left, y_min - 18.0, right - left, bottom - y_min + 18.0), g)
	draw_rect(Rect2(left, y_min - 24.0, right - left, 10.0), g2)
	for yy in [y_min + 20.0, y_min + 54.0, y_min + 96.0, y_min + 146.0, y_min + 206.0]:
		draw_line(Vector2(left, yy), Vector2(right, yy), Color(g2, 0.55), 2.0)
	var sp := 150.0
	var i0 := int(floor(left / sp)) - 2
	var i1 := int(ceil(right / sp)) + 2
	for i in range(i0, i1 + 1):
		var x := float(i) * sp
		var xb := x + (x - cx) * 0.35
		draw_line(Vector2(x, y_min - 14.0), Vector2(xb, bottom), Color(g2, 0.4), 2.0)
	draw_polygon(PackedVector2Array([Vector2(left, y_min - 18.0), Vector2(right, y_min - 18.0), Vector2(right, y_min + 30.0), Vector2(left, y_min + 30.0)]),
		PackedColorArray([Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))
	draw_polygon(PackedVector2Array([Vector2(left, y_min + 130.0), Vector2(right, y_min + 130.0), Vector2(right, bottom), Vector2(left, bottom)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.5)]))


func _draw_props(cx: float, left: float, right: float) -> void:
	var kind: String = pal["prop"]
	var base := y_min - 12.0
	for e in _elements(cx, left, right, 1.0, 340.0):
		var i := int(e.x)
		var x: float = e.y
		var r := hsh(i * 17)
		match kind:
			"graves":
				if r < 0.25:
					continue
				var w := 28.0 + r * 16.0
				var h := 40.0 + hsh(i * 19) * 24.0
				var c := Color(0.22, 0.2, 0.22)
				if r > 0.7:
					draw_rect(Rect2(x - 4.0, base - h - 10.0, 8.0, h + 10.0), c)
					draw_rect(Rect2(x - 16.0, base - h + 2.0, 32.0, 7.0), c)
				else:
					draw_rect(Rect2(x - w * 0.5, base - h, w, h), c)
					draw_circle(Vector2(x, base - h), w * 0.5, c)
					draw_line(Vector2(x - 6.0, base - h + 6.0), Vector2(x + 6.0, base - h + 6.0), Color(0.12, 0.11, 0.12), 2.0)
			"torches", "lamps", "candles":
				if i % 2 != 0:
					continue
				var pole := Color(0.12, 0.1, 0.1)
				var ph := 110.0 if kind == "lamps" else (90.0 if kind == "torches" else 50.0)
				draw_rect(Rect2(x - 3.0, base - ph, 6.0, ph), pole)
				var fl := 0.8 + 0.2 * sin(t * 13.0 + float(i)) + 0.1 * sin(t * 31.0 + float(i) * 2.0)
				var fpos := Vector2(x, base - ph - 8.0)
				var lc := Color(1.0, 0.6, 0.25) if kind != "candles" else Color(1.0, 0.8, 0.5)
				for k in 4:
					draw_circle(fpos, (24.0 + float(k) * 22.0) * fl, Color(lc.r, lc.g, lc.b, 0.05))
				if kind == "lamps":
					draw_rect(Rect2(fpos + Vector2(-8, -8), Vector2(16, 18)), Color(1.0, 0.75, 0.4, 0.9))
				else:
					draw_colored_polygon(PackedVector2Array([fpos + Vector2(-6, 6), fpos + Vector2(6, 6), fpos + Vector2(0, -14.0 * fl)]), lc)
					draw_circle(fpos + Vector2(0, 3), 4.0, Color(1.0, 0.95, 0.7))
			"roots":
				if r < 0.4:
					continue
				var c2 := Color(0.08, 0.07, 0.05)
				draw_polyline(PackedVector2Array([Vector2(x - 60.0, base + 6.0), Vector2(x - 20.0, base - 10.0), Vector2(x + 10.0, base - 4.0), Vector2(x + 60.0, base + 14.0)]), c2, 7.0)
				draw_circle(Vector2(x + 30.0, base - 6.0), 5.0, Color(0.6, 0.9, 0.5, 0.25 + 0.15 * sin(t * 2.0 + float(i))))
			"bones":
				if r < 0.4:
					continue
				var bc := Color(0.6, 0.58, 0.5)
				draw_circle(Vector2(x, base - 4.0), 7.0, bc)
				draw_line(Vector2(x + 8.0, base), Vector2(x + 30.0, base - 3.0), bc, 3.0)
				draw_circle(Vector2(x + 40.0, base - 30.0), 30.0, Color(0.5, 0.7, 0.3, 0.05))
