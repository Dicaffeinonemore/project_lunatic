extends Node
## 조작 체계·소리·글꼴·설정/조작 안내 화면 테스트.
##   godot --headless --path . --fixed-fps 60 -- --controls
## 설정은 user://test_settings.cfg에 쓰고 지운다 (실제 설정 파일은 건드리지 않는다).

const TEST_CFG := "user://test_settings.cfg"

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


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	_key(code, true)
	await _frames(1)
	_key(code, false)


func _run() -> void:
	Controls.settings_path = TEST_CFG
	Audio.settings_path = TEST_CFG
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	Controls.load_settings()
	_bindings()
	await _buffer()
	_audio()
	_font()
	await _screens()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	print("CONTROLS DONE fails=%d" % fails)
	Audio.quit_game(1 if fails > 0 else 0)


func _bindings() -> void:
	print("CONTROLS: 배치")
	_check(Controls.preset == "wasd", "기본 배치 = PC 액션 (WASD)")
	var want := {"move_left": KEY_A, "move_right": KEY_D, "move_up": KEY_W, "move_down": KEY_S, "jump": KEY_K,
		"attack": KEY_J, "dash": KEY_SHIFT, "special": KEY_SPACE, "magic": KEY_L, "skill_1": KEY_U, "skill_2": KEY_I,
		"skill_3": KEY_O, "skill_4": KEY_P, "skill_5": KEY_H}
	var ok := true
	for a in want:
		ok = ok and Controls.key_of(a) == want[a]
	_check(ok, "WASD 배치 14동작이 구 게임과 같다")
	_check(Controls.action_of(KEY_LEFT) == "move_left" and Controls.action_of(KEY_Z) == "attack"
		and Controls.action_of(KEY_CTRL) == "jump", "WASD 배치: 방향키·Z·Ctrl 보조 키")
	Controls.use_preset("arcade")
	_check(Controls.key_of("attack") == KEY_Z and Controls.key_of("jump") == KEY_X and Controls.key_of("special") == KEY_C,
		"아케이드 배치: Z 공격 · X 점프 · C 필살기")
	_check(Controls.alias_of(KEY_J) == "", "아케이드 배치에는 보조 키가 없다")
	Controls.use_preset("wasd")
	_check(Controls.bind("attack", KEY_K), "공격을 K로 바꾸기")
	_check(Controls.preset == "custom" and Controls.key_of("attack") == KEY_K and Controls.key_of("jump") == KEY_J,
		"사용자 설정으로 넘어가고 점프와 키를 서로 바꾼다")
	_check(not Controls.bind("attack", KEY_M) and not Controls.bind("attack", KEY_F1), "M·F1은 묶을 수 없다")
	_check(Controls.save_settings() == OK, "설정 저장")
	Controls.use_preset("wasd")
	Controls.load_settings()
	_check(Controls.preset == "custom" and Controls.key_of("attack") == KEY_K, "저장한 사용자 설정을 다시 읽는다")
	_check(Controls.hint_keys()["move"] == "WASD" and Controls.hint_keys()["attack"] == "K", "안내 문구 키 이름")
	Controls.use_preset("wasd")
	Controls.save_settings()


## 입력 버퍼: 공격 직후(60ms 전)에 누른 공격도 사라지지 않고 2타로 이어진다. 공격 중 누른 점프는 끝나면 나간다
func _buffer() -> void:
	print("CONTROLS: 입력 버퍼")
	var vp := SubViewport.new()
	vp.size = Vector2i(800, 450)
	add_child(vp)
	var arena := TutorialArena.new()
	vp.add_child(arena)
	await _frames(1)
	var ctrl := LocalController.new(true, -1)
	arena.set_hero("barel", ctrl)
	arena.with_dummy = false
	arena.reset()
	await _frames(2)
	var h := arena.hero
	await _tap(KEY_J)
	await _frames(1)
	_check(h.st == "attack" and h.combo_i == 0, "J로 1타 시작")
	await _tap(KEY_J)   # 1타 시작 직후 (60ms 전)
	var chained := false
	for i in 40:
		await _frames(1)
		chained = chained or h.combo_i == 1
	_check(chained, "1타 시작 직후 누른 공격이 버퍼에 남아 2타로 이어진다")
	# 3타(680ms)가 끝나기 0.1초 전에 점프를 누르면 끝나자마자 점프한다
	for i in 120:
		if h.st == "free":
			break
		await _frames(1)
	await _tap(KEY_J)
	await _frames(1)
	await _tap(KEY_J)
	await _frames(10)
	await _tap(KEY_J)
	var jumped := false
	var waited := 0
	while h.st == "attack" and waited < 120:
		if h.combo_i == 2 and h.st_t * 1000.0 > 680.0 - 100.0 and not jumped:
			await _tap(KEY_K)
			jumped = true
		await _frames(1)
		waited += 1
	await _frames(2)
	_check(jumped and h.st == "jump", "3타가 끝나기 직전에 누른 점프가 끝나자마자 나간다")
	# 버퍼는 0.22초 뒤 사라진다
	for i in 120:
		if h.st == "free":
			break
		await _frames(1)
	h._enter("down")
	await _tap(KEY_J)
	await _frames(30)   # 0.5초 넘게 넘어져 있는 동안 버퍼가 사라진다
	h._enter("free")
	await _frames(2)
	_check(h.st == "free", "0.22초가 지난 입력은 나가지 않는다")
	vp.queue_free()
	await _frames(1)


func _audio() -> void:
	print("CONTROLS: 소리")
	_check(Audio.music_list.size() == 13, "BGM 13곡 (구 스테이지 5, 보스 5, 승리, 엔딩, 보스전 기본 곡)")
	_check(Audio.synth.size() == 43, "합성 효과음 43종")
	_check(Audio.samples.size() == 11, "샘플 효과음 11개 (바렐 6, 비에사 4, 적 쓰러짐 1)")
	var missing := []
	for m in Audio.music_list:
		for k in ["loop", "intro"]:
			if m.has(k) and not ResourceLoader.exists(str(m[k])):
				missing.append(m[k])
	for s in Audio.samples.values():
		if not ResourceLoader.exists(str(s["file"])):
			missing.append(s["file"])
	for k in Audio.synth:
		for i in int(Audio.synth[k]):
			var p := "res://assets/audio/sfx/%s_%d.wav" % [k, i]
			if not ResourceLoader.exists(p):
				missing.append(p)
	_check(missing.is_empty(), "카탈로그의 모든 파일이 있다 %s" % str(missing))
	for kit_id in ["barel", "viesa", "bandit_sword", "butcher"]:
		var bad := []
		var kit := FighterKit.get_kit(kit_id)
		for e in kit.get("sfx", {}):
			if not Audio.has_sound(str(kit["sfx"][e])):
				bad.append(kit["sfx"][e])
		_check(bad.is_empty(), "%s 효과음 이름이 모두 있다 %s" % [kit_id, str(bad)])
	_check(Audio.has_sound("viesaSnipe") and Audio.has_sound("viesaUltimate"), "비에사 저격·흑월난사 샘플")
	Audio.set_music_volume(0.3)
	Audio.save_settings()
	Audio.set_music_volume(0.9)
	Audio.load_settings()
	_check(is_equal_approx(Audio.music_volume, 0.3), "음악 크기 저장")
	Audio.music("victory")
	_check(Audio.track == "victory" and Audio.track_name() == "승리의 개선가", "BGM 재생 요청")
	Audio.stop_music(0.0)


func _font() -> void:
	print("CONTROLS: 글꼴")
	var f: Font = GameState.font
	_check(f is FontVariation and (f as FontVariation).base_font.resource_path.ends_with("NotoSansKR.ttf"),
		"기본 글꼴 = 게임에 담은 Noto Sans KR")
	_check(f.has_char("가".unicode_at(0)) and f.has_char("◀".unicode_at(0)), "한글·기호 글리프")


func _screens() -> void:
	print("CONTROLS: 화면")
	GameState.goto("settings")
	await _frames(4)
	var s: Node = GameState.main.current.get_child(0)
	_check(s.keyboard != null and s.assignments.size() == 14, "설정 화면: 키보드 그림과 14동작")
	s._choose_preset("arcade")
	_check(Controls.preset == "arcade" and s.assignments["attack"].text == "Z", "설정 화면: 아케이드 배치 선택")
	s._choose_preset("custom")
	s._start_capture("attack")
	_key(KEY_Q, true)
	await _frames(1)
	_key(KEY_Q, false)
	_check(Controls.key_of("attack") == KEY_Q and Controls.preset == "custom", "설정 화면: 공격 키를 Q로 바꾸기")
	Controls.use_preset("wasd")
	Controls.save_settings()

	GameState.goto("tutorial")
	await _frames(4)
	var t: Node = GameState.main.current.get_child(0)
	_check(t.steps().size() == 6 and t.mode == "demo", "조작 안내: 바렐 6단계, 시연으로 시작")
	t._go(3)
	var combo3 := false
	for i in 180:
		await _frames(1)
		combo3 = combo3 or (t.arena.hero.st == "attack" and t.arena.hero.combo_i == 2)
	_check(combo3, "조작 안내: 공격 3연타 시연이 3타까지 간다")
	t._choose_hero("viesa")
	t._go(7)
	var ult := false
	var hit := false
	for i in 180:
		await _frames(1)
		ult = ult or str(t.arena.hero.attack.get("clip", "")) == "ult"
		hit = hit or t.arena.dummy.hp < t.arena.dummy.max_hp
	_check(ult and hit, "조작 안내: 비에사 흑월난사 시연이 허수아비를 맞힌다")
	t._go(6)
	await _frames(2)
	await _tap(KEY_U)
	await _frames(3)
	_check(t.mode == "play", "조작 안내: 게임 키를 누르면 직접 해보기로 바뀐다")
	var charged := false
	for i in 150:
		await _frames(1)
		charged = charged or t.done.has("viesa:6")
	_check(charged, "조작 안내: 직접 쏜 차지 샷이 완료로 표시된다")
