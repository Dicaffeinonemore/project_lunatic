class_name Fig
extends RefCounted
## 절차적 캐릭터/아이콘 드로잉. 외부 아트 없이 실루엣 위주의 다크 판타지 룩을 만든다.
## 좌표계: 발 밑이 (0,0), 위쪽이 -y. facing 은 x 스케일 반전으로 처리.


static func tint(c: Color, o: Dictionary) -> Color:
	var r := c
	if o.get("frozen", false):
		r = r.lerp(Color(0.62, 0.86, 1.0), 0.6)
	if o.get("burn", false):
		r = r.lerp(Color(1.0, 0.45, 0.1), 0.22)
	var fl: float = o.get("flash", 0.0)
	if fl > 0.0:
		r = r.lerp(Color.WHITE, clampf(fl, 0.0, 1.0))
	r.a *= float(o.get("alpha", 1.0))
	return r


static func ellipse(center: Vector2, rx: float, ry: float, n: int = 18) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func humanoid(ci: CanvasItem, o: Dictionary) -> void:
	var base: Vector2 = o.get("pos", Vector2.ZERO)
	var s: float = o.get("scale", 1.0)
	var f: float = o.get("facing", 1.0)
	ci.draw_set_transform(base, float(o.get("rot", 0.0)), Vector2(f * s, s))
	var body_c: Color = o.get("body", Color.GRAY)
	var body := tint(body_c, o)
	var dark := tint(body_c.darkened(0.45), o)
	var trim := tint(o.get("trim", Color(0.6, 0.6, 0.6)), o)
	var skin := tint(o.get("skin", Color(0.85, 0.7, 0.6)), o)
	var bulk: float = o.get("bulk", 1.0)
	var crouch: float = o.get("crouch", 0.0)
	var lean: float = o.get("lean", 0.0)
	var walk: float = o.get("walk", 0.0)
	var amp: float = o.get("amp", 0.0)
	var arm: float = o.get("arm", 0.6)
	var sw := sin(walk) * amp
	var hip := Vector2(lean * 3.0, -44.0 + crouch * 12.0)
	var sh := Vector2(lean * 12.0, -76.0 + crouch * 18.0)
	var head := sh + Vector2(2.0 + lean * 4.0, -15.0)

	# 뒷다리
	var bf := Vector2(-sw * 13.0 - 3.0, 0.0)
	ci.draw_polyline(PackedVector2Array([hip + Vector2(-4, 0), (hip + bf) * 0.5 + Vector2(3, 2), bf]), dark, 8.0 * bulk)
	# 망토
	var cape = o.get("cape", null)
	if cape != null:
		var cc := tint(cape, o)
		var flut := absf(sw) * 6.0 + sin(walk * 0.5) * 2.0
		ci.draw_colored_polygon(PackedVector2Array([sh + Vector2(-10, -3), sh + Vector2(4, -2),
			hip + Vector2(-12 - flut * 0.4, 30), hip + Vector2(-28 - flut, 26)]), cc)
	# 뒷팔
	var barm := PI * 0.5 + 0.35 - sw * 0.6
	ci.draw_line(sh + Vector2(-5, 3), sh + Vector2(-5, 3) + Vector2(cos(barm), sin(barm)) * 24.0, dark, 6.5 * bulk)
	# 앞다리
	var ff := Vector2(sw * 13.0 + 4.0, 0.0)
	ci.draw_polyline(PackedVector2Array([hip + Vector2(4, 0), (hip + ff) * 0.5 + Vector2(4, 2), ff]), body.darkened(0.25), 8.5 * bulk)
	ci.draw_rect(Rect2(ff + Vector2(-4, -5), Vector2(12, 5)), dark)
	ci.draw_rect(Rect2(bf + Vector2(-4, -5), Vector2(12, 5)), dark)
	# 몸통
	ci.draw_colored_polygon(PackedVector2Array([hip + Vector2(-11 * bulk, 2), hip + Vector2(11 * bulk, 2),
		sh + Vector2(14 * bulk, 0), sh + Vector2(-13 * bulk, 0)]), body)
	ci.draw_line(hip + Vector2(-11 * bulk, -2), hip + Vector2(11 * bulk, -2), trim, 3.0)
	ci.draw_circle(sh + Vector2(5, 2), 7.0 * bulk, trim)
	# 머리
	var htype: String = o.get("head", "bare")
	match htype:
		"helm", "horns":
			ci.draw_circle(head, 11.0, trim)
			ci.draw_rect(Rect2(head + Vector2(1, -3), Vector2(10, 3)), Color(0.05, 0.03, 0.04, trim.a))
			if htype == "horns":
				ci.draw_polyline(PackedVector2Array([head + Vector2(-4, -8), head + Vector2(-12, -18), head + Vector2(-8, -27)]), skin.darkened(0.2), 4.0)
				ci.draw_polyline(PackedVector2Array([head + Vector2(5, -9), head + Vector2(10, -20), head + Vector2(18, -25)]), skin.darkened(0.2), 4.0)
			else:
				ci.draw_line(head + Vector2(-8, -9), head + Vector2(-18, -14), tint(Color(0.55, 0.1, 0.1), o), 4.0)
		"hood":
			ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-13, 9), head + Vector2(-9, -12),
				head + Vector2(2, -17), head + Vector2(12, -6), head + Vector2(11, 9)]), body.darkened(0.15))
			ci.draw_circle(head + Vector2(4, 1), 6.5, Color(0.02, 0.01, 0.02, body.a))
		"hat":
			ci.draw_circle(head, 10.0, skin)
			ci.draw_colored_polygon(PackedVector2Array([head + Vector2(-17, -5), head + Vector2(17, -5),
				head + Vector2(4, -12), head + Vector2(-10, -36), head + Vector2(-6, -12)]), body.darkened(0.2))
			ci.draw_line(head + Vector2(-12, -7), head + Vector2(12, -7), trim, 2.0)
		"skull":
			ci.draw_circle(head, 10.0, skin)
			ci.draw_rect(Rect2(head + Vector2(-3, 5), Vector2(10, 6)), skin)
			ci.draw_circle(head + Vector2(4, -1), 3.0, Color(0.05, 0.02, 0.02, skin.a))
		_:
			ci.draw_circle(head, 10.0, skin)
			ci.draw_arc(head, 10.0, PI * 0.9, PI * 1.9, 10, dark, 4.0)
	var eyes: Color = o.get("eyes", Color(0, 0, 0, 0))
	if eyes.a > 0.0:
		var ec := eyes
		ec.a *= float(o.get("alpha", 1.0))
		ci.draw_circle(head + Vector2(6, -1), 2.2, ec)
		ci.draw_circle(head + Vector2(6, -1), 5.0, Color(ec.r, ec.g, ec.b, 0.25 * ec.a))
	# 앞팔 + 무기
	var dir := Vector2(cos(arm), sin(arm))
	var sp := sh + Vector2(4, 3)
	var hand := sp + dir * 24.0
	ci.draw_line(sp, hand, body.lightened(0.08), 7.0 * bulk)
	ci.draw_circle(hand, 4.0 * bulk, skin)
	weapon(ci, str(o.get("weapon", "none")), hand, dir, o)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func weapon(ci: CanvasItem, kind: String, hand: Vector2, dir: Vector2, o: Dictionary) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var steel := tint(Color(0.72, 0.74, 0.78), o)
	var iron := tint(Color(0.25, 0.24, 0.26), o)
	var wood := tint(Color(0.38, 0.25, 0.15), o)
	match kind:
		"sword":
			ci.draw_line(hand - dir * 6.0, hand + dir * 50.0, steel, 4.0)
			ci.draw_line(hand + dir * 6.0, hand + dir * 46.0, Color(1, 1, 1, 0.35 * steel.a), 1.5)
			ci.draw_line(hand + perp * 8.0, hand - perp * 8.0, tint(Color(0.6, 0.5, 0.3), o), 3.5)
		"greatsword":
			ci.draw_line(hand - dir * 10.0, hand + dir * 66.0, tint(Color(0.55, 0.5, 0.52), o), 7.0)
			ci.draw_line(hand + dir * 8.0, hand + dir * 62.0, tint(Color(0.7, 0.12, 0.1), o), 1.5)
			ci.draw_line(hand + perp * 11.0, hand - perp * 11.0, iron, 4.0)
		"club":
			var e := hand + dir * 44.0
			ci.draw_line(hand - dir * 8.0, e, iron, 7.0)
			ci.draw_circle(e, 11.0, iron)
			ci.draw_circle(e + perp * 9.0, 3.0, steel)
			ci.draw_circle(e - perp * 9.0, 3.0, steel)
			ci.draw_circle(e + dir * 9.0, 3.0, steel)
		"staff":
			var top := hand + dir * 32.0
			ci.draw_line(hand - dir * 34.0, top, wood, 4.0)
			var orb: Color = o.get("orb", Color(0.6, 0.4, 1.0))
			ci.draw_circle(top, 10.0, Color(orb.r, orb.g, orb.b, 0.22 * steel.a))
			ci.draw_circle(top, 5.5, tint(orb, o))
		"bow":
			var a := atan2(dir.y, dir.x)
			ci.draw_arc(hand, 26.0, a - 1.25, a + 1.25, 14, wood, 3.5)
			var e1 := hand + Vector2(cos(a - 1.25), sin(a - 1.25)) * 26.0
			var e2 := hand + Vector2(cos(a + 1.25), sin(a + 1.25)) * 26.0
			var pull: float = o.get("pull", 0.0)
			var mid := hand + dir * (26.0 * cos(1.25)) - dir * (pull * 16.0)
			ci.draw_polyline(PackedVector2Array([e1, mid, e2]), Color(0.85, 0.85, 0.8, 0.8 * steel.a), 1.2)
			if pull > 0.0:
				ci.draw_line(mid, mid + dir * 40.0, wood.lightened(0.2), 2.0)
		"claw":
			for k in 3:
				var off := perp * (float(k) - 1.0) * 4.0
				ci.draw_line(hand + off, hand + off + dir * 13.0 + perp * 2.0, tint(Color(0.85, 0.8, 0.7), o), 2.0)
		_:
			pass


static func beast(ci: CanvasItem, o: Dictionary) -> void:
	var base: Vector2 = o.get("pos", Vector2.ZERO)
	var s: float = o.get("scale", 1.0)
	var f: float = o.get("facing", 1.0)
	ci.draw_set_transform(base, float(o.get("rot", 0.0)), Vector2(f * s, s))
	var body_c: Color = o.get("body", Color.GRAY)
	var body := tint(body_c, o)
	var dark := tint(body_c.darkened(0.45), o)
	var walk: float = o.get("walk", 0.0)
	var amp: float = o.get("amp", 0.0)
	var crouch: float = o.get("crouch", 0.0)
	var sw := sin(walk * 1.4) * amp
	var by := -34.0 + crouch * 8.0
	# 다리
	for k in 4:
		var x := -22.0 + float(k) * 14.0
		var ph := sw if k % 2 == 0 else -sw
		ci.draw_line(Vector2(x, by + 6), Vector2(x + ph * 10.0, 0), dark if k % 2 == 0 else body.darkened(0.2), 6.0)
	# 꼬리
	ci.draw_polyline(PackedVector2Array([Vector2(-30, by - 2), Vector2(-46, by - 10 + sw * 4.0), Vector2(-58, by - 6)]), dark, 6.0)
	# 몸통
	ci.draw_colored_polygon(ellipse(Vector2(0, by), 34.0, 14.0), body)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-20, by - 10), Vector2(-4, by - 22), Vector2(18, by - 16), Vector2(22, by - 6)]), dark)
	# 머리
	var hd := Vector2(34, by - 10 - crouch * 6.0)
	ci.draw_circle(hd, 12.0, body)
	ci.draw_colored_polygon(PackedVector2Array([hd + Vector2(4, -4), hd + Vector2(24, 2), hd + Vector2(20, 8), hd + Vector2(4, 8)]), body)
	ci.draw_colored_polygon(PackedVector2Array([hd + Vector2(-6, -8), hd + Vector2(-2, -22), hd + Vector2(4, -9)]), dark)
	ci.draw_line(hd + Vector2(8, 7), hd + Vector2(22, 6), Color(0.9, 0.85, 0.8, body.a), 1.5)
	var eyes: Color = o.get("eyes", Color(1, 0.8, 0.2))
	ci.draw_circle(hd + Vector2(7, -2), 2.2, Color(eyes.r, eyes.g, eyes.b, body.a))
	ci.draw_circle(hd + Vector2(7, -2), 5.0, Color(eyes.r, eyes.g, eyes.b, 0.25 * body.a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 아이템 아이콘 (포션 병 / 속성 두루마리)
static func item_icon(ci: CanvasItem, id: String, c: Vector2, sz: float, alpha: float = 1.0) -> void:
	if not DB.ITEMS.has(id):
		if id == "up_weapon" or id == "up_armor":
			var s2 := sz / 40.0
			var col2 := Color(0.85, 0.7, 0.4, alpha)
			ci.draw_rect(Rect2(c + Vector2(-12, -14) * s2, Vector2(24, 28) * s2), Color(0.8, 0.75, 0.6, alpha))
			ci.draw_circle(c + Vector2(0, 6) * s2, 6.0 * s2, Color(0.7, 0.1, 0.1, alpha))
			ci.draw_line(c + Vector2(-7, -7) * s2, c + Vector2(7, -7) * s2, col2.darkened(0.5), 2.0 * s2)
			ci.draw_line(c + Vector2(-7, -2) * s2, c + Vector2(7, -2) * s2, col2.darkened(0.5), 2.0 * s2)
		return
	var d: Dictionary = DB.ITEMS[id]
	var col: Color = d["color"]
	col.a *= alpha
	var s := sz / 40.0
	if d["type"] == "potion":
		ci.draw_circle(c + Vector2(0, 5) * s, 12.0 * s, col.darkened(0.15))
		ci.draw_circle(c + Vector2(0, 7) * s, 9.0 * s, col)
		ci.draw_circle(c + Vector2(-4, 2) * s, 3.5 * s, Color(1, 1, 1, 0.45 * alpha))
		ci.draw_rect(Rect2(c + Vector2(-4, -13) * s, Vector2(8, 8) * s), Color(0.72, 0.7, 0.68, 0.9 * alpha))
		ci.draw_rect(Rect2(c + Vector2(-5, -18) * s, Vector2(10, 5) * s), Color(0.45, 0.3, 0.2, alpha))
	else:
		var paper := Color(0.84, 0.76, 0.58, alpha)
		ci.draw_rect(Rect2(c + Vector2(-11, -13) * s, Vector2(22, 26) * s), paper)
		ci.draw_rect(Rect2(c + Vector2(-14, -17) * s, Vector2(28, 6) * s), paper.darkened(0.3))
		ci.draw_rect(Rect2(c + Vector2(-14, 11) * s, Vector2(28, 6) * s), paper.darkened(0.3))
		var e: String = d.get("element", "")
		var sc := col.darkened(0.1)
		match e:
			"fire":
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9) * s, c + Vector2(6, 2) * s,
					c + Vector2(3, 8) * s, c + Vector2(-3, 8) * s, c + Vector2(-6, 2) * s]), sc)
				ci.draw_circle(c + Vector2(0, 4) * s, 2.5 * s, Color(1, 0.9, 0.4, alpha))
			"ice":
				for k in 3:
					var a := PI * float(k) / 3.0
					var v := Vector2(cos(a), sin(a)) * 8.0 * s
					ci.draw_line(c - v, c + v, sc.darkened(0.2), 2.0 * s)
			"thunder":
				ci.draw_polyline(PackedVector2Array([c + Vector2(3, -9) * s, c + Vector2(-3, 0) * s,
					c + Vector2(3, 0) * s, c + Vector2(-3, 9) * s]), sc.darkened(0.25), 2.5 * s)
			"holy":
				ci.draw_line(c + Vector2(0, -9) * s, c + Vector2(0, 9) * s, Color(0.8, 0.6, 0.2, alpha), 3.0 * s)
				ci.draw_line(c + Vector2(-6, -3) * s, c + Vector2(6, -3) * s, Color(0.8, 0.6, 0.2, alpha), 3.0 * s)
