extends Node
## 화면 캡처 투어:  godot --path . -- --shots <출력폴더>
## 타이틀 / 직업선택 / 마을 / 지도 / 전투 / 보스 장면을 PNG로 저장한다. (창 모드에서 실행)

var out_dir := "user://shots"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shots")
	if i >= 0 and i + 1 < args.size():
		out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(label + ".png"))
	print("SHOT ", label)


func _run() -> void:
	GameState.goto("title")
	await _wait(0.8)
	await _shot("01_title")
	GameState.goto("class_select")
	await _wait(0.8)
	await _shot("02_class_select")
	GameState.new_game("warrior")
	GameState.level = 10
	GameState.peddler_here = true
	GameState.goto("town", {"intro": true})
	await _wait(1.0)
	var town = GameState.main.current
	town.player.position.x = 1000.0
	await _wait(0.8)
	await _shot("03_town")
	var m = town._open("guild")
	await _wait(0.4)
	await _shot("04_guild_menu")
	m._advance("berserker")
	await _wait(0.3)
	m.close()
	m = town._open("shop")
	await _wait(0.4)
	await _shot("05_shop_menu")
	m.close()
	GameState.goto("world_map")
	await _wait(0.8)
	await _shot("06_world_map")
	GameState.items = {"hp_potion": 3, "mp_potion": 2, "scroll_fire": 2, "scroll_thunder": 1}
	GameState.goto("stage", {"stage": 0, "route": "A"})
	await _wait(2.2)
	var st = GameState.main.current
	var p = st.player
	for k in 30:
		p.hp = p.max_hp
		p.buf[["attack", "attack", "attack", "launch", "skill2"].pick_random()] = 0.2
		await _wait(0.07)
	await _shot("07_battle")
	p.buf["slot_use"] = 0.2
	await _wait(0.35)
	await _shot("08_scroll")
	GameState.cleared["s1A"] = true
	GameState.goto("stage", {"stage": 1, "route": "A"})
	await _wait(0.6)
	st = GameState.main.current
	st.wave_pending = 9999.0
	for c in st.world.get_children():
		if c is Enemy:
			c.queue_free()
	st._enter_room(st.rooms.size() - 1)
	st.player.position = Vector2(st.room_left + 500.0, 560)
	await _wait(2.5)
	await _shot("09_boss_forest")
	GameState.goto("stage", {"stage": 2, "route": "B"})
	await _wait(1.5)
	await _shot("10_cathedral")
	print("SHOTS DONE")
	get_tree().quit()
