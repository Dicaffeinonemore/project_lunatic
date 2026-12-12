extends Control
## 프롤로그 HUD: 영웅 체력, 정예 체력, 구역 이름, GO 표시, 안내 줄, 컷신 자리 카드, 일시정지, 페이드.

var stage = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if stage == null:
		return
	var vs := size
	var f: Font = GameState.font
	var t: float = stage.elapsed

	# 영웅 체력
	for k in stage.heroes.size():
		var h: Fighter = stage.heroes[k]
		var p := Vector2(24.0 + 300.0 * k, 22.0)
		var who := "%dP" % (k + 1)
		if k == 1 and stage.p2_pad < 0:
			who = "AI"
		draw_string_outline(f, p + Vector2(0, 14), "%s  %s" % [who, h.kit["name"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.8))
		draw_string(f, p + Vector2(0, 14), "%s  %s" % [who, h.kit["name"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.88, 0.75))
		var bar := Rect2(p + Vector2(0, 22), Vector2(240, 10))
		draw_rect(bar, Color(0, 0, 0, 0.65))
		var ratio: float = h.hp / h.max_hp
		draw_rect(Rect2(bar.position + Vector2(1, 1), Vector2((bar.size.x - 2) * ratio, bar.size.y - 2)),
			Color(0.45, 0.45, 0.45) if h.dead else Color(0.82, 0.2, 0.16))

	# 정예 체력
	var e: Fighter = stage.elite()
	if e != null:
		var w := minf(560.0, vs.x * 0.5)
		var r := Rect2(Vector2((vs.x - w) * 0.5, vs.y - 64.0), Vector2(w, 12))
		draw_string_outline(f, r.position + Vector2(0, -6), e.kit["name"], HORIZONTAL_ALIGNMENT_CENTER, w, 17, 4, Color(0, 0, 0, 0.8))
		draw_string(f, r.position + Vector2(0, -6), e.kit["name"], HORIZONTAL_ALIGNMENT_CENTER, w, 17, Color(1.0, 0.8, 0.6))
		draw_rect(r, Color(0, 0, 0, 0.7))
		draw_rect(Rect2(r.position + Vector2(1, 1), Vector2((w - 2) * e.hp / e.max_hp, 10)), Color(0.75, 0.12, 0.1))

	# 구역 이름
	if stage.banner_t > 0.0:
		var a := clampf(stage.banner_t / 0.6, 0.0, 1.0)
		var y := vs.y * 0.26
		var title := str(stage.zone.get("name", ""))
		draw_string_outline(f, Vector2(0, y), title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 34, 8, Color(0, 0, 0, 0.75 * a))
		draw_string(f, Vector2(0, y), title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 34, Color(1.0, 0.86, 0.7, a))
		var sub := "프롤로그  %d / %d" % [stage.zone_i + 1, stage.zones.size()]
		draw_string(f, Vector2(0, y + 30), sub, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 16, Color(0.9, 0.5, 0.4, a))

	# GO
	if stage.go_t > 0.0 and stage.mode == "play" and fmod(t, 0.6) < 0.4:
		var gp := Vector2(vs.x - 150.0, vs.y * 0.42)
		draw_string_outline(f, gp, "GO ▶", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 8, Color(0, 0, 0, 0.8))
		draw_string(f, gp, "GO ▶", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1.0, 0.85, 0.4))

	# 안내 줄 (튜토리얼 자리)
	var hint := str(stage.plan.get("hint", ""))
	if hint != "" and stage.mode == "play":
		draw_string_outline(f, Vector2(0, vs.y - 18), hint, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 15, 4, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(0, vs.y - 18), hint, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 15, Color(0.92, 0.85, 0.75, 0.85))

	# 컷신 자리 카드
	if stage.mode == "card" and not stage.card.is_empty():
		var bar_h := 84.0
		draw_rect(Rect2(0, 0, vs.x, bar_h), Color(0, 0, 0, 0.92))
		draw_rect(Rect2(0, vs.y - bar_h, vs.x, bar_h), Color(0, 0, 0, 0.92))
		var box := Rect2(Vector2(vs.x * 0.5 - 380.0, vs.y - bar_h - 120.0), Vector2(760, 108))
		draw_rect(box, Color(0.05, 0.02, 0.03, 0.86))
		draw_rect(box, Color(0.7, 0.25, 0.2, 0.9), false, 2.0)
		draw_string(f, box.position + Vector2(22, 34), str(stage.card.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.45, 0.35))
		draw_string(f, box.position + Vector2(22, 70), str(stage.card.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 44, 20, Color(0.95, 0.9, 0.82))
		if fmod(t, 0.8) < 0.55:
			draw_string(f, box.position + Vector2(0, box.size.y - 12), "J / Enter ▶   ", HORIZONTAL_ALIGNMENT_RIGHT, box.size.x, 14, Color(0.8, 0.7, 0.6))

	# 일시정지
	if stage.mode == "pause":
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.55))
		draw_string(f, Vector2(0, vs.y * 0.45), "일시정지", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 36, Color(0.95, 0.88, 0.78))
		draw_string(f, Vector2(0, vs.y * 0.45 + 40), "Esc 계속  ·  Enter 타이틀로", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 17, Color(0.8, 0.7, 0.6))

	if stage.fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, stage.fade))
