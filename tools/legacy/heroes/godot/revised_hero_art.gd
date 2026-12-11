class_name BmkRevisedHeroArt
extends RefCounted

const CATALOG := "res://phase14/movesets/frames.json"
## 넉다운 시트에서 몸이 처음 바닥에 닿는 장 (웹 hero-moveset.js HERO_DOWN_LANDING 와 같다)
const DOWN_LANDING := {"barel": 5, "viesa": 9}
static var _catalog: Dictionary
static var _atlases: Dictionary[String, Texture2D]
static var _clips: Dictionary[String, BmkAnimationAsset]


static func pick(s: BmkSimulation) -> Array:
	var p := s.player
	var pose := motion(s, p)
	if pose.is_empty(): return []
	var asset := clip(p.character_id, str(pose[0]))
	if asset == null: return []
	var count := asset.sprite_frames.get_frame_count(&"source")
	var index := clampi(floori(float(pose[1]) * count), 0, count - 1)
	# 공중에서 넘어지면 땅에 닿을 때까지 떨어지는 장에 머문다 (웹 hero-moveset.js HERO_DOWN_LANDING 와 같다)
	if pose[0] == "down" and p.z > 0.0: index = mini(index, int(DOWN_LANDING.get(p.character_id, count)) - 1)
	return [asset, index]


## frames.json: 캐릭터별 {pages, clips, pixelScale, clipScale}
static func catalog() -> Dictionary:
	if _catalog.is_empty():
		_catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	return _catalog


## 캐릭터의 개정 시트 clip 하나 (없으면 null). 컷신 퍼펫도 같은 아틀라스·피벗·배율을 쓴다
static func clip(character_id: String, clip_name: String) -> BmkAnimationAsset:
	var hero: Dictionary = catalog().get(character_id, {})
	var frames: Array = hero.get("clips", {}).get(clip_name, [])
	if frames.is_empty(): return null
	var key := character_id + "/" + clip_name
	if not _clips.has(key):
		var asset := BmkAnimationAsset.new()
		asset.source_id = key
		asset.sprite_frames = SpriteFrames.new()
		asset.sprite_frames.add_animation(&"source")
		# clipScale: 다른 배율로 담긴 clip을 같은 키로 맞추는 배수 (tools/build-hero-movesets.py)
		var pixel_scale := float(hero.get("pixelScale", 1.0)) * float(hero.get("clipScale", {}).get(clip_name, 1.0))
		for frame: Array in frames:
			var path: String = "res://" + str(hero.pages[int(frame[0])]).trim_prefix("godot/")
			if not _atlases.has(path): _atlases[path] = load(path)
			var cell := AtlasTexture.new()
			cell.atlas = _atlases[path]
			cell.region = Rect2(frame[1], frame[2], frame[3], frame[4])
			cell.filter_clip = true
			asset.sprite_frames.add_frame(&"source", cell)
			asset.frame_pivots.append(Vector2(frame[5], frame[6]))
			asset.frame_scales.append(pixel_scale)
		_clips[key] = asset
	return _clips[key]


## 비에사 필살기 흑월 난사(시트 22장). 웹 hero-moveset.js viesaUltPose 와 같다. [clip, 그 clip 안의 장 번호]
const VIESA_ULT_LEN := {"ult_charge": 3, "ult_rise": 1, "ult_air": 13, "ult_land": 3}


static func viesa_ult_pose(phase: String, t: int) -> Array:
	match phase:
		"ult_leap": return ["ult_charge", t / 4] if t < 12 else ["ult_rise", 0]
		"ult_summon": return ["ult_air", mini(3, t / 4)]
		"ult_barrage": return ["ult_air", 4 if t < 3 else 5 + ((t - 3) / 3) % 8]
		"ult_final":
			if t < 12: return ["ult_air", 7 if t < 4 else (8 if t < 8 else 9)]
			if t < 16: return ["ult_rise", 0]
			return ["ult_land", mini(2, (t - 16) / 3)]
	return []


static func motion(s: BmkSimulation, p: BmkActorState) -> Array:
	var t := float(p.t)
	match p.st:
		"grab_hold": return [p.st, t / BmkHeroMoves.HOLD_TICKS]
		"grab_strike": return [p.st, t / BmkHeroMoves.STRIKE_TICKS]
		"grab_throw": return [p.st, t / BmkHeroMoves.THROW_TICKS]
		"dead": return ["dead" if p.is_viesa() else "down", t / 66.0]
		"down": return ["down", t / s.data.down_ticks]
		"hurt", "grabbed": return ["hurt", t / (s.data.hurt_ticks if p.is_viesa() else p.hurt_duration)]
		"dash": return ["dash", t * BmkSimulation.MS / s.data.dash_duration]
		# 뇌격 두루마리: 640ms를 20ms 칸 32개로 나눈 clip (웹 hero-moveset.js, tools/build-hero-scroll-cast.py)
		"cast": return ["cast", t * BmkSimulation.MS / s.data.magic_duration]
		"special":
			if p.is_viesa() and p.viesa_action != null:
				var pose := viesa_ult_pose(p.viesa_action.phase, p.t)
				if not pose.is_empty(): return [pose[0], (pose[1] + 0.5) / VIESA_ULT_LEN[pose[0]]]
			return []
		# 바렐 대시 찌르기는 전용 시트(BmkRikaArt dashThrust)가 그린다 (웹 hero-moveset.js 와 같다)
		"dash_attack":
			if not p.is_viesa(): return []
			return ["dash", t / 15.0] if p.t < 14 else ["grab_strike", 0.25 + (t - 14.0) / 70.0]
		"atk":
			if not p.is_viesa():
				if p.atk == "air": return ["air", t / 24.0]
				var attack := s.data.attack(p.atk)
				if attack == null: return []
				return ["combo%d" % p.combo, t * BmkSimulation.MS / (attack.wind_ms + attack.active_ms + attack.recovery_ms)]
			var clip := p.viesa_clip
			if clip == "shot": return [clip, t / 24.0]
			if clip == "jump_shot": return [clip, t / 20.0]
			if BmkViesaController.CLOSE_MOVES.has(clip): return [clip, t / BmkViesaController.CLOSE_MOVES[clip].duration]
		"skill":
			if not p.is_viesa():
				if p.skill in ["redwave", "slam", "leap"]:
					return [p.skill, t * BmkSimulation.MS / s.data.skill(p.skill).duration_ms]
				return []
			if p.viesa_action == null: return []
			var phase := p.viesa_action.phase
			if phase == "rapid_loop": return [phase, fmod(t + 2.0, 9.0) / 9.0]
			var timings := {
				"trap_place": BmkHeroMoves.TRAP_FINISH, "rapid_start": 16, "rapid_end": 16,
				"snipe_draw": 24, "snipe_release": 24, "dash_slash": 28, "backflip": 24,
				"land_backflip": 8, "land_jump": 8,
			}
			if timings.has(phase): return [phase, t / int(timings[phase])]
		"free":
			if p.z > 0.0:
				return ["jump", clampf((s.data.jump_velocity - p.vz) / (2.0 * s.data.jump_velocity), 0.0, 0.999)]
			if p.walk:
				# 달리기 한 바퀴: 바렐 19장에 600ms, 비에사 20장에 800ms.
				var period := (800.0 if p.character_id == "viesa" else 600.0) if p.running else 800.0
				return ["run" if p.running else "walk", fmod(p.walk_time, period) / period]
			return ["idle", (s.tick % 80) / 80.0]
	return []
