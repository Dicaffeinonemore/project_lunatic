class_name BmkRikaArt
extends RefCounted
## 바렐 Rika 2차 시트: 회전 베기·견제 찌르기·대시 찌르기·흑월참(시동·3연 베기·마무리).
## 아틀라스와 타임라인은 웹과 같은 출처(src/animation/barel-rika-data.js · barel-rika.js)에서
## tools/export-godot-rika.cjs 로 내보낸 frames.json. 장 선택은 웹 BarelRika.frameFor 와 같다.
## 이 그림들은 이펙트가 그림 안에 있으므로 BmkEffectView 가 예전 이펙트를 덧그리지 않는다(baked).

const CATALOG := "res://phase14/movesets/rika/frames.json"
const SKILLS := ["whirl", "thrust"]
static var _catalog: Dictionary
static var _clips: Dictionary[String, BmkAnimationAsset]


static func catalog() -> Dictionary:
	if _catalog.is_empty() and FileAccess.file_exists(CATALOG):
		_catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	return _catalog


## 지금 바렐이 이 그림들로 그려지는 동작인가 (예전 스킬·필살기 이펙트를 끄는 기준)
static func baked(s: BmkSimulation) -> bool:
	var p := s.player
	if p.is_viesa() or catalog().is_empty(): return false
	return p.st == "special" or p.st == "dash_attack" or p.st == "skill" and p.skill in SKILLS


static func pick(s: BmkSimulation) -> Array:
	if not baked(s): return []
	var p := s.player
	var ms := float(p.t) * BmkSimulation.MS
	var clip := ""
	var timeline: Array
	if p.st == "dash_attack":
		# 대시 찌르기는 틱으로 적힌 타임라인: 정수 틱으로 비교한다 (export-godot-rika.cjs tickTimelines)
		clip = "dashThrust"
		timeline = catalog()["tickTimelines"][clip]
		ms = float(p.t)
	else:
		if p.st == "skill":
			clip = p.skill
		else:
			# 흑월참: 시동·돌진 → 3연 베기 → 초승달 마무리 (웹 specialFrame, game.js SPECIAL)
			var end := s.data.special_from + s.data.special_interval * s.data.special_hits.size()
			clip = "special1" if ms < s.data.special_from else ("special2" if ms < end else "special3")
		timeline = catalog()["timelines"][clip]
	var index := int(timeline[-1][0])
	for pair: Array in timeline:
		if ms < float(pair[1]):
			index = int(pair[0])
			break
	return [asset(clip), index]


static func asset(clip: String) -> BmkAnimationAsset:
	if _clips.has(clip): return _clips[clip]
	var data: Dictionary = catalog()["clips"][clip]
	var texture := load(str(data["page"])) as Texture2D
	var result := BmkAnimationAsset.new()
	result.source_id = "barel_rika2/" + clip
	result.sprite_frames = SpriteFrames.new()
	result.sprite_frames.add_animation(&"source")
	for frame: Array in data["frames"]:
		var cell := AtlasTexture.new()
		cell.atlas = texture
		cell.region = Rect2(frame[0], frame[1], frame[2], frame[3])
		cell.filter_clip = true
		result.sprite_frames.add_frame(&"source", cell)
		result.frame_pivots.append(Vector2(frame[4], frame[5]))
		result.frame_scales.append(float(data["scale"]))
	_clips[clip] = result
	return result
