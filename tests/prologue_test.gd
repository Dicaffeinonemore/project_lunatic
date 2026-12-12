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
	for clip in ["slash1", "slash2", "kick", "slash4", "air_melee", "down"]:
		_check(HeroAtlas.has_clip("viesa", clip), "비에사 클립 " + clip)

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
	while not done[0] and st.elapsed < 1500.0:
		await get_tree().physics_frame
		if st.zone_i != last_zone:
			if last_zone >= 0:
				print("PROLOGUE:  zone %d took %.1fs (kills %d, hits %d, barel hp %d)" % [last_zone + 1, st.elapsed - zone_start, st.kills, st.hits, st.barel.hp])
			last_zone = st.zone_i
			zone_start = st.elapsed
		if st.elite() != null:
			elite_seen = true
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
