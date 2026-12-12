class_name FighterKit
extends RefCounted
## 파이터별 고정 데이터. 거리·속도는 월드 단위(1280×720 화면 1px), 시간은 ms.
## 판정 값(reach, depth, height, radius)은 그림 크기에서 계산하지 않는다 (AGENTS.md).
##
## 공격 하나:
##   clip   그릴 클립 (영웅: frames.json 클립 이름 / 임시 적: 팔 동작만)
##   ms     전체 길이,  hit [시작, 끝] 판정이 살아 있는 구간
##   reach  [앞쪽 최소, 최대] 몸 중심에서 바라보는 방향으로 잰 거리,  depth 깊이(y) 허용 폭
##   chain  이 시점부터 다음 타로 넘어갈 수 있다 (콤보 공격만)
##   lunge  [속도, 끝 ms] 공격하며 앞으로 미끄러지는 거리
##   knockdown 맞으면 넘어진다,  kb 밀려나는 속도,  stun 경직(초)
##
## 바렐 콤보 판정 시점은 구 게임 1.76(tools/legacy/heroes/build-hero-movesets.py 주석)을 따른다:
##   1타 128.5ms/350, 2타 105ms/310, 3타 249ms(땅 충격 319ms)/680.

const KITS := {
	"barel": {
		"name": "바렐", "art": "barel", "team": 0,
		"hp": 320.0, "height": 136.0, "radius": 28.0,
		"walk": 240.0, "walk_depth": 165.0, "run": 450.0, "jump": 980.0,
		"dash": {"ms": 300, "speed": 640.0, "invuln_ms": 200},
		"down_ms": 1300, "down_land_frame": 5,
		# run_fps: 달리기 클립을 초당 이 장 수로 재생한다 (15장 → 한 바퀴 0.94초). 없으면 run_ms 한 바퀴
		"idle_ms": 1333, "walk_ms": 800, "run_ms": 600, "run_fps": 16.0,
		"combo": [
			{"clip": "combo0", "ms": 350, "hit": [105, 150], "reach": [-10, 125], "depth": 34,
				"dmg": 12.0, "kb": 110.0, "stun": 0.32, "chain": 160, "lunge": [90.0, 120]},
			{"clip": "combo1", "ms": 310, "hit": [90, 135], "reach": [-10, 135], "depth": 34,
				"dmg": 14.0, "kb": 130.0, "stun": 0.34, "chain": 150, "lunge": [90.0, 110]},
			{"clip": "combo2", "ms": 680, "hit": [240, 330], "reach": [-20, 165], "depth": 44,
				"dmg": 26.0, "kb": 300.0, "knockdown": true, "lunge": [120.0, 240]},
		],
		"air": {"clip": "air", "ms": 400, "hit": [70, 220], "reach": [-10, 130], "depth": 40,
			"dmg": 14.0, "kb": 160.0, "stun": 0.3},
	},
	# 비에사: 뼈대에서는 근접 4연타만 쓴다 (사격·함정·필살기는 다음 단계)
	"viesa": {
		"name": "비에사", "art": "viesa", "team": 0,
		"hp": 260.0, "height": 131.0, "radius": 24.0,
		"walk": 255.0, "walk_depth": 175.0, "run": 470.0, "jump": 1000.0,
		"dash": {"ms": 280, "speed": 680.0, "invuln_ms": 200},
		"down_ms": 1300, "down_land_frame": 9,
		"idle_ms": 1333, "walk_ms": 800, "run_ms": 800,
		"combo": [
			{"clip": "slash1", "ms": 360, "hit": [130, 180], "reach": [-10, 105], "depth": 32,
				"dmg": 9.0, "kb": 90.0, "stun": 0.3, "chain": 180, "lunge": [70.0, 120]},
			{"clip": "slash2", "ms": 300, "hit": [100, 150], "reach": [-10, 105], "depth": 32,
				"dmg": 9.0, "kb": 90.0, "stun": 0.3, "chain": 160, "lunge": [70.0, 100]},
			{"clip": "kick", "ms": 300, "hit": [110, 160], "reach": [-10, 100], "depth": 32,
				"dmg": 10.0, "kb": 120.0, "stun": 0.32, "chain": 170},
			{"clip": "slash4", "ms": 560, "hit": [230, 300], "reach": [-10, 130], "depth": 40,
				"dmg": 20.0, "kb": 280.0, "knockdown": true, "lunge": [110.0, 220]},
		],
		"air": {"clip": "air_melee", "ms": 420, "hit": [100, 240], "reach": [-10, 115], "depth": 38,
			"dmg": 12.0, "kb": 150.0, "stun": 0.3},
	},
	# ---- 임시 적 (fig.gd 절차적 그림). 적 에셋을 적용할 때 그림만 바꾸고 판정 값은 유지한다 ----
	"bandit_sword": {
		"name": "도적", "team": 1, "hp": 70.0, "height": 128.0, "radius": 24.0,
		"walk": 150.0, "walk_depth": 105.0, "down_ms": 1100,
		"fig": {"kind": "humanoid", "scale": 1.3, "body": Color(0.34, 0.12, 0.1), "trim": Color(0.5, 0.42, 0.34),
			"skin": Color(0.62, 0.48, 0.4), "head": "bare", "weapon": "sword", "eyes": Color(0, 0, 0, 0)},
		"attacks": [
			{"clip": "slash", "ms": 760, "hit": [420, 500], "reach": [0, 100], "depth": 30,
				"dmg": 9.0, "kb": 150.0, "stun": 0.35},
		],
		"ai": {"pref": 82.0, "cooldown": [0.8, 1.7]},
	},
	"bandit_club": {
		"name": "늑대 두건 도적", "team": 1, "hp": 90.0, "height": 132.0, "radius": 27.0,
		"walk": 130.0, "walk_depth": 95.0, "down_ms": 1200,
		"fig": {"kind": "humanoid", "scale": 1.34, "bulk": 1.15, "body": Color(0.3, 0.26, 0.22),
			"trim": Color(0.45, 0.4, 0.36), "skin": Color(0.6, 0.47, 0.4), "head": "hood", "weapon": "club",
			"eyes": Color(1.0, 0.4, 0.2)},
		"attacks": [
			{"clip": "smash", "ms": 900, "hit": [520, 600], "reach": [0, 105], "depth": 32,
				"dmg": 12.0, "kb": 220.0, "stun": 0.45},
		],
		"ai": {"pref": 86.0, "cooldown": [1.0, 2.0]},
	},
	"hound": {
		"name": "사냥개", "team": 1, "hp": 45.0, "height": 66.0, "radius": 30.0,
		"walk": 270.0, "walk_depth": 170.0, "down_ms": 900,
		"fig": {"kind": "beast", "scale": 1.25, "body": Color(0.22, 0.17, 0.14), "eyes": Color(1.0, 0.75, 0.2)},
		"attacks": [
			{"clip": "bite", "ms": 560, "hit": [260, 340], "reach": [0, 90], "depth": 28,
				"dmg": 7.0, "kb": 110.0, "stun": 0.28, "lunge": [260.0, 330]},
		],
		"ai": {"pref": 80.0, "cooldown": [0.6, 1.3]},
	},
	# 06 광장의 정예. 갑옷: poise가 남아 있으면 경직되지 않는다
	"butcher": {
		"name": "멧돼지 가면 도살자", "team": 1, "elite": true, "hp": 420.0, "height": 166.0, "radius": 38.0,
		"walk": 115.0, "walk_depth": 80.0, "down_ms": 1500, "poise": 70.0,
		"fig": {"kind": "humanoid", "scale": 1.66, "bulk": 1.45, "body": Color(0.32, 0.3, 0.32),
			"trim": Color(0.62, 0.58, 0.52), "skin": Color(0.55, 0.4, 0.36), "head": "helm", "weapon": "club",
			"eyes": Color(1.0, 0.2, 0.1)},
		"attacks": [
			{"clip": "smash", "ms": 1150, "hit": [680, 780], "reach": [0, 150], "depth": 46,
				"dmg": 20.0, "kb": 300.0, "knockdown": true},
			{"clip": "sweep", "ms": 900, "hit": [460, 560], "reach": [-40, 135], "depth": 40,
				"dmg": 13.0, "kb": 260.0, "stun": 0.45},
		],
		"ai": {"pref": 110.0, "cooldown": [0.9, 1.6]},
	},
}


static func get_kit(id: String) -> Dictionary:
	return KITS[id]
