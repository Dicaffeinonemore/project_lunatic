class_name TutorialArena
extends Node2D
## 조작 안내의 연습장: 프롤로그 01 구역 정지 화면 위에 영웅 하나와 맞아 주는 허수아비(도적) 하나.
## 새 전투 코어(Fighter)가 부르는 아레나 함수를 갖췄다 (scripts/fight/fighter.gd 머리말).
## 영웅의 기술 재사용 대기는 늘 0으로 둔다(연습용). 허수아비는 공격하지 않고, 쓰러지면 곧 일어난다.

const ZONES_JSON := "res://assets/prologue/maps/zones.json"
const VIEW := Vector2(608, 342)
const ZOOM := 0.8
const CENTER_X := 640.0
const HERO_START := Vector2(470, 610)
const DUMMY_START := Vector2(760, 610)
const LEFT := 300.0
const RIGHT := 980.0

var hero: Fighter
var dummy: Fighter
var walk_top := 507.0
var walk_bottom := 688.0
var with_dummy := true
var freeze := 0.0
var shake := 0.0

var _actors: Node2D
var _sparks: Node2D
var _cam: Camera2D
var _spark_list: Array = []
var _revive_t := -1.0
var _lighting := {}


func _ready() -> void:
	var zone: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ZONES_JSON))["zones"][0]
	walk_top = float(zone["walk"][0])
	walk_bottom = float(zone["walk"][1])
	_lighting = zone.get("lighting", {})
	var still := Sprite2D.new()
	still.centered = false
	still.texture = load(zone["still"])
	var s := float(zone["sourceScale"])
	still.scale = Vector2(s, s)
	still.z_index = -10
	add_child(still)
	_actors = Node2D.new()
	_actors.y_sort_enabled = true
	add_child(_actors)
	_sparks = Node2D.new()
	_sparks.z_index = 5
	_sparks.draw.connect(_draw_sparks)
	add_child(_sparks)
	_cam = Camera2D.new()
	_cam.zoom = Vector2(ZOOM, ZOOM)
	_cam.position = Vector2(CENTER_X, 720.0 - VIEW.y / ZOOM * 0.5)
	add_child(_cam)
	_cam.make_current()


## 영웅을 (다시) 세운다. 조종은 ctrl이 맡는다
func set_hero(id: String, ctrl: FighterController) -> void:
	if hero != null:
		hero.queue_free()
	hero = Fighter.new().setup(id, ctrl)
	hero.arena = self
	_actors.add_child(hero)
	hero.set_lighting(_lighting.get(hero.art, {}))
	if dummy == null:
		dummy = Fighter.new().setup("bandit_sword", null)
		dummy.arena = self
		dummy.died.connect(func(_f: Fighter) -> void: _revive_t = 0.9)
		_actors.add_child(dummy)
	reset()


func reset() -> void:
	if hero != null:
		hero.position = HERO_START
		hero.z = 0.0
		hero.knock = Vector2.ZERO
		hero.facing = 1
		hero.invuln = 0.0
		hero._enter("free")
	if dummy != null:
		dummy.revive(1.0)
		dummy.invuln = 0.0
		dummy.z = 0.0
		dummy.knock = Vector2.ZERO
		dummy.position = DUMMY_START
		dummy.facing = -1
		dummy.last_hit_age = 99.0
		dummy.visible = with_dummy
		_revive_t = -1.0
	_spark_list.clear()


func _physics_process(dt: float) -> void:
	if hero == null:
		return
	hero.skill_cd = 0.0
	hero.ult_cd = 0.0
	if _revive_t >= 0.0:
		_revive_t -= dt
		if _revive_t < 0.0:
			dummy.revive(1.0)
			dummy.invuln = 0.0
	shake = move_toward(shake, 0.0, dt * 30.0)
	_cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake) * 0.6)
	_step_sparks(dt)
	if freeze > 0.0:
		freeze -= dt
		return
	hero.step(dt)
	if with_dummy and dummy != null:
		dummy.step(dt)
		if not dummy.dead and dummy.hp < dummy.max_hp * 0.35 and dummy.st == "free":
			dummy.hp = dummy.max_hp


# ------------------------------------------------------------ 아레나 (Fighter가 부른다) ----
func foes_of(f: Fighter) -> Array:
	if not with_dummy:
		return []
	var o := dummy if f == hero else hero
	return [] if o == null or o.dead else [o]


func nearest_foe(f: Fighter) -> Fighter:
	var list := foes_of(f)
	return list[0] if not list.is_empty() else null


func may_attack(_f: Fighter) -> bool:
	return true


func clamp_ground(_f: Fighter, pos: Vector2) -> Vector2:
	return Vector2(clampf(pos.x, LEFT, RIGHT), clampf(pos.y, walk_top, walk_bottom))


func spot_ok(x: float) -> bool:
	return x > LEFT and x < RIGHT


func zone_right() -> float:
	return RIGHT


func walk_mid() -> float:
	return (walk_top + walk_bottom) * 0.5


func on_hit(attacker: Fighter, target: Fighter, info: Dictionary) -> void:
	var heavy: bool = info.get("knockdown", false)
	freeze = maxf(freeze, 0.09 if heavy else 0.05)
	shake = maxf(shake, 7.0 if heavy else 3.0)
	var p := target.position + Vector2(-float(info["dir"]) * target.radius * 0.3, -target.z - target.height * 0.55)
	_spark_list.append({"pos": p, "t": 0.0, "big": heavy, "hero": attacker == hero})


func _step_sparks(dt: float) -> void:
	for s in _spark_list.duplicate():
		s["t"] += dt
		if s["t"] > 0.22:
			_spark_list.erase(s)
	_sparks.queue_redraw()


func _draw_sparks() -> void:
	for s in _spark_list:
		var k: float = s["t"] / 0.22
		var r: float = (26.0 if s["big"] else 16.0) * (0.5 + k)
		var c := Color(1.0, 0.85, 0.55, 1.0 - k)
		for a in 6:
			var ang := float(a) * TAU / 6.0 + float(s["pos"].x)
			_sparks.draw_line(s["pos"], s["pos"] + Vector2(cos(ang), sin(ang)) * r, c, 3.0)
		_sparks.draw_circle(s["pos"], r * 0.35, Color(1, 1, 1, 0.8 * (1.0 - k)))
