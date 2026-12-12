extends Node
## 프롤로그 뼈대 테스트.
##   godot --headless --path . --fixed-fps 60 -- --prologue
##       봇이 바렐을 조종해 9구역을 끝까지 진행한다 (비에사 합류, 정예 격파, 끝 카드까지).
##   godot --path . -- --prologue-shots <출력 폴더>
##       창 모드. 구역마다 영상 배경으로 시작 화면과 전투 화면을 찍는다.

var fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(cond: bool, label: String) -> void:
	if not cond:
		fails += 1
	print(("  PASS " if cond else "  FAIL ") + label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--prologue-shots")
	if i >= 0:
		await _shots(args[i + 1] if i + 1 < args.size() else "user://prologue_shots")
	else:
		await _play_through()
	print("PROLOGUE DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)


func _open(p: Dictionary) -> Node:
	GameState.goto("prologue", p)
	await _frames(3)
	return GameState.main.current


func _play_through() -> void:
	print("PROLOGUE: 아틀라스·배경 메타데이터")
	_check(HeroAtlas.clip("barel", "idle").size() == 16, "바렐 대기 16장")
	_check(absf(HeroAtlas.stand_height("barel") - 136.32) < 0.01, "바렐 서 있는 키 136.32")
	var idle: Dictionary = HeroAtlas.frame_at("barel", "idle", 0.0)
	_check(absf(idle["region"].size.y * HeroAtlas.pixel_scale("barel") - 136.5) < 1.5, "대기 장 화면 키 ≈ 136")
	for clip in ["walk", "run", "dash", "jump", "air", "hurt", "down", "combo0", "combo1", "combo2"]:
		_check(HeroAtlas.has_clip("barel", clip), "바렐 클립 " + clip)
	for clip in ["idle", "walk", "run", "dash", "jump", "air", "hurt", "down", "combo0", "combo1", "combo2",
			"charge_draw", "charge_loop", "charge_release", "ult"]:
		_check(HeroAtlas.has_clip("viesa", clip), "비에사 클립 " + clip)
	_check(HeroAtlas.clip("viesa", "charge_loop").size() == 10, "비에사 모으기 반복 10장 (시트 10~19번)")
	_check(HeroAtlas.clip("viesa", "ult").size() == 25, "비에사 흑월난사 25장")
	var v_idle: Dictionary = HeroAtlas.frame_at("viesa", "idle", 0.0)
	_check(absf(v_idle["region"].size.y * HeroAtlas.pixel_scale("viesa") - 130.56) < 1.5, "비에사 대기 장 화면 키 ≈ 130.6")
	await _viesa_moves()

	var st = await _open({"auto": true, "video": false})
	_check(st != null and st.zones.size() == 9, "9구역")
	var visited: Array = []
	st.zone_entered.connect(func(z): visited.append(z))
	visited.append(st.zone_i)
	var done := [false]
	st.finished.connect(func(): done[0] = true)
	var elite_seen := false
	var zoom_bad := 0
	var zoomed_fight := false
	var card_wide := false
	var out_of_band := 0
	var last_zone := -1
	var zone_start := 0.0
	var viesa_moves := {}
	while not done[0] and st.elapsed < 1500.0:
		await get_tree().physics_frame
		if st.zone_i != last_zone:
			if last_zone >= 0:
				print("PROLOGUE:  zone %d took %.1fs (kills %d, hits %d, barel hp %d)" % [last_zone + 1, st.elapsed - zone_start, st.kills, st.hits, st.barel.hp])
			last_zone = st.zone_i
			zone_start = st.elapsed
		if st.elite() != null:
			elite_seen = true
		if st.viesa != null and st.viesa.st in ["charge", "attack"]:
			viesa_moves[st.viesa.st if st.viesa.st == "charge" else str(st.viesa.attack.get("clip", ""))] = true
		if st.mode == "card" and st.zoom_to != st.CARD_ZOOM:
			zoom_bad += 1
		if st.mode == "play" and st.zoom_to != st.PLAY_ZOOM:
			zoom_bad += 1
		if st.wave_live and st.mode == "play" and absf(st.cam.zoom.x - st.PLAY_ZOOM) < 0.001:
			zoomed_fight = true
		if st.mode == "card" and absf(st.cam.zoom.x - st.CARD_ZOOM) < 0.001:
			card_wide = true
		for h in st.heroes:
			if h.position.y < st.walk_top - 0.5 or h.position.y > st.walk_bottom + 0.5:
				out_of_band += 1
	print("PROLOGUE:  zone %d took %.1fs, total %.1fs" % [last_zone + 1, st.elapsed - zone_start, st.elapsed])
	print("PROLOGUE:  비에사 AI가 쓴 동작 %s" % [viesa_moves.keys()])
	_check(done[0], "끝 카드까지 진행")
	_check(visited.size() == 9 and visited[8] == 8, "구역 1~9 차례로 방문: %s" % [visited])
	_check(st.viesa != null, "비에사 합류")
	_check(elite_seen, "정예 등장")
	_check(st.elite() == null, "정예 격파")
	_check(st.kills >= 30, "적 처치 %d" % st.kills)
	_check(out_of_band == 0, "영웅 발이 보행 깊이 안에 있음")
	_check(zoom_bad == 0, "전투 중 확대, 카드 중 전체 화면을 목표로 함")
	_check(zoomed_fight, "웨이브 중 카메라 배율 %.2f" % st.PLAY_ZOOM)
	_check(card_wide, "구역 첫 카드는 전체 화면(배율 1)")


## 아레나 없이 비에사 기술을 한 동작씩 돌려 본다 (프롤로그 아레나가 주는 함수만 흉내 낸다)
class StubArena:
	var foes: Array = []
	var hits := 0

	func foes_of(_f) -> Array:
		return foes

	func nearest_foe(_f):
		return null

	func may_attack(_f) -> bool:
		return true

	func clamp_ground(_f, pos: Vector2) -> Vector2:
		return pos

	func zone_right() -> float:
		return 5000.0

	func walk_mid() -> float:
		return 600.0

	func on_hit(_a, _t, _info) -> void:
		hits += 1


func _spawn_test(id: String, pos: Vector2, arena) -> Fighter:
	var f := Fighter.new().setup(id, FighterController.new())
	f.position = pos
	f.arena = arena
	add_child(f)
	return f


func _viesa_moves() -> void:
	print("PROLOGUE: 비에사 기술 (1타 두 번, 차지 샷, 흑월난사)")
	var arena := StubArena.new()
	var v := _spawn_test("viesa", Vector2(200, 600), arena)
	var dt := 1.0 / 60.0

	# 1타 melee1은 주먹 두 번: 같은 적을 두 번 맞힌다
	var foe := _spawn_test("butcher", Vector2(280, 600), arena)   # 갑옷이라 경직 없이 제자리에 있다
	arena.foes = [foe]
	v.ctrl.attack = true
	v.step(dt)
	v.ctrl.attack = false
	_check(v.st == "attack" and v.attack.get("clip", "") == "combo0", "1타 = melee1")
	while v.st == "attack":
		v.step(dt)
	_check(arena.hits == 2, "1타 두 번 맞힘 (%d)" % arena.hits)

	# 차지 샷: 활 당김 → 1·2·3단계 (반복이 단계마다 빨라짐) → 저절로 발사, 멀리 꿰뚫는다
	foe.position = Vector2(700, 600)
	foe.hp = foe.max_hp
	arena.hits = 0
	v.ctrl.skill = true
	v.step(dt)
	v.ctrl.skill = false
	_check(v.st == "charge", "U(기술) → 차지 샷")
	var rate := {}
	var clips := {}
	var prev_loop := v.charge_loop
	while v.st == "charge":
		var p: Array = v.pose()
		clips[p[0]] = true
		v.step(dt)
		if v.st == "charge" and v.charge_stage > 0:
			rate[v.charge_stage] = rate.get(v.charge_stage, 0.0) + (v.charge_loop - prev_loop)
		prev_loop = v.charge_loop
	_check(clips.has("charge_draw") and clips.has("charge_loop"), "당김 → 모으기 반복 클립")
	_check(rate.size() == 3 and rate[1] < rate[2] and rate[2] < rate[3], "단계마다 반복이 빨라짐 %s" % [rate])
	_check(v.st == "attack" and v.attack.get("clip", "") == "charge_release", "3단계 뒤 저절로 발사")
	while v.st == "attack":
		v.step(dt)
	_check(arena.hits == 1, "차지 샷이 500 떨어진 적을 맞힘")
	_check(v.skill_cd > 0.0, "차지 샷 재사용 대기")

	# 흑월난사: 무적, 앞쪽을 여러 번 맞히고 마지막 화살이 넘어뜨린다
	var grunt := _spawn_test("bandit_club", Vector2(380, 600), arena)
	arena.foes = [grunt]
	arena.hits = 0
	v.facing = 1
	v.ctrl.ult = true
	v.step(dt)
	v.ctrl.ult = false
	_check(v.st == "attack" and v.attack.get("clip", "") == "ult" and v.invuln > 1.0, "I(필살기) → 흑월난사, 무적")
	while v.st == "attack":
		v.step(dt)
		grunt.step(dt)
	_check(arena.hits >= 3, "흑월난사 여러 번 맞힘 (%d)" % arena.hits)
	_check(grunt.st in ["launched", "down", "dead"], "마지막 화살에 넘어짐 (%s)" % grunt.st)
	v.ctrl.ult = true
	v.step(dt)
	_check(v.st != "attack", "흑월난사 재사용 대기")
	for f in [v, foe, grunt]:
		f.queue_free()


func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for z in 9:
		var st = await _open({"auto": true, "start_zone": z, "card_hold": 1.6})
		if st.mode == "card":
			await _frames(40)
			_save(dir, "%02d-card" % (z + 1))
		while st.mode == "card":
			await get_tree().physics_frame
		await _frames(70)
		if z == 0:
			_save(dir, "01-zoom-in")
		await _frames(80)
		_save(dir, "%02d-start" % (z + 1))
		var t := 0
		while not st.wave_live and t < 1800:
			await get_tree().physics_frame
			t += 1
		await _frames(100)
		_save(dir, "%02d-fight" % (z + 1))
	GameState.goto("title")


func _save(dir: String, name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	print("PROLOGUE: shot ", name)
