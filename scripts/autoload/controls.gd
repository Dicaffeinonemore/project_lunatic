extends Node
## 조작 체계: 14개 동작, 키 배치 프리셋 두 가지, 사용자 지정 키(저장), 보조 키, 게임패드 배치.
## 구 프로젝트(legacy-final) godot/phase2/core/physical_input.gd, phase4/settings.gd에서 옮겼다.
## 기본 배치는 구 게임의 2번 배치 "PC 액션 (WASD)"이다.
##
## 키 입력은 _input에서 누른 횟수로 센다. 히트스톱처럼 파이터가 갱신되지 않는 사이에
## 눌렀다 뗀 키도 놓치지 않는다 (LocalController가 횟수 변화를 읽는다).

signal changed

const PATH := "user://settings.cfg"
const SECTION := "controls"

const ACTIONS: Array[String] = ["move_left", "move_right", "move_up", "move_down", "jump", "attack", "dash",
	"special", "magic", "skill_1", "skill_2", "skill_3", "skill_4", "skill_5"]
const KIND := {"move_left": "move", "move_right": "move", "move_up": "move", "move_down": "move",
	"jump": "jump", "attack": "attack", "dash": "dash", "special": "special", "magic": "magic",
	"skill_1": "skill", "skill_2": "skill", "skill_3": "skill", "skill_4": "skill", "skill_5": "skill"}
## ACTIONS 순서의 키
const PRESETS := {
	"wasd": [KEY_A, KEY_D, KEY_W, KEY_S, KEY_K, KEY_J, KEY_SHIFT, KEY_SPACE, KEY_L, KEY_U, KEY_I, KEY_O, KEY_P, KEY_H],
	"arcade": [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_X, KEY_Z, KEY_SHIFT, KEY_C, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_W, KEY_E],
}
const PRESET_ORDER := ["wasd", "arcade", "custom"]
const DEFAULT_PRESET := "wasd"
const PRESET_NAME := {"wasd": "1 · PC 액션 (WASD)", "arcade": "2 · 오락실 아케이드", "custom": "3 · 사용자 설정"}
const PRESET_SUB := {"wasd": "WASD + J K L", "arcade": "방향키 + Z X C · A S D", "custom": "원하는 대로"}
const PRESET_DESC := {
	"wasd": "왼손 WASD로 이동, 오른손 J 공격 · K 점프 · L 뇌격. U I O P H에 전투 기술, Space 필살기 · Shift 대시. 방향키·Z/X/V·Ctrl도 보조로 쓸 수 있습니다.",
	"arcade": "오른손 방향키로 이동, 왼손으로 Z 공격 · X 점프 · C 필살기. A S D / Q W E에 뇌격과 전투 기술, Shift 대시. 고전 벨트스크롤에 익숙하다면 추천.",
	"custom": "모든 동작의 키를 직접 정합니다. 동작을 고른 뒤 새 키를 누르거나 키보드 그림의 키를 클릭하세요. 비어 있는 방향키·Z/X/V·Ctrl은 보조 조작으로 동작합니다.",
}
## 아케이드가 아닌 배치에서, 어떤 동작에도 묶이지 않은 이 키들은 보조 조작이 된다
const ALIASES := {KEY_LEFT: "move_left", KEY_RIGHT: "move_right", KEY_UP: "move_up", KEY_DOWN: "move_down",
	KEY_CTRL: "jump", KEY_Z: "attack", KEY_X: "special", KEY_V: "magic"}
## 시스템 키 (바꿀 수 없다): ESC 일시 정지, Enter 확인, M 소리 켜기/끄기
const SYSTEM := {KEY_ESCAPE: "일시 정지", KEY_ENTER: "확인", KEY_M: "소리"}

## 동작 이름. 영웅마다 다른 것은 HERO_NAMES가 덮는다. 아직 없는 기술은 구 게임 이름을 그대로 둔다
const NAMES := {"move_left": "왼쪽", "move_right": "오른쪽", "move_up": "위", "move_down": "아래",
	"jump": "점프", "attack": "공격", "dash": "대시", "special": "필살기", "magic": "뇌격",
	"skill_1": "기술 1", "skill_2": "기술 2", "skill_3": "기술 3", "skill_4": "기술 4", "skill_5": "기술 5"}
const SHORT := {"move_left": "◀이동", "move_right": "▶이동", "move_up": "▲이동", "move_down": "▼이동"}
const HERO_NAMES := {
	"barel": {"skill_1": "견제 찌르기", "skill_2": "내려찍기", "skill_3": "회전 베기", "skill_4": "점프 강하",
		"skill_5": "붉은 파동", "special": "흑월참"},
	"viesa": {"attack": "근접 3연타", "skill_1": "차지 샷", "special": "흑월난사"},
}
const KIND_NAMES := {"move": "이동", "attack": "공격", "jump": "점프", "dash": "대시", "special": "필살기",
	"magic": "뇌격", "skill": "전투 기술", "alias": "보조"}

## 게임패드 배치 (고정). 이동은 왼쪽 스틱·십자키. 대시는 RT로도 된다
const PAD := {"attack": JOY_BUTTON_X, "jump": JOY_BUTTON_A, "dash": JOY_BUTTON_B, "skill_1": JOY_BUTTON_Y,
	"special": JOY_BUTTON_RIGHT_SHOULDER, "magic": JOY_BUTTON_LEFT_SHOULDER}
const PAD_NAMES := {JOY_BUTTON_X: "X", JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_SHOULDER: "LB"}
const TRIGGER_ON := 0.5

var settings_path := PATH  ## 테스트는 다른 파일로 돌린다
var preset := DEFAULT_PRESET
var bindings := {}          ## 동작 → 키 (지금 쓰는 배치)
var custom_bindings := {}   ## 사용자 설정 배치 (프리셋을 바꿔도 남는다)

var _counts := {}           ## 장치(-1 = 키보드, 0~ = 패드) → {동작: 누른 횟수}
var _trigger := {}          ## 패드 → RT가 눌린 상태인가


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()


# ------------------------------------------------------------ 배치 ----
static func preset_bindings(id: String) -> Dictionary:
	var codes: Array = PRESETS.get(id, PRESETS[DEFAULT_PRESET])
	var out := {}
	for i in ACTIONS.size():
		out[ACTIONS[i]] = codes[i]
	return out


## 바꿀 수 있는 키: 영문, 숫자, 방향키, Space, Shift (M은 소리 켜기/끄기라 뺀다)
static func valid_key(key: int) -> bool:
	if key == KEY_M:
		return false
	return (key >= KEY_A and key <= KEY_Z) or (key >= KEY_0 and key <= KEY_9) \
		or key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_SPACE, KEY_SHIFT]


func use_preset(id: String) -> void:
	if id == "custom":
		if custom_bindings.is_empty():
			custom_bindings = preset_bindings(preset)
		bindings = custom_bindings.duplicate()
	else:
		bindings = preset_bindings(id)
	preset = id


func copy_preset(id: String) -> void:
	custom_bindings = preset_bindings(id)
	use_preset("custom")


## 키를 동작에 묶는다. 다른 동작이 쓰던 키면 두 동작의 키를 서로 바꾼다. 사용자 설정으로 넘어간다
func bind(action: String, key: int) -> bool:
	if not ACTIONS.has(action) or not valid_key(key):
		return false
	if preset != "custom":
		custom_bindings = bindings.duplicate()
		use_preset("custom")
	var other = bindings.find_key(key)
	if other != null:
		bindings[other] = bindings[action]
	bindings[action] = key
	custom_bindings = bindings.duplicate()
	return true


func key_of(action: String) -> int:
	return int(bindings.get(action, KEY_NONE))


## 이 키가 하는 동작 (묶인 동작, 없으면 보조 조작). 없으면 ""
func action_of(key: int) -> String:
	var a = bindings.find_key(key)
	if a != null:
		return a
	return alias_of(key)


func alias_of(key: int) -> String:
	if preset == "arcade" or bindings.values().has(key):
		return ""
	return ALIASES.get(key, "")


static func key_name(key: int) -> String:
	match key:
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_SPACE: return "SPACE"
		KEY_SHIFT: return "SHIFT"
		KEY_CTRL: return "CTRL"
		KEY_ESCAPE: return "ESC"
		KEY_ENTER: return "ENTER"
		KEY_NONE: return "-"
	return OS.get_keycode_string(key).to_upper()


func action_key_name(action: String) -> String:
	return key_name(key_of(action))


## 안내 문구용 키 이름: {move}(↑←↓→ 순서로 이어 붙임), {attack}, {jump}, {dash}, {special}, {magic}, {skill_1} ...
func hint_keys() -> Dictionary:
	var out := {}
	for a in ACTIONS:
		out[a] = action_key_name(a)
	out["move"] = "".join([out["move_up"], out["move_left"], out["move_down"], out["move_right"]])
	return out


static func action_name(action: String, hero: String = "") -> String:
	return HERO_NAMES.get(hero, {}).get(action, NAMES.get(action, action))


static func short_name(action: String, hero: String = "") -> String:
	if SHORT.has(action):
		return SHORT[action]
	return action_name(action, hero)


static func pad_name(action: String) -> String:
	if action == "dash":
		return "B / RT"
	return PAD_NAMES.get(PAD.get(action, -1), "")


# ------------------------------------------------------------ 입력 ----
## 키보드로 이 동작을 누르고 있는가 (보조 키 포함)
func key_down(action: String) -> bool:
	var k := key_of(action)
	if k != KEY_NONE and Input.is_physical_key_pressed(k):
		return true
	if preset == "arcade":
		return false
	for alias_key in ALIASES:
		if ALIASES[alias_key] == action and not bindings.values().has(alias_key) \
				and Input.is_physical_key_pressed(alias_key):
			return true
	return false


func pad_down(pad: int, action: String) -> bool:
	if pad < 0:
		return false
	if action == "dash" and Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > TRIGGER_ON:
		return true
	return PAD.has(action) and Input.is_joy_button_pressed(pad, PAD[action])


## 장치에서 이 동작을 지금까지 누른 횟수 (-1 = 키보드)
func press_count(device: int, action: String) -> int:
	return int(_counts.get(device, {}).get(action, 0))


func _count(device: int, action: String) -> void:
	if action == "":
		return
	if not _counts.has(device):
		_counts[device] = {}
	_counts[device][action] = int(_counts[device].get(action, 0)) + 1


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		_count(-1, action_of(code))
	elif event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		if b.pressed:
			var a = PAD.find_key(b.button_index)
			if a != null:
				_count(b.device, a)
	elif event is InputEventJoypadMotion:
		var m := event as InputEventJoypadMotion
		if m.axis == JOY_AXIS_TRIGGER_RIGHT:
			var on := m.axis_value > TRIGGER_ON
			if on and not _trigger.get(m.device, false):
				_count(m.device, "dash")
			_trigger[m.device] = on


# ------------------------------------------------------------ 저장 ----
func load_settings(path: String = "") -> void:
	if path == "":
		path = settings_path
	var cfg := ConfigFile.new()
	var id := DEFAULT_PRESET
	custom_bindings = {}
	if cfg.load(path) == OK:
		id = str(cfg.get_value(SECTION, "preset", DEFAULT_PRESET))
		custom_bindings = _read_bindings(cfg.get_value(SECTION, "custom", {}))
	if not PRESET_ORDER.has(id) or (id == "custom" and custom_bindings.is_empty()):
		id = DEFAULT_PRESET
	use_preset(id)


func save_settings(path: String = "") -> Error:
	if path == "":
		path = settings_path
	var cfg := ConfigFile.new()
	cfg.load(path)   # 다른 구역(소리 등)을 지키려고 먼저 읽는다. 없으면 빈 파일
	cfg.set_value(SECTION, "preset", preset)
	var raw := {}
	for a in custom_bindings:
		raw[a] = int(custom_bindings[a])
	cfg.set_value(SECTION, "custom", raw)
	var err := cfg.save(path)
	changed.emit()
	return err


## 저장된 배치가 14개 동작을 겹치지 않는 올바른 키로 모두 가졌을 때만 쓴다
static func _read_bindings(raw) -> Dictionary:
	var out := {}
	if not raw is Dictionary:
		return out
	for a in ACTIONS:
		var k = raw.get(a)
		if not (k is int or k is float) or not valid_key(int(k)) or out.values().has(int(k)):
			return {}
		out[a] = int(k)
	return out
