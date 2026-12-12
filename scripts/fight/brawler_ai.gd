class_name BrawlerAI
extends FighterController
## 가까운 상대에게 다가가 공격 거리에서 때리는 단순 AI. 적, 임시 동료, 자동 테스트 봇이 함께 쓴다.
## 협동 동료 AI(혼자 할 때 비에사)를 정식으로 둘지는 아직 정하지 않았다 (docs/RELEASE_PLAN.md).

var advance := false        ## 상대가 없으면 오른쪽 끝으로 걸어간다 (테스트 봇)
var follow: Fighter = null  ## 상대가 없으면 이 파이터를 따라간다 (동료)
var combo_hold := false     ## 공격 중에도 공격을 계속 눌러 콤보를 잇는다 (영웅)

var _cooldown := 0.0
var _slot := 0.0
var _side := 0


func _init() -> void:
	_slot = randf_range(-1.0, 1.0)
	_cooldown = randf_range(0.4, 1.0)


func update(f: Fighter, dt: float) -> void:
	clear_presses()
	move = Vector2.ZERO
	aim_x = 0
	_cooldown -= dt
	if f.arena == null:
		return
	if combo_hold and f.st == "attack":
		attack = true
		return
	var target: Fighter = f.arena.nearest_foe(f)
	if target == null:
		var goal := Vector2.INF
		if follow != null and is_instance_valid(follow) and not follow.dead:
			goal = follow.position + Vector2(-90.0 * float(follow.facing), 30.0 * _slot)
		elif advance:
			goal = Vector2(f.arena.zone_right() + 200.0, f.arena.walk_mid())
		if goal != Vector2.INF:
			_steer(f, goal, 24.0)
		return

	var ai: Dictionary = f.kit.get("ai", {"pref": 90.0, "cooldown": [0.3, 0.6]})
	var pref: float = ai.get("pref", 90.0)
	if _side == 0 or absf(target.position.x - f.position.x) > pref * 2.5:
		_side = 1 if f.position.x >= target.position.x else -1
	var spot := target.position + Vector2(float(_side) * pref, _slot * 10.0)
	if f.arena.has_method("spot_ok") and not f.arena.spot_ok(spot.x):
		_side = -_side
		spot.x = target.position.x + float(_side) * pref
	var dx := absf(f.position.x - target.position.x)
	var dy := absf(f.position.y - target.position.y)
	if f.st == "free" and _cooldown <= 0.0 and f.arena.may_attack(f):
		# 필살기: 앞쪽 가까이에 둘 이상 모였을 때. 차지 샷: 같은 줄에서 떨어져 있을 때
		if f.kit.has("ult") and f.ult_cd <= 0.0 and _foes_ahead(f, target, 260.0, 60.0) >= 2:
			aim_x = 1 if target.position.x > f.position.x else -1
			f.facing = aim_x
			ult = true
			return
		if f.kit.has("charge") and f.skill_cd <= 0.0 and dx > 220.0 and dx < 600.0 and dy < 16.0 \
				and randf() < 0.02:
			aim_x = 1 if target.position.x > f.position.x else -1
			skill = true
			_cooldown = 1.0
			return
	var in_range := dx > pref - 45.0 and dx < pref + 25.0 and absf(f.position.y - target.position.y) < 16.0
	aim_x = 1 if target.position.x > f.position.x else -1
	if in_range:
		if _cooldown <= 0.0 and f.arena.may_attack(f):
			attack = true
			var cd: Array = ai.get("cooldown", [0.8, 1.5])
			_cooldown = randf_range(float(cd[0]), float(cd[1]))
	else:
		_steer(f, spot, 8.0)


func _foes_ahead(f: Fighter, target: Fighter, reach: float, depth: float) -> int:
	var dir := signf(target.position.x - f.position.x)
	var n := 0
	for o: Fighter in f.arena.foes_of(f):
		var d := (o.position.x - f.position.x) * dir
		if not o.dead and d > -20.0 and d < reach and absf(o.position.y - f.position.y) < depth:
			n += 1
	return n


func _steer(f: Fighter, goal: Vector2, dead_zone: float) -> void:
	var d := goal - f.position
	move = Vector2(
		0.0 if absf(d.x) < dead_zone else signf(d.x),
		0.0 if absf(d.y) < dead_zone * 0.5 else signf(d.y) * minf(1.0, absf(d.y) / 30.0))
