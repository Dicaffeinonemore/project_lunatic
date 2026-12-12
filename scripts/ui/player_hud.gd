extends RefCounted
## 두 전투 모드가 공유하는 196×68 HUD. 모든 위치는 좌상단 기준 월드 픽셀이다.
const PORTRAITS := preload("res://assets/ui/player/portraits.png")
const CLASSES := preload("res://assets/ui/player/classes.png")
const ICONS := preload("res://assets/ui/player/skills.png")
const DIGITS := preload("res://assets/ui/player/numerals.svg")
const BUSTS := {
	"warrior": [PORTRAITS, Rect2(122, 76, 700, 708)],
	"archer": [PORTRAITS, Rect2(938, 92, 714, 692)],
	"bruiser": [CLASSES, Rect2(64, 129, 780, 672)],
	"mage": [CLASSES, Rect2(921, 74, 782, 727)],
}
const SKILL_ICONS := {
	"w_rush": 0, "w_whirl": 1, "bz_frenzy": 2, "pl_judgment": 5,
	"a_multishot": 3, "a_backstep": 4, "sn_pierce": 5, "rg_rain": 0,
	"b_slam": 2, "b_charge": 0, "jg_quake": 5, "ex_execute": 2,
	"m_fireball": 0, "m_nova": 1, "el_meteor": 2, "wl_souls": 4,
}
const INK := Color("160d16")
const IVORY := Color("ffe6aa")
const SLOT := 21
const INFINITE := -1

var rail := _box(IVORY, 6)
var track := _box(Color("100d17"), 5)
var red := _box(Color("fa172c"), 3)
var blue := _box(Color("008fff"), 3)
var inactive_blue := _box(Color("2865a0"), 3)
var ghost := _box(Color("ffc990"), 3)
var socket := _box(INK, 4)
var rim := _box(Color.TRANSPARENT, 4)


func _init() -> void:
	rail.shadow_color = Color(0.04, 0, 0.04, 0.9)
	rail.shadow_size = 2
	rim.set_border_width_all(1)
	rim.border_color = IVORY


func _box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.anti_aliasing_size = 0.6
	return box


func draw_hero(c: Control, pos: Vector2, hero: Fighter) -> void:
	# 프롤로그는 무한 부활, 성장·마나 소모·액티브 스킬은 미구현이다.
	var knight := hero.art == "barel"
	var kind := "warrior" if knight else "archer"
	var hp := hero.hp / hero.max_hp
	_draw_frame(c, pos, kind, hp, 1.0, hp, 1, INFINITE, hero.dead, inactive_blue)
	for i in 3:
		_slot(c, pos, i, i if knight else i + 3, false)


func draw_player(c: Control, pos: Vector2, player: Player, hp_ghost: float) -> void:
	_draw_frame(c, pos, player.cls_id, player.hp / player.max_hp, player.mp / player.max_mp,
		hp_ghost, GameState.level, 0 if player.dead else 1, player.dead, blue)
	for i in 3:
		if i >= player.skills.size():
			_slot(c, pos, i, -1, false)
			continue
		var id: String = player.skills[i]
		var skill: Dictionary = DB.SKILLS[id]
		var cd: float = player.cooldowns.get(id, 0.0)
		var ready := not player.dead and not player.peaceful and player.mp >= float(skill["mp"])
		_slot(c, pos, i, SKILL_ICONS[id], ready, cd, float(skill["cd"]))


func _draw_frame(c: Control, pos: Vector2, kind: String, hp: float, mp: float, hp_ghost: float,
		level: int, lives: int, dead: bool, mana_bar: StyleBoxFlat) -> void:
	# 테두리가 초상화 뒤까지 이어진다. 실제 충전 영역은 얼굴 옆에서 시작한다.
	var top := Rect2(pos + Vector2(39, 20), Vector2(157, 13))
	var bottom := Rect2(pos + Vector2(39, 32), Vector2(153, 12))
	c.draw_style_box(rail, top)
	c.draw_style_box(rail, bottom)
	_gauge(c, top, hp, red, hp_ghost)
	_gauge(c, bottom, mp, mana_bar)
	var art: Array = BUSTS[kind]
	var bust := Rect2(pos, Vector2(56, 56))
	c.draw_texture_rect_region(art[0], Rect2(bust.position + Vector2(1, 2), bust.size), art[1], Color(0, 0, 0, 0.75))
	c.draw_texture_rect_region(art[0], bust, art[1], Color("86818a") if dead else Color.WHITE)
	_number(c, pos + Vector2(27, 57), level)
	_number(c, pos + Vector2(64, 10), lives)


func _gauge(c: Control, r: Rect2, ratio: float, bar: StyleBoxFlat, trail := 0.0) -> void:
	c.draw_style_box(track, r.grow(-1))
	var inside := r.grow(-3)
	inside.position.x += 10
	inside.size.x -= 10
	var fill := inside
	fill.size.x *= clampf(ratio, 0, 1)
	if trail > ratio:
		c.draw_style_box(ghost, Rect2(inside.position, Vector2(inside.size.x * trail, inside.size.y)))
	if fill.size.x > 0:
		c.draw_style_box(bar, fill)
		if fill.size.x > 3:
			c.draw_rect(Rect2(fill.position + Vector2(1, 1), Vector2(fill.size.x - 2, 1.5)), Color(1, 1, 1, 0.42))
	for i in range(1, 4):
		var x := roundf(inside.position.x + inside.size.x * i / 4.0)
		c.draw_rect(Rect2(x, inside.position.y, 1, inside.size.y), Color(0, 0, 0, 0.72))


func _number(c: Control, center: Vector2, value: int) -> void:
	var digits := str(value) if value != INFINITE else "∞"
	for i in digits.length():
		var glyph := 10 if value == INFINITE else digits.unicode_at(i) - 48
		var offset := (i - (digits.length() - 1) * 0.5) * 12.0
		var dest := Rect2(center + Vector2(offset - 10, -10), Vector2(20, 20))
		c.draw_texture_rect_region(DIGITS, dest, Rect2(glyph * 128, 0, 128, 128))


func _slot(c: Control, pos: Vector2, i: int, icon: int, ready: bool, cd := 0.0, duration := 1.0) -> void:
	var r := Rect2(pos + Vector2(56 + i * (SLOT + 1), 44), Vector2(SLOT, SLOT))
	c.draw_style_box(socket, r)
	var inner := r.grow(-1)
	if icon >= 0:
		var src := Rect2(19 + (icon % 3) * 128, 18 + (128 if icon >= 3 else 0), 90, 90)
		c.draw_texture_rect_region(ICONS, inner, src, Color.WHITE if ready else Color("98939d"))
	if cd > 0.0:
		var cover := inner
		cover.size.y *= clampf(cd / duration, 0.0, 1.0)
		c.draw_rect(cover, Color(0, 0, 0, 0.75))
		_number(c, r.get_center().floor(), ceili(cd))
	c.draw_style_box(rim, r)
