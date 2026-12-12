class_name HeroAtlas
extends RefCounted
## 영웅 아틀라스(assets/characters/heroes/frames.json)를 읽어 클립별 장 목록을 준다.
## frames.json은 tools/build_hero_atlas.py가 만든다. 손으로 고치지 않는다.
##
## 장 하나 = {tex: 페이지 텍스처, region: 페이지 안 영역, pivot: 영역 왼쪽 위에서 잰 발 기준점(아틀라스 px)}
## 그릴 때는 pixel_scale(월드 1px당 아틀라스 px의 역수)을 곱한다.

const CATALOG := "res://assets/characters/heroes/frames.json"

static var _catalog: Dictionary = {}
static var _pages: Dictionary = {}
static var _clips: Dictionary = {}


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		if parsed is Dictionary:
			_catalog = parsed
	return _catalog


static func pixel_scale(hero: String) -> float:
	return float(catalog().get(hero, {}).get("pixelScale", 0.5))


static func stand_height(hero: String) -> float:
	return float(catalog().get(hero, {}).get("standHeight", 136.0))


static func has_clip(hero: String, clip_name: String) -> bool:
	return catalog().get(hero, {}).get("clips", {}).has(clip_name)


## 클립의 장 목록 (없으면 빈 배열)
static func clip(hero: String, clip_name: String) -> Array:
	var key := hero + "/" + clip_name
	if _clips.has(key):
		return _clips[key]
	var entry: Dictionary = catalog().get(hero, {})
	var pages: Array = entry.get("pages", [])
	var frames: Array = []
	for f in entry.get("clips", {}).get(clip_name, []):
		var path := str(pages[int(f[0])])
		if not _pages.has(path):
			_pages[path] = load(path)
		frames.append({
			"tex": _pages[path],
			"region": Rect2(f[1], f[2], f[3], f[4]),
			"pivot": Vector2(f[5], f[6]),
		})
	_clips[key] = frames
	return frames


## phase(0~1)에 해당하는 장
static func frame_at(hero: String, clip_name: String, phase: float) -> Dictionary:
	var frames := clip(hero, clip_name)
	if frames.is_empty():
		return {}
	var i := clampi(floori(phase * frames.size()), 0, frames.size() - 1)
	return frames[i]
