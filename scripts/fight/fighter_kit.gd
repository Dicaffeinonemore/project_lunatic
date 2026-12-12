class_name FighterKit
extends RefCounted
## 파이터별 고정 데이터. 거리·속도는 월드 단위(1280×720 화면 1px), 시간은 ms.
## 판정 값(reach, depth, height, radius)은 그림 크기에서 계산하지 않는다 (AGENTS.md).
##
## 공격 하나:
##   clip   그릴 클립 (영웅: frames.json 클립 이름 / 임시 적: 팔 동작만)
##   ms     전체 길이,  hit [시작, 끝] 판정이 살아 있는 구간
##   hits   여러 번 맞히는 공격: [{at: [시작, 끝], (dmg, kb, knockdown 등 이 구간만 바꿀 값)}, ...]
##          구간마다 같은 대상을 다시 맞힐 수 있다. hits가 있으면 hit는 쓰지 않는다
##   reach  [앞쪽 최소, 최대] 몸 중심에서 바라보는 방향으로 잰 거리,  depth 깊이(y) 허용 폭
##   chain  이 시점부터 다음 타로 넘어갈 수 있다 (콤보 공격만)
##   lunge  [속도, 끝 ms] 공격하며 앞으로 미끄러지는 거리
##   knockdown 맞으면 넘어진다,  kb 밀려나는 속도,  stun 경직(초)
##   sfx    시작할 때 낼 소리 (기본 "swing" 사건 = kit sfx 표의 휘두르는 소리),  sfx_v 합성음 변형 (기본 콤보 몇 타째)
##   hit_sfx 맞혔을 때 낼 소리 (기본 "hit" 사건)
##
## sfx 표: 사건(swing, hit, hurt, hurtH, die, jump, dash) → 소리 이름 (assets/audio/audio.json, scripts/autoload/audio.gd).
## 구 게임 1.76의 선택을 따른다: 바렐 휘두르기 swordSwing(콤보 타 = 변형, 공중 2)·타격 swordHit 샘플,
## 비에사 휘두르기 swing·타격 hit 합성음, 저격 viesaSnipe·흑월난사 viesaUltimate 샘플,
## 영웅 피격 hurt 샘플, 영웅 쓰러짐 pdie, 적 쓰러짐 mobdie 샘플.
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
		"sfx": {"swing": "swordSwing", "hit": "swordHit", "hurt": "hurt", "hurtH": "hurtH", "die": "pdie",
			"jump": "jump", "dash": "dash"},
		"combo": [
			{"clip": "combo0", "ms": 350, "hit": [105, 150], "reach": [-10, 125], "depth": 34,
				"dmg": 12.0, "kb": 110.0, "stun": 0.32, "chain": 160, "lunge": [90.0, 120]},
			{"clip": "combo1", "ms": 310, "hit": [90, 135], "reach": [-10, 135], "depth": 34,
				"dmg": 14.0, "kb": 130.0, "stun": 0.34, "chain": 150, "lunge": [90.0, 110]},
			{"clip": "combo2", "ms": 680, "hit": [240, 330], "reach": [-20, 165], "depth": 44,
				"dmg": 26.0, "kb": 300.0, "knockdown": true, "lunge": [120.0, 240]},
		],
		"air": {"clip": "air", "ms": 400, "hit": [70, 220], "reach": [-10, 130], "depth": 40,
			"dmg": 14.0, "kb": 160.0, "stun": 0.3, "sfx_v": 2},
	},
	# 비에사 (4차 도안): 근접 3연타 melee1 → melee1_2 → melee3, 날아차기, 차지 샷, 필살기 흑월난사.
	# 판정 시점은 tools/build_hero_atlas.py VIESA 표의 장 순서에서 왔다 (클립 장을 ms에 고르게 나눈다).
	"viesa": {
		"name": "비에사", "art": "viesa", "team": 0,
		"hp": 260.0, "height": 131.0, "radius": 24.0,
		"walk": 255.0, "walk_depth": 175.0, "run": 470.0, "jump": 1000.0,
		"dash": {"ms": 280, "speed": 680.0, "invuln_ms": 200},
		# 넘어짐 클립 17장: 0~2 쓰러짐 → 3번 장(시트 12번)에서 바닥에 닿는다
		"down_ms": 1300, "down_land_frame": 3,
		# 대기 49장은 원래 속도(21fps)로, 걷기 21장·달리기 26장은 16fps로 재생한다
		"idle_ms": 2333, "walk_ms": 1313, "run_ms": 1625, "walk_fps": 16.0, "run_fps": 16.0,
		"sfx": {"swing": "swing", "hit": "hit", "hurt": "hurt", "hurtH": "hurtH", "die": "pdie",
			"jump": "jump", "dash": "dash"},
		"combo": [
			# 1타 11장(38ms): 주먹 두 번. 3번 장(시트 8번)과 8번 장(시트 18번)에 맞는다
			{"clip": "combo0", "ms": 420, "reach": [-10, 105], "depth": 32,
				"hits": [{"at": [100, 170]}, {"at": [290, 350]}],
				"dmg": 6.0, "kb": 70.0, "stun": 0.3, "chain": 330, "lunge": [60.0, 100]},
			# 2타 10장(33ms): 2~5번 장(시트 5~8번)이 팔을 뻗은 장
			{"clip": "combo1", "ms": 330, "hit": [80, 180], "reach": [-10, 110], "depth": 32,
				"dmg": 10.0, "kb": 110.0, "stun": 0.34, "chain": 190, "lunge": [70.0, 110]},
			# 3타 17장(37.6ms): 3~4번 장 돌려차기 → 7~8번 장 높이 차기(시트 13~14번)
			{"clip": "combo2", "ms": 640, "hit": [140, 360], "reach": [-15, 135], "depth": 40,
				"dmg": 20.0, "kb": 280.0, "knockdown": true, "lunge": [110.0, 260]},
		],
		# 날아차기 14장(30ms): 6~10번 장(시트 15~19번)이 회전 발차기
		"air": {"clip": "air", "ms": 420, "hit": [170, 340], "reach": [-10, 125], "depth": 38,
			"dmg": 12.0, "kb": 150.0, "stun": 0.3, "sfx_v": 1},
		# 차지 샷: 활을 당긴 뒤(draw_ms) 단계를 하나씩 모은다(stage_ms씩 3단계). 모으는 동안 charge_loop
		# (시트 10~19번)를 반복하고, 단계마다 loop_fps로 빨라진다. 3단계가 차면 저절로 쏜다(release).
		# 화살은 앞으로 곧게 꿰뚫는다: reach 안의 같은 깊이 적을 모두 맞힌다.
		"charge": {"draw_ms": 375, "stage_ms": 450, "loop_fps": [12.0, 20.0, 30.0], "cooldown": 1.0,
			"release": {"clip": "charge_release", "ms": 375, "hit": [0, 90], "reach": [0, 720], "depth": 36,
				"dmg": 45.0, "kb": 320.0, "knockdown": true, "beam": true, "sfx": "viesaSnipe"}},
		# 필살기 흑월난사 25장(15fps, 66.7ms): 13~19번 장 공중 난사 → 20~22번 장 거대한 화살.
		# 쓰는 동안 무적. 앞쪽 넓은 땅을 여러 번 맞히고 마지막 화살이 넘어뜨린다.
		"ult": {"clip": "ult", "ms": 1667, "cooldown": 12.0, "invuln": true, "sfx": "viesaUltimate",
			"reach": [-40, 280], "depth": 70, "dmg": 10.0, "kb": 60.0, "stun": 0.4,
			"hits": [{"at": [800, 860]}, {"at": [930, 990]}, {"at": [1060, 1120]},
				{"at": [1270, 1420], "dmg": 40.0, "kb": 340.0, "knockdown": true}]},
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
		"sfx": {"die": "mobdie"},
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
		"sfx": {"die": "mobdie"},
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
		"sfx": {"die": "mobdie"},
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
		"sfx": {"die": "mobdie", "swing": "bswing"},
		"ai": {"pref": 110.0, "cooldown": [0.9, 1.6]},
	},
}


static func get_kit(id: String) -> Dictionary:
	return KITS[id]
