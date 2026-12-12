class_name PrologueData
extends RefCounted
## 프롤로그 진행표 (뼈대). 구역 순서와 배경은 assets/prologue/maps/zones.json을 따른다.
##
## 구역 하나:
##   enter  구역에 들어오면 차례로 보여 줄 컷신 자리 카드 [{title, text, action?}]
##          action "join_viesa" = 카드를 넘기면 비에사가 합류한다
##   hint   화면 아래 안내 줄 (튜토리얼 자리). {attack} 같은 자리에는 지금 키 배치의 키 이름이 들어간다 (Controls.hint_keys)
##   waves  [{at: 선두 영웅이 구역 폭의 이 비율을 지나면 시작, spawn: [[적 종류, "left"|"right"], ...], after?: 카드 목록}]
##          웨이브가 시작되면 화면이 잠기고, 적을 모두 쓰러뜨리면 풀린다.
##   exit   마지막 구역에서 오른쪽 끝에 닿으면 보여 줄 카드
##
## 대사·사건 배치는 아직 정하지 않았다. 카드는 무엇이 들어갈 자리인지만 적는다.
## 적은 임시 그림(fig.gd)이다. 판정 값은 scripts/fight/fighter_kit.gd.

const ZONES := [
	{   # 01 붉은 달의 숲 입구
		"enter": [
			{"title": "컷신 자리 · 오프닝", "text": "붉은 달이 뜬 밤, 숲 마을이 습격당한다."},
			{"title": "컷신 자리 · 바렐 첫 등장", "text": "숲 입구에 바렐이 나타난다."},
		],
		"hint": "이동 {move} · 공격 {attack} · 점프 {jump} · 대시 {dash} · 같은 방향 두 번 = 달리기 · 조작 안내는 타이틀에서",
		"waves": [
			{"at": 0.45, "spawn": [["bandit_sword", "right"], ["bandit_sword", "right"]]},
		],
	},
	{   # 02 불길에 휩싸인 숲 마을 성문
		"hint": "{attack} 연타 = 3연타 콤보 · 점프 중 {attack} = 공중 공격",
		"waves": [
			{"at": 0.3, "spawn": [["bandit_sword", "right"], ["bandit_club", "right"], ["bandit_sword", "left"]]},
			{"at": 0.7, "spawn": [["bandit_club", "right"], ["hound", "right"], ["bandit_sword", "left"]]},
		],
	},
	{   # 03 잿빛 숲 마을 골목
		"waves": [
			{"at": 0.35, "spawn": [["bandit_club", "right"], ["bandit_sword", "right"], ["bandit_sword", "left"]]},
			{"at": 0.75, "spawn": [["bandit_club", "right"], ["bandit_club", "left"], ["hound", "right"]]},
		],
	},
	{   # 04 불붙은 숲 속 장터
		"waves": [
			{"at": 0.3, "spawn": [["bandit_sword", "right"], ["bandit_sword", "right"], ["hound", "left"], ["bandit_club", "right"]]},
			{"at": 0.72, "spawn": [["bandit_club", "right"], ["bandit_sword", "left"], ["bandit_sword", "right"]]},
		],
	},
	{   # 05 잿불 속 도살자들의 작업장
		"waves": [
			{"at": 0.35, "spawn": [["hound", "right"], ["hound", "left"], ["bandit_club", "right"]]},
			{"at": 0.75, "spawn": [["bandit_club", "right"], ["bandit_sword", "right"], ["hound", "left"], ["bandit_sword", "left"]]},
		],
	},
	{   # 06 숲에 둘러싸인 불타는 광장 — 비에사 합류, 정예
		"enter": [
			{"title": "컷신 자리 · 비에사 난입", "text": "난전 한가운데로 비에사가 뛰어든다.", "action": "join_viesa"},
		],
		"hint": "2P: 두 번째 패드의 Start나 A로 비에사를 조종 (없으면 임시 AI가 따라온다)",
		"waves": [
			{"at": 0.3, "spawn": [["bandit_sword", "right"], ["bandit_club", "right"], ["bandit_sword", "left"], ["hound", "left"]]},
			{"at": 0.62, "spawn": [["butcher", "right"], ["bandit_sword", "left"]],
				"after": [{"title": "컷신 자리 · 정예 격파", "text": "도살자가 쓰러지고, 둘은 마을 안쪽으로 향한다."}]},
		],
	},
	{   # 07 불붙은 숲과 무너지는 종탑
		"waves": [
			{"at": 0.35, "spawn": [["bandit_sword", "right"], ["bandit_club", "right"], ["bandit_club", "left"], ["hound", "right"]]},
			{"at": 0.75, "spawn": [["bandit_sword", "right"], ["bandit_sword", "left"], ["bandit_club", "right"], ["hound", "left"]]},
		],
	},
	{   # 08 불타는 숲을 비추는 강변
		"waves": [
			{"at": 0.4, "spawn": [["hound", "right"], ["hound", "right"], ["bandit_sword", "left"], ["bandit_club", "right"]]},
		],
	},
	{   # 09 붉은 달 아래 숲 속 들판
		"waves": [
			{"at": 0.35, "spawn": [["bandit_club", "right"], ["bandit_sword", "right"], ["bandit_sword", "left"], ["bandit_club", "left"]]},
		],
		"exit": [
			{"title": "컷신 자리 · 프롤로그 끝", "text": "들판에서 프롤로그를 맺고 1장으로 넘어간다."},
		],
	},
]
