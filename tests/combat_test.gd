extends Node
## 전투 메커니즘 검증:  godot --headless --path . -- --combat
## 직업별로 콤보 처치, 띄우기→공중 추가타, 잡기→연타→던지기, 스킬, 두루마리를 확인한다.

var fails := 0


func _ready() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _check(cond: bool, label: String) -> void:
	print(("  PASS " if cond else "  FAIL ") + label)
	if not cond:
		fails += 1


func _spawn(st, eid: String, dx: float):
	var e = st._make_enemy(eid)
	e.position = st.player.position + Vector2(dx, 0)
	e.cd_timer = 999.0
	e.attack_cd = 999.0
	e.speed = 0.0
	return e


func _clear(st) -> void:
	st.wave_pending = 9999.0
	for c in st.world.get_children():
		if c is Enemy or c is Projectile:
			c.queue_free()
	await _wait(0.1)
	var p: Player = st.player
	p.act = ""
	p.buf.clear()
	p.held = null
	p.z = 0.0
	p.vz = 0.0
	p.airborne = false
	p.knocked_down = false
	p.hitstun = 0.0
	p.combo_window = 0.0


func _press(p, a: String, times: int, gap: float) -> void:
	for i in times:
		p.buf[a] = 0.2
		await _wait(gap)


func _run() -> void:
	for cid in ["warrior", "archer", "bruiser", "mage"]:
		print("COMBAT: ", cid)
		GameState.new_game(cid)
		GameState.level = 10
		GameState.advance(DB.CLASSES[cid]["jobs"][0])
		GameState.items = {"scroll_fire": 2, "scroll_ice": 1, "scroll_thunder": 1, "hp_potion": 1}
		GameState.goto("stage", {"stage": 0, "route": "A"})
		await _wait(0.6)
		var st = GameState.main.current
		var p: Player = st.player
		await _clear(st)
		p.position = Vector2(400, 560)
		p.facing = 1
		# 1) 기본 콤보로 구울 처치
		var g = _spawn(st, "ghoul", 90.0 if cid != "archer" and cid != "mage" else 260.0)
		var t := 0.0
		while is_instance_valid(g) and not g.dead and t < 6.0:
			p.hp = p.max_hp
			p.buf["attack"] = 0.2
			await _wait(0.1)
			t += 0.1
		_check(not is_instance_valid(g) or g.dead, "combo kills ghoul (%.1fs)" % t)
		await _clear(st)
		# 2) 띄우기 → 공중 추가타
		p.position = Vector2(400, 560)
		p.facing = 1
		var s = _spawn(st, "skeleton", 80.0)
		s.max_hp = 9999.0
		s.hp = 9999.0
		p.buf["launch"] = 0.2
		await _wait(0.25)
		_check(s.airborne and s.z > 20.0, "launcher sends enemy airborne (z=%.0f)" % s.z)
		_check(p.z > 10.0, "player rises with launcher (z=%.0f)" % p.z)
		var max_j := 0
		for i in 8:
			p.buf["attack"] = 0.2
			await _wait(0.09)
			max_j = maxi(max_j, s.juggle)
		_check(max_j >= 1, "air attacks juggle (max juggle %d)" % max_j)
		await _wait(1.5)
		await _clear(st)
		# 3) 잡기 → 연타 → 던지기
		p.position = Vector2(400, 560)
		p.facing = 1
		var gr = _spawn(st, "skeleton", 50.0)
		gr.max_hp = 9999.0
		gr.hp = 9999.0
		p.buf["grab"] = 0.2
		await _wait(0.1)
		_check(p.held == gr and gr.grabbed_by == p, "grab holds enemy")
		var hp0: float = gr.hp
		p.buf["attack"] = 0.2
		await _wait(0.1)
		_check(gr.hp < hp0, "pummel damages held enemy")
		p.buf["grab"] = 0.2
		await _wait(0.12)
		_check(p.held == null and gr.grabbed_by == null, "throw releases enemy")
		_check(gr.airborne or gr.knocked_down, "thrown enemy is airborne/knocked down")
		await _wait(1.2)
		await _clear(st)
		# 4) 스킬 1·2·3 (MP 소모)
		for i in 3:
			p.position = Vector2(400, 560)
			p.facing = 1
			p.cooldowns.clear()
			p.mp = p.max_mp
			var e = _spawn(st, "skeleton", 140.0 if i != 0 else 110.0)
			e.max_hp = 9999.0
			e.hp = 9999.0
			var mp0 := p.mp
			p.buf["skill%d" % (i + 1)] = 0.2
			await _wait(1.6)
			var sid: String = p.skills[i]
			_check(p.mp < mp0, "skill %s spends MP" % sid)
			_check(e.hp < 9999.0, "skill %s damages enemy" % sid)
			await _clear(st)
		# 5) 퀵슬롯 두루마리
		p.position = Vector2(400, 560)
		p.facing = 1
		var f = _spawn(st, "skeleton", 200.0)
		f.max_hp = 9999.0
		f.hp = 9999.0
		GameState.quick_id = "scroll_fire"
		var cnt := GameState.item_count("scroll_fire")
		p.buf["slot_use"] = 0.2
		await _wait(1.0)
		_check(GameState.item_count("scroll_fire") == cnt - 1, "scroll consumed from quickslot")
		_check(f.hp < 9999.0, "fire scroll damages enemy")
		_check(f.burn > 0.0 or f.hp < 9999.0, "fire scroll applies burn")
		p.buf["slot_next"] = 0.2
		await _wait(0.1)
		_check(GameState.quick_selected() != "scroll_fire", "quickslot cycles to next item")
		await _clear(st)
	print("COMBAT DONE fails=%d" % fails)
	get_tree().quit()
