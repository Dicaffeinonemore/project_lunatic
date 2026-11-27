extends Node
## 정적 게임 데이터: 직업, 2차 전직, 스킬, 아이템, 적, 보스, 스테이지, 배경 테마.
## 밸런스 조정은 대부분 이 파일에서 할 수 있다.

# ---------------------------------------------------------------- 직업 ----
# combo / launcher / air / dash_attack 항목:
#   t: 타격 시점(초)  dur: 동작 길이  reach: 사거리  dmg: 공격력 배율
#   kb: 넉백  stun: 경직  lunge: 전진 속도  arc: 휘두르기 모양
#   launch: 띄우기 힘(에어본)  rise: 시전자 상승 속도  pop: 공중 추가타 띄우기
#   knockdown: 다운 여부  heavy: 강한 타격감  proj: 투사체 종류  shock: 충격파 반경
var CLASSES := {
	"warrior": {
		"name": "전사", "weapon": "sword", "head": "helm", "bulk": 1.05,
		"desc": "검을 다루는 균형형 근접 전투가. 빠른 4연 콤보와 돌진기로 전선을 연다.",
		"color": Color(0.5, 0.15, 0.14), "trim": Color(0.72, 0.7, 0.66), "cape": Color(0.22, 0.04, 0.05),
		"hp": 240, "mp": 60, "atk": 16, "def": 8, "speed": 270, "mp_regen": 2.5, "grab": 1.0,
		"skills": ["w_rush", "w_whirl"], "jobs": ["berserker", "paladin"],
		"combo": [
			{"t": 0.07, "dur": 0.25, "reach": 105, "dmg": 1.0, "kb": 80, "stun": 0.34, "lunge": 120, "arc": "h"},
			{"t": 0.07, "dur": 0.25, "reach": 105, "dmg": 1.05, "kb": 80, "stun": 0.34, "lunge": 120, "arc": "h2"},
			{"t": 0.08, "dur": 0.28, "reach": 115, "dmg": 1.2, "kb": 100, "stun": 0.38, "lunge": 150, "arc": "t"},
			{"t": 0.12, "dur": 0.42, "reach": 125, "dmg": 1.9, "kb": 460, "stun": 0.5, "lunge": 180, "arc": "v", "knockdown": true, "heavy": true},
		],
		"launcher": {"t": 0.1, "dur": 0.42, "reach": 105, "dmg": 1.3, "launch": 930, "rise": 900, "arc": "up", "heavy": true},
		"air": {"t": 0.06, "dur": 0.26, "reach": 108, "dmg": 0.9, "pop": 420, "kb": 60, "arc": "h"},
		"dash_attack": {"t": 0.08, "dur": 0.36, "reach": 120, "dmg": 1.6, "kb": 420, "lunge": 520, "arc": "t", "knockdown": true, "heavy": true},
	},
	"archer": {
		"name": "궁수", "weapon": "bow", "head": "hood", "bulk": 0.92,
		"desc": "활과 발차기를 섞어 싸우는 원거리 사냥꾼. 거리를 벌리며 화살 세례를 퍼붓는다.",
		"color": Color(0.2, 0.32, 0.2), "trim": Color(0.55, 0.42, 0.26), "cape": Color(0.1, 0.16, 0.1),
		"hp": 190, "mp": 70, "atk": 14, "def": 5, "speed": 290, "mp_regen": 3.0, "grab": 0.8,
		"skills": ["a_multishot", "a_backstep"], "jobs": ["sniper", "ranger"],
		"combo": [
			{"t": 0.07, "dur": 0.24, "reach": 80, "dmg": 0.8, "kb": 140, "stun": 0.36, "lunge": 90, "arc": "t"},
			{"t": 0.09, "dur": 0.26, "proj": "arrow", "spd": 1250, "dmg": 0.9, "kb": 70, "stun": 0.3, "lunge": 0, "arc": "shoot"},
			{"t": 0.09, "dur": 0.26, "proj": "arrow", "spd": 1250, "dmg": 0.9, "kb": 70, "stun": 0.3, "lunge": 0, "arc": "shoot"},
			{"t": 0.14, "dur": 0.4, "proj": "arrow", "spd": 1500, "dmg": 1.6, "kb": 380, "stun": 0.5, "lunge": -60, "arc": "shoot", "pierce": true, "knockdown": true, "heavy": true},
		],
		"launcher": {"t": 0.09, "dur": 0.4, "reach": 85, "dmg": 1.1, "launch": 930, "rise": 900, "arc": "up", "heavy": true},
		"air": {"t": 0.07, "dur": 0.26, "proj": "arrow", "spd": 1100, "vz": -240, "dmg": 0.85, "pop": 380, "kb": 50, "arc": "shoot"},
		"dash_attack": {"t": 0.07, "dur": 0.36, "reach": 95, "dmg": 1.3, "kb": 420, "lunge": 560, "arc": "t", "knockdown": true, "heavy": true},
	},
	"bruiser": {
		"name": "철퇴수", "weapon": "club", "head": "bare", "bulk": 1.38,
		"desc": "쇠몽둥이를 휘두르는 그래플러형 탱커. 느리지만 강력하며, 잡기와 내려찍기의 달인.",
		"color": Color(0.36, 0.27, 0.2), "trim": Color(0.48, 0.46, 0.44), "cape": null,
		"hp": 320, "mp": 50, "atk": 18, "def": 12, "speed": 235, "mp_regen": 2.0, "grab": 1.6,
		"skills": ["b_slam", "b_charge"], "jobs": ["juggernaut", "executioner"],
		"combo": [
			{"t": 0.13, "dur": 0.36, "reach": 115, "dmg": 1.4, "kb": 130, "stun": 0.45, "lunge": 90, "arc": "h"},
			{"t": 0.13, "dur": 0.38, "reach": 115, "dmg": 1.5, "kb": 140, "stun": 0.45, "lunge": 90, "arc": "h2"},
			{"t": 0.2, "dur": 0.6, "reach": 130, "dmg": 2.6, "kb": 520, "stun": 0.6, "lunge": 110, "arc": "v", "knockdown": true, "heavy": true, "shock": 110},
		],
		"launcher": {"t": 0.12, "dur": 0.46, "reach": 110, "dmg": 1.6, "launch": 950, "rise": 880, "arc": "up", "heavy": true},
		"air": {"t": 0.08, "dur": 0.3, "reach": 112, "dmg": 1.2, "pop": 400, "kb": 80, "arc": "v"},
		"dash_attack": {"t": 0.1, "dur": 0.42, "reach": 110, "dmg": 1.8, "kb": 520, "lunge": 480, "arc": "t", "knockdown": true, "heavy": true},
	},
	"mage": {
		"name": "마법사", "weapon": "staff", "head": "hat", "bulk": 0.9,
		"desc": "금지된 주문을 다루는 술사. 몸은 약하지만 MP 회복이 빠르고 광역 마법이 강력하다.",
		"color": Color(0.22, 0.16, 0.36), "trim": Color(0.7, 0.6, 0.3), "cape": Color(0.1, 0.06, 0.18),
		"hp": 170, "mp": 110, "atk": 15, "def": 4, "speed": 255, "mp_regen": 5.0, "grab": 0.7,
		"skills": ["m_fireball", "m_nova"], "jobs": ["elementalist", "warlock"],
		"combo": [
			{"t": 0.1, "dur": 0.28, "proj": "bolt", "spd": 820, "life": 0.6, "dmg": 0.85, "kb": 70, "stun": 0.32, "lunge": 0, "arc": "cast"},
			{"t": 0.1, "dur": 0.28, "proj": "bolt", "spd": 820, "life": 0.6, "dmg": 0.85, "kb": 70, "stun": 0.32, "lunge": 0, "arc": "cast"},
			{"t": 0.1, "dur": 0.28, "proj": "bolt", "spd": 820, "life": 0.6, "dmg": 0.9, "kb": 70, "stun": 0.32, "lunge": 0, "arc": "cast"},
			{"t": 0.16, "dur": 0.44, "proj": "bolt_big", "spd": 700, "life": 0.7, "dmg": 1.7, "kb": 360, "stun": 0.5, "lunge": 0, "arc": "cast", "explode": 75, "knockdown": true, "heavy": true},
		],
		"launcher": {"t": 0.1, "dur": 0.42, "reach": 95, "dmg": 1.1, "launch": 930, "rise": 880, "arc": "up", "heavy": true},
		"air": {"t": 0.07, "dur": 0.28, "proj": "bolt", "spd": 760, "vz": -200, "life": 0.6, "dmg": 0.85, "pop": 380, "kb": 50, "arc": "cast"},
		"dash_attack": {"t": 0.08, "dur": 0.36, "reach": 100, "dmg": 1.3, "kb": 400, "lunge": 500, "arc": "t", "knockdown": true, "heavy": true},
	},
}

# ----------------------------------------------------------- 2차 전직 ----
var JOBS := {
	"berserker": {
		"name": "버서커", "base": "warrior", "skill": "bz_frenzy", "passive": "rage",
		"desc": "분노에 몸을 맡긴 광전사. 위기일수록 강해진다.",
		"passive_desc": "광분 — HP 50% 이하일 때 공격력 +30%, 준 피해의 3% 흡혈",
		"hp_mul": 1.1, "atk_mul": 1.25, "def_mul": 0.9,
		"color": Color(0.42, 0.06, 0.06), "trim": Color(0.5, 0.45, 0.42), "weapon": "greatsword", "head": "horns",
	},
	"paladin": {
		"name": "성기사", "base": "warrior", "skill": "pl_judgment", "passive": "holy_guard",
		"desc": "달빛 교단의 성스러운 기사. 단단하고, 언데드의 천적이다.",
		"passive_desc": "성스러운 수호 — 받는 피해 15% 감소, 언데드에게 피해 +25%",
		"hp_mul": 1.25, "atk_mul": 1.05, "def_mul": 1.4,
		"color": Color(0.62, 0.56, 0.42), "trim": Color(0.95, 0.82, 0.45),
	},
	"sniper": {
		"name": "저격수", "base": "archer", "skill": "sn_pierce", "passive": "deadeye",
		"desc": "한 발에 모든 것을 거는 명사수.",
		"passive_desc": "명사수 — 치명타 확률 +15%, 치명타 피해 2.2배",
		"hp_mul": 1.0, "atk_mul": 1.3, "def_mul": 1.0, "crit": 0.15,
		"color": Color(0.16, 0.2, 0.26), "trim": Color(0.6, 0.6, 0.62),
	},
	"ranger": {
		"name": "레인저", "base": "archer", "skill": "rg_rain", "passive": "multishot",
		"desc": "숲을 누비는 추적자. 화살비로 전장을 뒤덮는다.",
		"passive_desc": "연발 — 기본 사격이 3갈래로 발사, 이동 속도 +12%",
		"hp_mul": 1.1, "atk_mul": 1.15, "def_mul": 1.1, "speed_mul": 1.12,
		"color": Color(0.28, 0.36, 0.14), "trim": Color(0.62, 0.48, 0.24),
	},
	"juggernaut": {
		"name": "저거너트", "base": "bruiser", "skill": "jg_quake", "passive": "armor",
		"desc": "움직이는 성벽. 어떤 공격에도 멈추지 않는다.",
		"passive_desc": "강철 의지 — 공격 중 슈퍼아머, 받는 피해 20% 감소",
		"hp_mul": 1.35, "atk_mul": 1.05, "def_mul": 1.4,
		"color": Color(0.3, 0.3, 0.34), "trim": Color(0.62, 0.6, 0.58), "head": "horns",
	},
	"executioner": {
		"name": "처형자", "base": "bruiser", "skill": "ex_execute", "passive": "grab_master",
		"desc": "붙잡은 것은 절대 놓지 않는 처형인.",
		"passive_desc": "구속 전문가 — 잡기 피해 +60%, 거대한 적도 잡을 수 있음",
		"hp_mul": 1.15, "atk_mul": 1.25, "def_mul": 1.1,
		"color": Color(0.24, 0.08, 0.08), "trim": Color(0.35, 0.3, 0.28), "head": "hood",
	},
	"elementalist": {
		"name": "원소술사", "base": "mage", "skill": "el_meteor", "passive": "element_master",
		"desc": "불·얼음·번개를 다스리는 대마법사. 두루마리의 힘을 끌어낸다.",
		"passive_desc": "원소 지배 — 두루마리 효과 +60%, MP 재생 +50%",
		"hp_mul": 1.05, "atk_mul": 1.15, "def_mul": 1.0, "mp_mul": 1.3, "regen_mul": 1.5,
		"color": Color(0.5, 0.18, 0.1), "trim": Color(0.95, 0.7, 0.3),
	},
	"warlock": {
		"name": "흑마법사", "base": "mage", "skill": "wl_souls", "passive": "soul_drain",
		"desc": "망자의 영혼을 부리는 금기의 술사.",
		"passive_desc": "영혼 착취 — 적 처치 시 HP 3%·MP 6% 회복",
		"hp_mul": 1.15, "atk_mul": 1.2, "def_mul": 1.0,
		"color": Color(0.12, 0.08, 0.14), "trim": Color(0.45, 0.75, 0.5), "head": "hood",
	},
}

# ---------------------------------------------------------------- 스킬 ----
var SKILLS := {
	"w_rush": {"name": "돌진 베기", "mp": 12, "cd": 3.0, "dur": 0.5, "desc": "전방으로 돌진하며 경로의 적을 베어 넘어뜨린다."},
	"w_whirl": {"name": "회전 베기", "mp": 18, "cd": 5.0, "dur": 0.82, "desc": "회전하며 주변을 연속으로 베고 마지막 일격에 띄운다. (슈퍼아머)"},
	"bz_frenzy": {"name": "피의 광란", "mp": 30, "cd": 9.0, "dur": 1.25, "desc": "8연속 난도질. 마지막 일격에 날려버리며 피해의 5%를 흡혈."},
	"pl_judgment": {"name": "심판의 빛", "mp": 30, "cd": 9.0, "dur": 0.8, "desc": "전방에 성광 기둥 3개를 내리꽂고 HP 12% 회복."},
	"a_multishot": {"name": "부채꼴 사격", "mp": 12, "cd": 3.0, "dur": 0.45, "desc": "다섯 갈래 화살을 부채꼴로 발사."},
	"a_backstep": {"name": "후퇴 사격", "mp": 14, "cd": 4.0, "dur": 0.6, "desc": "뒤로 도약하며 폭발 화살 3발을 쏜다. (회피)"},
	"sn_pierce": {"name": "관통탄", "mp": 26, "cd": 7.0, "dur": 0.75, "desc": "힘을 모아 일직선의 모든 적을 꿰뚫는 일격."},
	"rg_rain": {"name": "화살비", "mp": 28, "cd": 8.0, "dur": 0.55, "desc": "전방 지역에 1.6초간 화살비를 쏟아붓는다."},
	"b_slam": {"name": "대지 강타", "mp": 14, "cd": 4.0, "dur": 0.85, "desc": "도약 후 내려찍어 주변 적을 띄운다."},
	"b_charge": {"name": "철갑 돌진", "mp": 12, "cd": 3.5, "dur": 0.7, "desc": "슈퍼아머 상태로 돌진해 적들을 쓸어버린다."},
	"jg_quake": {"name": "대지 분쇄", "mp": 30, "cd": 10.0, "dur": 1.0, "desc": "전방으로 3연속 충격파. 6초간 강철 피부(피해 25% 감소)."},
	"ex_execute": {"name": "처형", "mp": 28, "cd": 9.0, "dur": 2.0, "desc": "돌진해 무엇이든(보스 포함) 붙잡아 들어 올린 뒤 내려찍는다."},
	"m_fireball": {"name": "화염구", "mp": 14, "cd": 2.5, "dur": 0.5, "desc": "폭발하는 화염구. 화상 피해를 남긴다."},
	"m_nova": {"name": "냉기 폭발", "mp": 18, "cd": 6.0, "dur": 0.6, "desc": "주변 적을 2.5초간 얼린다."},
	"el_meteor": {"name": "운석 낙하", "mp": 34, "cd": 9.0, "dur": 0.8, "desc": "전방에 운석을 떨어뜨려 광역 대폭발."},
	"wl_souls": {"name": "망령 소환", "mp": 28, "cd": 7.0, "dur": 0.6, "desc": "적을 추적하는 망령 4기. 적중 시 흡혈."},
}

# -------------------------------------------------------------- 아이템 ----
var ITEMS := {
	"hp_potion": {"name": "치유 물약", "type": "potion", "price": 40, "color": Color(0.85, 0.12, 0.18), "desc": "HP 40% 회복"},
	"mp_potion": {"name": "마나 물약", "type": "potion", "price": 40, "color": Color(0.2, 0.38, 0.95), "desc": "MP 60% 회복"},
	"elixir": {"name": "달빛 엘릭서", "type": "potion", "price": 160, "color": Color(0.95, 0.85, 0.4), "desc": "HP·MP 완전 회복"},
	"scroll_fire": {"name": "화염의 두루마리", "type": "scroll", "element": "fire", "price": 70, "color": Color(1.0, 0.42, 0.1), "desc": "전방으로 연쇄 화염 폭발 + 화상"},
	"scroll_ice": {"name": "빙결의 두루마리", "type": "scroll", "element": "ice", "price": 70, "color": Color(0.45, 0.8, 1.0), "desc": "주변의 적을 3초간 얼림"},
	"scroll_thunder": {"name": "뇌전의 두루마리", "type": "scroll", "element": "thunder", "price": 80, "color": Color(1.0, 0.92, 0.35), "desc": "가까운 적 6명에게 낙뢰"},
	"scroll_holy": {"name": "성광의 두루마리", "type": "scroll", "element": "holy", "price": 90, "color": Color(1.0, 0.96, 0.8), "desc": "HP 25% 회복 + 주변 신성 피해 (언데드 2배)"},
}
## 퀵슬롯에 표시되는 순서 (포션 → 속성별 두루마리)
var QUICK_ORDER := ["hp_potion", "mp_potion", "elixir", "scroll_fire", "scroll_ice", "scroll_thunder", "scroll_holy"]
var SHOP_ITEMS := ["hp_potion", "mp_potion", "elixir", "scroll_fire", "scroll_ice", "scroll_thunder", "scroll_holy"]

# ------------------------------------------------------------------ 적 ----
var ENEMIES := {
	"ghoul": {"name": "구울", "hp": 60, "atk": 14, "def": 1, "speed": 150, "ai": "melee", "reach": 70, "cd": 1.4, "windup": 0.4,
		"exp": 12, "gold": 6, "color": Color(0.3, 0.38, 0.28), "skin": Color(0.5, 0.58, 0.45), "head": "bare", "weapon": "claw",
		"size": 0.95, "crouch": 0.35, "lean": 0.6, "undead": true},
	"skeleton": {"name": "해골 병사", "hp": 85, "atk": 18, "def": 4, "speed": 130, "ai": "melee", "reach": 88, "cd": 1.6, "windup": 0.45,
		"exp": 16, "gold": 8, "color": Color(0.42, 0.38, 0.32), "skin": Color(0.85, 0.82, 0.72), "head": "skull", "weapon": "sword",
		"size": 1.0, "bulk": 0.8, "undead": true},
	"cultist_archer": {"name": "광신도 궁수", "hp": 55, "atk": 15, "def": 1, "speed": 140, "ai": "ranged", "reach": 560, "cd": 2.3, "windup": 0.55,
		"exp": 15, "gold": 9, "color": Color(0.28, 0.12, 0.14), "head": "hood", "weapon": "bow", "size": 0.95},
	"dark_mage": {"name": "흑마술사", "hp": 60, "atk": 22, "def": 2, "speed": 110, "ai": "caster", "reach": 650, "cd": 3.2, "windup": 0.8,
		"exp": 20, "gold": 12, "color": Color(0.2, 0.08, 0.3), "head": "hood", "weapon": "staff", "eyes": Color(0.8, 0.3, 1.0), "size": 1.0},
	"brute": {"name": "오우거 도살자", "hp": 260, "atk": 34, "def": 6, "speed": 95, "ai": "brute", "reach": 112, "cd": 2.4, "windup": 0.7,
		"exp": 40, "gold": 25, "color": Color(0.4, 0.28, 0.22), "skin": Color(0.55, 0.45, 0.35), "head": "bare", "weapon": "club",
		"size": 1.45, "bulk": 1.5, "grabbable": false, "armor": true},
	"wolf": {"name": "굶주린 늑대", "hp": 45, "atk": 12, "def": 0, "speed": 270, "ai": "melee", "reach": 64, "cd": 1.1, "windup": 0.32,
		"exp": 10, "gold": 4, "color": Color(0.28, 0.27, 0.3), "size": 0.85, "beast": true, "lunge": 320},
	"knight": {"name": "타락한 기사", "hp": 160, "atk": 26, "def": 10, "speed": 120, "ai": "melee", "reach": 98, "cd": 1.8, "windup": 0.5,
		"exp": 32, "gold": 18, "color": Color(0.2, 0.2, 0.25), "trim": Color(0.45, 0.12, 0.12), "head": "helm", "weapon": "sword",
		"size": 1.15, "bulk": 1.15, "guard": 0.5},
	# ------------------------------------------------------------ 보스 ----
	"grave_warden": {"name": "묘지기 고르무트", "boss": true, "hp": 900, "atk": 30, "def": 6, "speed": 115, "reach": 150,
		"exp": 300, "gold": 220, "color": Color(0.24, 0.28, 0.24), "skin": Color(0.6, 0.62, 0.55), "trim": Color(0.4, 0.38, 0.3),
		"head": "horns", "weapon": "club", "size": 1.9, "bulk": 1.4, "undead": true,
		"moves": ["smash", "charge", "summon", "smash"], "summon": "skeleton"},
	"hollow_witch": {"name": "공허의 마녀 엘리세", "boss": true, "hp": 800, "atk": 28, "def": 4, "speed": 135, "reach": 130,
		"exp": 320, "gold": 240, "color": Color(0.14, 0.06, 0.18), "skin": Color(0.75, 0.7, 0.78), "trim": Color(0.6, 0.2, 0.7),
		"head": "hood", "weapon": "staff", "eyes": Color(0.8, 0.3, 1.0), "size": 1.6, "undead": true,
		"moves": ["orb_fan", "teleport", "curse_aoe", "summon"], "summon": "ghoul"},
	"ash_wolf_king": {"name": "잿갈기 늑대왕", "boss": true, "hp": 1000, "atk": 32, "def": 6, "speed": 175, "reach": 140,
		"exp": 420, "gold": 300, "color": Color(0.32, 0.3, 0.32), "size": 2.0, "beast": true,
		"moves": ["pounce", "charge", "summon", "smash"], "summon": "wolf"},
	"rot_priest": {"name": "부패의 사제 모르그", "boss": true, "hp": 950, "atk": 31, "def": 5, "speed": 120, "reach": 130,
		"exp": 440, "gold": 320, "color": Color(0.22, 0.26, 0.12), "skin": Color(0.5, 0.55, 0.35), "trim": Color(0.55, 0.6, 0.2),
		"head": "hood", "weapon": "staff", "eyes": Color(0.6, 1.0, 0.3), "size": 1.75, "bulk": 1.3,
		"moves": ["curse_aoe", "orb_fan", "teleport", "summon"], "summon": "dark_mage"},
	"blood_commander": {"name": "피의 기사단장 바르크", "boss": true, "hp": 1150, "atk": 34, "def": 10, "speed": 135, "reach": 160,
		"exp": 560, "gold": 400, "color": Color(0.3, 0.06, 0.07), "trim": Color(0.5, 0.48, 0.46),
		"head": "helm", "weapon": "greatsword", "size": 1.85, "bulk": 1.3,
		"moves": ["smash", "charge", "slash_wave", "summon"], "summon": "knight"},
	"lunatic_apostle": {"name": "광월의 사도", "boss": true, "hp": 1300, "atk": 36, "def": 8, "speed": 145, "reach": 150,
		"exp": 800, "gold": 600, "color": Color(0.1, 0.02, 0.06), "skin": Color(0.9, 0.85, 0.9), "trim": Color(0.85, 0.15, 0.25),
		"head": "horns", "weapon": "staff", "eyes": Color(1.0, 0.1, 0.2), "size": 1.95, "bulk": 1.2,
		"moves": ["smash", "orb_fan", "teleport", "curse_aoe", "slash_wave", "pounce"], "summon": ""},
}

# -------------------------------------------------------------- 스테이지 ----
# 드래곤즈 크라운식 진행: 마을 → 지도에서 스테이지/루트 선택 → 구역(방)을 순서대로 돌파
# → 갈림길에서 샛길 선택 → 보스 → 마을 귀환 또는 연속 진행(보상 배율 상승).
# 루트 B는 해당 스테이지의 루트 A를 클리어하면 열리며, 다른 보스가 기다린다.
var STAGES := [
	{"id": "s1", "name": "잿빛 묘지", "desc": "붉은 달 아래 죽은 자들이 일어나는 마을 외곽의 묘지.",
		"routes": {
			"A": {"name": "묘지기의 길", "theme": "graveyard", "boss": "grave_warden", "rooms": [
				{"type": "battle", "waves": [["ghoul", "ghoul", "ghoul"], ["ghoul", "skeleton", "ghoul"]]},
				{"type": "battle", "waves": [["skeleton", "skeleton", "cultist_archer"], ["ghoul", "ghoul", "skeleton", "ghoul"]]},
				{"type": "fork"},
				{"type": "battle", "waves": [["skeleton", "cultist_archer", "ghoul"], ["brute", "ghoul"]]},
				{"type": "boss", "boss": "grave_warden"}]},
			"B": {"name": "지하 납골당", "theme": "crypt", "boss": "hollow_witch", "rooms": [
				{"type": "battle", "waves": [["skeleton", "skeleton", "ghoul"], ["dark_mage", "ghoul", "ghoul"]]},
				{"type": "battle", "waves": [["skeleton", "skeleton", "skeleton"], ["cultist_archer", "dark_mage", "ghoul", "ghoul"]]},
				{"type": "fork"},
				{"type": "battle", "waves": [["brute", "ghoul"], ["skeleton", "skeleton", "dark_mage"]]},
				{"type": "boss", "boss": "hollow_witch"}]},
		}},
	{"id": "s2", "name": "검은 숲", "desc": "늑대 울음과 썩은 안개가 뒤덮은 고대의 숲.",
		"routes": {
			"A": {"name": "늑대 울음 숲길", "theme": "forest", "boss": "ash_wolf_king", "rooms": [
				{"type": "battle", "waves": [["wolf", "wolf", "wolf"], ["wolf", "cultist_archer", "wolf", "wolf"]]},
				{"type": "battle", "waves": [["skeleton", "wolf", "wolf", "cultist_archer"], ["brute", "wolf", "wolf"]]},
				{"type": "fork"},
				{"type": "battle", "waves": [["knight", "wolf", "wolf"], ["cultist_archer", "cultist_archer", "brute"]]},
				{"type": "battle", "waves": [["wolf", "wolf", "wolf", "wolf", "wolf"]]},
				{"type": "boss", "boss": "ash_wolf_king"}]},
			"B": {"name": "썩은 늪", "theme": "swamp", "boss": "rot_priest", "rooms": [
				{"type": "battle", "waves": [["ghoul", "ghoul", "dark_mage", "ghoul"], ["brute", "ghoul", "ghoul"]]},
				{"type": "battle", "waves": [["dark_mage", "dark_mage", "skeleton"], ["knight", "ghoul", "ghoul"]]},
				{"type": "fork"},
				{"type": "battle", "waves": [["brute", "brute"], ["dark_mage", "cultist_archer", "skeleton", "skeleton"]]},
				{"type": "battle", "waves": [["knight", "dark_mage", "ghoul", "ghoul"]]},
				{"type": "boss", "boss": "rot_priest"}]},
		}},
	{"id": "s3", "name": "월식 성채", "desc": "광월의 사도가 군림하는 피에 물든 옛 왕국의 성.",
		"routes": {
			"A": {"name": "성벽 회랑", "theme": "castle", "boss": "blood_commander", "rooms": [
				{"type": "battle", "waves": [["knight", "skeleton", "skeleton"], ["cultist_archer", "cultist_archer", "knight"]]},
				{"type": "battle", "waves": [["brute", "knight"], ["dark_mage", "skeleton", "skeleton", "skeleton"]]},
				{"type": "fork"},
				{"type": "battle", "waves": [["knight", "knight", "cultist_archer"], ["brute", "brute", "dark_mage"]]},
				{"type": "battle", "waves": [["knight", "knight", "knight"]]},
				{"type": "boss", "boss": "blood_commander"}]},
			"B": {"name": "광월의 대성당", "theme": "cathedral", "boss": "lunatic_apostle", "rooms": [
				{"type": "battle", "waves": [["dark_mage", "dark_mage", "knight"], ["ghoul", "ghoul", "ghoul", "ghoul", "brute"]]},
				{"type": "battle", "waves": [["knight", "knight", "cultist_archer", "cultist_archer"], ["brute", "dark_mage", "dark_mage"]]},
				{"type": "fork"},
				{"type": "battle", "waves": [["knight", "brute", "knight"], ["dark_mage", "dark_mage", "dark_mage", "skeleton"]]},
				{"type": "battle", "waves": [["knight", "knight", "brute", "brute"]]},
				{"type": "boss", "boss": "lunatic_apostle"}]},
		}},
]

# ----------------------------------------------------------- 배경 테마 ----
var THEMES := {
	"town": {"sky_top": Color(0.03, 0.03, 0.09), "sky_bot": Color(0.16, 0.09, 0.2), "moon": Color(0.95, 0.88, 0.72),
		"far": Color(0.06, 0.05, 0.11), "mid": Color(0.08, 0.06, 0.1), "ground": Color(0.19, 0.16, 0.15), "ground2": Color(0.12, 0.1, 0.1),
		"fog": Color(0.55, 0.5, 0.62, 0.07), "far_kind": "hills_castle", "mid_kind": "houses", "prop": "lamps"},
	"graveyard": {"sky_top": Color(0.04, 0.02, 0.07), "sky_bot": Color(0.24, 0.07, 0.1), "moon": Color(0.88, 0.22, 0.18),
		"far": Color(0.07, 0.04, 0.08), "mid": Color(0.05, 0.035, 0.06), "ground": Color(0.15, 0.13, 0.14), "ground2": Color(0.09, 0.08, 0.09),
		"fog": Color(0.55, 0.45, 0.55, 0.1), "far_kind": "hills", "mid_kind": "dead_trees", "prop": "graves"},
	"crypt": {"sky_top": Color(0.03, 0.025, 0.035), "sky_bot": Color(0.1, 0.075, 0.09), "moon": Color(0, 0, 0, 0),
		"far": Color(0.07, 0.06, 0.075), "mid": Color(0.045, 0.038, 0.05), "ground": Color(0.14, 0.12, 0.12), "ground2": Color(0.08, 0.07, 0.07),
		"fog": Color(0.4, 0.35, 0.45, 0.09), "far_kind": "wall_arches", "mid_kind": "pillars", "prop": "torches"},
	"forest": {"sky_top": Color(0.02, 0.04, 0.05), "sky_bot": Color(0.08, 0.14, 0.13), "moon": Color(0.82, 0.9, 0.8),
		"far": Color(0.03, 0.07, 0.07), "mid": Color(0.02, 0.045, 0.04), "ground": Color(0.12, 0.13, 0.1), "ground2": Color(0.07, 0.08, 0.06),
		"fog": Color(0.5, 0.6, 0.55, 0.1), "far_kind": "pines", "mid_kind": "dead_trees", "prop": "roots"},
	"swamp": {"sky_top": Color(0.03, 0.04, 0.03), "sky_bot": Color(0.14, 0.16, 0.08), "moon": Color(0.75, 0.82, 0.4),
		"far": Color(0.05, 0.07, 0.04), "mid": Color(0.035, 0.05, 0.03), "ground": Color(0.13, 0.14, 0.09), "ground2": Color(0.07, 0.09, 0.05),
		"fog": Color(0.45, 0.6, 0.3, 0.13), "far_kind": "hills", "mid_kind": "dead_trees", "prop": "bones"},
	"castle": {"sky_top": Color(0.05, 0.02, 0.04), "sky_bot": Color(0.3, 0.06, 0.06), "moon": Color(0.95, 0.2, 0.12),
		"far": Color(0.08, 0.03, 0.05), "mid": Color(0.06, 0.03, 0.04), "ground": Color(0.17, 0.14, 0.14), "ground2": Color(0.1, 0.08, 0.08),
		"fog": Color(0.6, 0.35, 0.35, 0.08), "far_kind": "castle", "mid_kind": "pillars", "prop": "torches"},
	"cathedral": {"sky_top": Color(0.03, 0.01, 0.05), "sky_bot": Color(0.2, 0.04, 0.16), "moon": Color(1.0, 0.25, 0.45),
		"far": Color(0.07, 0.02, 0.08), "mid": Color(0.05, 0.02, 0.06), "ground": Color(0.16, 0.12, 0.15), "ground2": Color(0.1, 0.07, 0.09),
		"fog": Color(0.6, 0.35, 0.6, 0.09), "far_kind": "spires", "mid_kind": "arches", "prop": "candles"},
}
