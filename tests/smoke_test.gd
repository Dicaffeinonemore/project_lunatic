extends Node
## 헤드리스 스모크 테스트:  godot --headless --path . -- --smoke
## 모든 직업으로 마을 메뉴를 열고, 자동 조작으로 스테이지 하나를 끝까지 진행한다.

var errors := 0


func _ready() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _cur():
	return GameState.main.current


func _run() -> void:
	GameState.goto("title")
	await _wait(0.4)
	GameState.goto("class_select")
	await _wait(0.4)
	var plan := [["warrior", 0, "A", 0], ["archer", 0, "B", 1], ["bruiser", 1, "A", 0], ["mage", 2, "B", 1]]
	for e in plan:
		var cid: String = e[0]
		GameState.new_game(cid)
		GameState.level = 12
		for id in DB.QUICK_ORDER:
			GameState.items[id] = 5
		GameState.gold = 5000
		GameState.treasures = 3
		GameState.peddler_here = true
		GameState.goto("town")
		await _wait(0.5)
		var town = _cur()
		for k in ["shop", "guild", "inn", "peddler", "town_menu"]:
			var m = town._open(k, GameState.peddler_stock)
			await _wait(0.1)
			if k == "shop":
				m._buy("hp_potion", 40, -1)
				for tb in ["upgrade", "appraise"]:
					m._set_tab(tb)
					await _wait(0.1)
				m._upgrade("weapon")
				m._appraise()
				await _wait(0.1)
			if k == "guild":
				m._advance(DB.CLASSES[cid]["jobs"][e[3]])
				await _wait(0.1)
			if k == "inn":
				m._set_view("stats")
				await _wait(0.1)
			if k == "peddler":
				m._buy(GameState.peddler_stock[0]["id"], 1, 0)
				await _wait(0.1)
			m.close()
			await _wait(0.1)
		print("SMOKE: %s job=%s" % [cid, GameState.job_id])
		GameState.goto("world_map")
		await _wait(0.4)
		GameState.cleared[GameState.stage_key(int(e[1]), "A")] = true
		GameState.goto("stage", {"stage": e[1], "route": e[2]})
		await _wait(0.5)
		await _play_stage()
	GameState.goto("title")
	await _wait(0.3)
	print("SMOKE DONE")
	get_tree().quit()


func _play_stage() -> void:
	var st = _cur()
	var p: Player = st.player
	var acts := ["attack", "attack", "attack", "attack", "launch", "jump", "grab", "dash", "skill1", "skill2", "skill3", "slot_use", "slot_next"]
	var t := 0.0
	var room_t := 0.0
	var last_room := -1
	var peddled := false
	var next_done := false
	while t < 160.0:
		await _wait(0.1)
		t += 0.1
		st = _cur()
		if not is_instance_valid(st) or not st.has_method("hit_box"):
			print("SMOKE: left stage")
			return
		p = st.player
		if st.modal != null:
			var m = st.modal
			if m.kind == "stage_peddler":
				m._buy(m.stock[0]["id"], int(m.stock[0]["price"]), 0)
				m._rest()
				await _wait(0.1)
				m.close()
			elif m.kind == "dialog":
				print("SMOKE: dialog ", m.data.get("title", ""))
				if not next_done and str(m.data.get("title")) == "스테이지 클리어" and st.stage_idx + 1 < DB.STAGES.size():
					next_done = true
					st._on_modal_action("next_A")
					await _wait(0.6)
					continue
				st._on_modal_action("town")
				await _wait(0.6)
				return
			continue
		if p.dead:
			continue
		p.hp = p.max_hp
		p.mp = p.max_mp
		if st.room_i != last_room:
			last_room = st.room_i
			print("SMOKE:  room %d %s (prev room took %.1fs, kills so far %d, Lv %d)" % [st.room_i, st.rooms[st.room_i]["type"], room_t, st.run_kills, GameState.level])
			room_t = 0.0
		room_t += 0.1
		var foes: Array = []
		for c in st.get_targets(0):
			if not c.is_prop:
				foes.append(c)
		if st.locked and not foes.is_empty():
			var f = foes[0]
			p.position.y = move_toward(p.position.y, f.position.y, 30.0)
			if absf(f.position.x - p.position.x) > 90.0 and p.act == "":
				p.position.x += signf(f.position.x - p.position.x) * 30.0
				p.facing = 1 if f.position.x > p.position.x else -1
			p.buf[acts.pick_random()] = 0.2
			if room_t > 8.0:
				for c in foes:
					c.take_hit({"dmg": 400.0, "dir": 1.0, "knockdown": true}, p)
		elif not st.locked:
			for c in st.get_targets(0):
				if c is Chest:
					c.take_hit({"dmg": 1.0}, p)
			if st.npc != null and not peddled:
				peddled = true
				st._open_peddler()
				continue
			if st.fork_pending():
				p.position.y = Y_pick(st)
			p.position.x += 60.0
			p.buf[acts.pick_random()] = 0.2
	print("SMOKE: stage timeout")


func Y_pick(st) -> float:
	return 455.0 if randf() < 0.5 else 665.0
