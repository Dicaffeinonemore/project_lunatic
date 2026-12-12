class_name Hud
extends Control
## 화면을 최대한 가리지 않는 간소화 HUD.
## 좌상단: 석상·레벨·목숨·HP/MP·스킬  /  좌하단: 직업·골드·경험치  /  우하단: 퀵슬롯
## 상단 중앙: 보스 체력(보스전에만)  /  우측: 콤보 카운터(때릴 때만)

var player_hud := preload("res://scripts/ui/player_hud.gd").new()
var stage = null
var player: Player = null
var mode := "stage"
var banner_text := ""
var banner_sub := ""
var banner_t := 0.0
var banner_dur := 1.0
var toast_text := ""
var toast_t := 0.0
var prompt_text := ""
var show_help := false
var hp_ghost := 1.0
var screen_flash := Color(0, 0, 0, 0)
var last_ms := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	last_ms = Time.get_ticks_msec()


func banner(text: String, sub: String = "", dur: float = 2.5) -> void:
	banner_text = text
	banner_sub = sub
	banner_t = dur
	banner_dur = dur


func toast(text: String) -> void:
	toast_text = text
	toast_t = 1.6


func flash(c: Color) -> void:
	screen_flash = c


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var rd := float(now - last_ms) / 1000.0
	last_ms = now
	banner_t -= rd
	toast_t -= rd
	screen_flash.a = maxf(0.0, screen_flash.a - rd * 1.5)
	if Input.is_action_just_pressed("help"):
		show_help = not show_help
	if player != null:
		var r := player.hp / maxf(player.max_hp, 1.0)
		hp_ghost = r if r > hp_ghost else move_toward(hp_ghost, r, rd * 0.5)
	queue_redraw()


func _txt(pos: Vector2, s: String, fsize: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	var f: Font = GameState.font
	draw_string_outline(f, pos, s, align, width, fsize, 4, Color(0, 0, 0, 0.75 * col.a))
	draw_string(f, pos, s, align, width, fsize, col)


func _bar(r: Rect2, ratio: float, col: Color, ghost: float = -1.0) -> void:
	draw_rect(r.grow(1.0), Color(0, 0, 0, 0.6))
	draw_rect(r, Color(0.08, 0.06, 0.07, 0.8))
	if ghost > ratio:
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ghost, 0.0, 1.0), r.size.y)), Color(1.0, 0.9, 0.8, 0.5))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y)), col)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0.0, 1.0), r.size.y * 0.35)), Color(1, 1, 1, 0.15))


func _draw() -> void:
	var vs := size
	_vignette(vs)
	if screen_flash.a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, vs), screen_flash)
	if player != null and is_instance_valid(player):
		_draw_status()
		if mode == "stage":
			_draw_quickslot(vs)
			_draw_combo(vs)
	if mode == "stage" and stage != null:
		_draw_boss(vs)
		if stage.show_go():
			var a := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
			_txt(Vector2(vs.x - 150, vs.y * 0.45), "GO ▶", 30, Color(1.0, 0.85, 0.45, a))
	if banner_t > 0.0:
		var a2 := clampf(minf(banner_t, banner_dur - banner_t) * 3.0, 0.0, 1.0)
		var y := vs.y * 0.3
		draw_rect(Rect2(0, y - 46, vs.x, 74 if banner_sub != "" else 56), Color(0, 0, 0, 0.45 * a2))
		_txt(Vector2(0, y), banner_text, 34, Color(0.95, 0.82, 0.55, a2), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		if banner_sub != "":
			_txt(Vector2(0, y + 26), banner_sub, 16, Color(0.85, 0.8, 0.75, a2), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if toast_t > 0.0:
		_txt(Vector2(0, vs.y - 96), toast_text, 16, Color(1, 0.95, 0.85, clampf(toast_t * 2.0, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if prompt_text != "":
		var pw := 280.0
		draw_rect(Rect2(vs.x * 0.5 - pw * 0.5, vs.y - 74, pw, 30), Color(0, 0, 0, 0.55))
		_txt(Vector2(vs.x * 0.5 - pw * 0.5, vs.y - 53), prompt_text, 16, Color(1.0, 0.88, 0.6), HORIZONTAL_ALIGNMENT_CENTER, pw)
	_txt(Vector2(0, 24), "F1 조작법 · Esc 메뉴", 12, Color(0.8, 0.75, 0.7, 0.45), HORIZONTAL_ALIGNMENT_RIGHT, vs.x - 16.0)
	if show_help:
		_draw_help(vs)


func _vignette(vs: Vector2) -> void:
	var c0 := Color(0, 0, 0, 0)
	var c1 := Color(0, 0, 0, 0.55)
	var e := 140.0
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(vs.x, 0), Vector2(vs.x, e), Vector2(0, e)]), PackedColorArray([c1, c1, c0, c0]))
	draw_polygon(PackedVector2Array([Vector2(0, vs.y - e), Vector2(vs.x, vs.y - e), Vector2(vs.x, vs.y), Vector2(0, vs.y)]), PackedColorArray([c0, c0, c1, c1]))
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(e, 0), Vector2(e, vs.y), Vector2(0, vs.y)]), PackedColorArray([c1, c0, c0, c1]))
	draw_polygon(PackedVector2Array([Vector2(vs.x - e, 0), Vector2(vs.x, 0), Vector2(vs.x, vs.y), Vector2(vs.x - e, vs.y)]), PackedColorArray([c0, c1, c1, c0]))


func _draw_status() -> void:
	player_hud.draw_player(self, Vector2(18, 14), player, hp_ghost)
	var g := GameState.gold
	var y := size.y - 24.0
	if mode == "stage" and stage != null:
		g += int(stage.run_gold)
		if stage.chain > 0:
			_txt(Vector2(18, y - 20), "연속 진행 x%.2f" % (1.0 + 0.25 * float(stage.chain)), 12, Color(1.0, 0.6, 0.4, 0.8))
	_txt(Vector2(18, y), GameState.class_title(), 13, Color(0.93, 0.86, 0.72))
	_txt(Vector2(18, y), "%d G" % g, 13, Color(1.0, 0.83, 0.42), HORIZONTAL_ALIGNMENT_RIGHT, 152)
	_bar(Rect2(18, y + 5, 152, 2), float(GameState.xp) / maxi(1, GameState.xp_to_next()), Color(0.9, 0.78, 0.4))


func _draw_quickslot(vs: Vector2) -> void:
	var owned := GameState.owned_quick_items()
	var sel := GameState.quick_selected()
	var big := 48.0
	var sm := 30.0
	var cx := vs.x - 18.0 - sm - 6.0 - big * 0.5
	var cy := vs.y - 18.0 - big * 0.5
	var rb := Rect2(cx - big * 0.5, cy - big * 0.5, big, big)
	draw_rect(rb, Color(0.04, 0.03, 0.05, 0.78))
	draw_rect(rb, Color(0.86, 0.68, 0.38, 0.9), false, 1.5)
	_txt(Vector2(rb.position.x + 3, rb.position.y + 12), "R", 10, Color(0.85, 0.8, 0.7, 0.8))
	if sel == "":
		_txt(Vector2(rb.position.x, cy + 6), "-", 16, Color(0.6, 0.55, 0.5), HORIZONTAL_ALIGNMENT_CENTER, big)
		return
	Fig.item_icon(self, sel, Vector2(cx, cy), 36.0)
	_txt(Vector2(rb.position.x, rb.end.y - 3), str(GameState.item_count(sel)), 13, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, big - 4)
	if owned.size() > 1:
		var idx := owned.find(sel)
		var prev: String = owned[posmod(idx - 1, owned.size())]
		var nxt: String = owned[posmod(idx + 1, owned.size())]
		var lp := Vector2(rb.position.x - 6.0 - sm * 0.5, cy + 6)
		var rp := Vector2(rb.end.x + 6.0 + sm * 0.5, cy + 6)
		for pair in [[lp, prev, "Q"], [rp, nxt, "E"]]:
			var c: Vector2 = pair[0]
			var r := Rect2(c - Vector2(sm, sm) * 0.5, Vector2(sm, sm))
			draw_rect(r, Color(0.04, 0.03, 0.05, 0.6))
			Fig.item_icon(self, pair[1], c, 22.0, 0.6)
			_txt(Vector2(r.position.x, r.end.y + 11), pair[2], 10, Color(0.8, 0.75, 0.7, 0.6), HORIZONTAL_ALIGNMENT_CENTER, sm)
	if player.slot_flash > 0.0:
		var a := clampf(player.slot_flash * 2.0, 0.0, 1.0)
		_txt(Vector2(vs.x - 320, rb.position.y - 10), str(DB.ITEMS[sel]["name"]), 14, Color(1, 0.92, 0.75, a), HORIZONTAL_ALIGNMENT_RIGHT, 300)


func _draw_combo(vs: Vector2) -> void:
	if player.combo_hits < 2 or player.combo_timer <= 0.0:
		return
	var a := clampf(player.combo_timer, 0.0, 1.0)
	_txt(Vector2(vs.x - 260, 190), "%d" % player.combo_hits, 40, Color(1.0, 0.82, 0.45, a), HORIZONTAL_ALIGNMENT_RIGHT, 190)
	_txt(Vector2(vs.x - 66, 190), "HIT", 16, Color(1.0, 0.7, 0.4, a))


func _draw_boss(vs: Vector2) -> void:
	var b = stage.boss
	if b == null or not is_instance_valid(b) or b.dead:
		return
	var w := minf(520.0, vs.x * 0.5)
	var x := (vs.x - w) * 0.5
	_txt(Vector2(x, 30), b.boss_name, 15, Color(0.95, 0.8, 0.7))
	_bar(Rect2(x, 38, w, 8), b.hp / maxf(b.max_hp, 1.0), Color(0.62, 0.08, 0.16) if not b.phase2 else Color(0.85, 0.1, 0.12))
	draw_rect(Rect2(x, 49, w * clampf(b.stagger / maxf(b.stagger_max, 1.0), 0.0, 1.0), 2), Color(1.0, 0.85, 0.4, 0.7))


func _draw_help(vs: Vector2) -> void:
	var lines := UIKit.controls_text().split("\n")
	var w := 560.0
	var h := 46.0 + float(lines.size()) * 24.0
	var r := Rect2((vs.x - w) * 0.5, (vs.y - h) * 0.5, w, h)
	draw_rect(r, Color(0.03, 0.02, 0.04, 0.9))
	draw_rect(r, Color(0.6, 0.46, 0.28, 0.9), false, 1.0)
	_txt(Vector2(r.position.x, r.position.y + 30), "조작법  (F1 닫기)", 18, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
	for i in lines.size():
		_txt(Vector2(r.position.x + 26, r.position.y + 60 + float(i) * 24.0), lines[i], 15, UIKit.TEXT)
