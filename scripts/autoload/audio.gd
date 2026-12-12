extends Node
## 효과음과 BGM. 구 프로젝트(legacy-final) godot/phase2/presentation/game_audio.gd와 audio.js의 규칙을 옮겼다.
##
## 효과음 sfx(이름, 변형):
##   - 같은 이름의 샘플 MP3가 있으면 샘플을 앞쪽 무음을 건너뛰고 재생한다 (swordHit, hurt, mobdie, viesaSnipe ...).
##     같은 샘플은 18ms 안에 다시 시작하지 않는다.
##   - 없으면 합성음 WAV(이름_변형.wav)를 재생한다. 변형은 0~2로, 구 게임에서 콤보 몇 타째인지 등을 나타낸다.
##     합성음은 구 게임 audio.js 출력 × 0.5로 담겨 있어 synth_gain(2배)으로 되돌린다.
##   - hurtH는 hurt 샘플을 쓴다 (구 게임과 같다).
## BGM music(id): 루프 OGG. intro가 있으면(victory, ending) 인트로를 한 번 재생한 뒤 루프로 넘어간다.
## 소리 크기와 음소거는 user://settings.cfg [audio]에 저장한다. M 키로 소리를 켜고 끈다.

signal changed

const CATALOG := "res://assets/audio/audio.json"
const PATH := "user://settings.cfg"
const SECTION := "audio"
const SFX_BUS := &"SFX"
const MUSIC_BUS := &"Music"
const VOICES := 16
const SAMPLE_REPEAT_MS := 18
const FADE := 0.6

var settings_path := PATH  ## 테스트는 다른 파일로 돌린다
var music_volume := 0.7
var sfx_volume := 0.8
var muted := false

var music_list: Array = []
var music_by_id := {}
var samples := {}
var synth := {}
var synth_gain := 2.0
var track := ""                     ## 지금 원하는 곡 (음소거 중에도 기억한다)

var _cache := {}
var _last_sample := {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _music: Array[AudioStreamPlayer] = []
var _music_i := 0
var _tweens: Array = [null, null]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	if parsed is Dictionary:
		music_list = parsed.get("music", [])
		for m in music_list:
			music_by_id[str(m["id"])] = m
		samples = parsed.get("samples", {})
		synth = parsed.get("synth", {})
		synth_gain = float(parsed.get("synth_gain", 2.0))
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		add_child(p)
		_voices.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = MUSIC_BUS
		m.finished.connect(_on_music_finished.bind(m))
		add_child(m)
		_music.append(m)
	load_settings()


## 버스: SFX(×0.9) · Music → Master(×0.8 → 컴프레서). 구 게임 브라우저 믹스(sfxB .9, master .8, DynamicsCompressor)
func _make_buses() -> void:
	for b in [SFX_BUS, MUSIC_BUS]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, &"Master")
	var master := AudioServer.get_bus_index(&"Master")
	if AudioServer.get_bus_effect_count(master) == 0:
		var comp := AudioEffectCompressor.new()
		comp.threshold = -24.0
		comp.ratio = 12.0
		comp.attack_us = 3000.0
		comp.release_ms = 250.0
		AudioServer.add_bus_effect(master, comp)
	AudioServer.set_bus_volume_db(master, linear_to_db(0.8))


# ------------------------------------------------------------ 효과음 ----
func sfx(name: String, variant: int = 0, volume: float = 1.0) -> void:
	if name == "" or muted:
		return
	var sample_name := "hurt" if name == "hurtH" else name
	if samples.has(sample_name):
		_play_sample(sample_name, volume)
		return
	var n := int(synth.get(name, 0))
	if n <= 0:
		return
	var path := "res://assets/audio/sfx/%s_%d.wav" % [name, clampi(variant, 0, n - 1)]
	_play(_load(path), 0.0, synth_gain * volume)


func has_sound(name: String) -> bool:
	return samples.has("hurt" if name == "hurtH" else name) or synth.has(name)


func _play_sample(name: String, volume: float) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last_sample.get(name, -1000)) < SAMPLE_REPEAT_MS:
		return
	_last_sample[name] = now
	var s: Dictionary = samples[name]
	_play(_load(str(s["file"])), float(s.get("offset", 0.0)), volume)


func _play(stream: AudioStream, from: float, gain: float) -> void:
	if stream == null:
		return
	var p := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	p.stream = stream
	p.volume_db = linear_to_db(maxf(gain, 0.0001))
	p.play(from)


func _load(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


# ------------------------------------------------------------ BGM ----
func music(id: String, fade: float = FADE) -> void:
	if id == track and _current().playing:
		return
	track = id
	if muted:
		return
	_start(id, fade)


func stop_music(fade: float = FADE) -> void:
	track = ""
	_fade_out(_music_i, fade)


func track_name(id: String = "") -> String:
	var m: Dictionary = music_by_id.get(id if id != "" else track, {})
	return str(m.get("name", ""))


func _current() -> AudioStreamPlayer:
	return _music[_music_i]


func _start(id: String, fade: float) -> void:
	var m: Dictionary = music_by_id.get(id, {})
	if m.is_empty():
		return
	_fade_out(_music_i, fade)
	_music_i = 1 - _music_i
	var p := _current()
	var intro := str(m.get("intro", ""))
	var stream := _load(intro if intro != "" else str(m["loop"]))
	_set_loop(stream, intro == "")
	p.stream = stream
	p.set_meta("id", id)
	p.set_meta("intro", intro != "")
	var base := linear_to_db(float(m.get("gain", 1.0)))
	p.set_meta("base_db", base)
	# 승리·엔딩 팡파르는 첫 음부터 또렷하게, 일반 곡은 천천히 들어온다
	var t := 0.05 if intro != "" else fade
	p.volume_db = -60.0 if t > 0.0 else base
	p.play()
	if _tweens[_music_i] != null:
		_tweens[_music_i].kill()
	if t > 0.0:
		_tweens[_music_i] = create_tween()
		_tweens[_music_i].tween_property(p, "volume_db", base, t)


func _fade_out(i: int, fade: float) -> void:
	var p := _music[i]
	if _tweens[i] != null:
		_tweens[i].kill()
	if not p.playing:
		return
	if fade <= 0.0:
		p.stop()
		return
	_tweens[i] = create_tween()
	_tweens[i].tween_property(p, "volume_db", -60.0, fade)
	_tweens[i].tween_callback(p.stop)


func _on_music_finished(p: AudioStreamPlayer) -> void:
	if p != _current() or not p.get_meta("intro", false):
		return
	var m: Dictionary = music_by_id.get(str(p.get_meta("id", "")), {})
	var loop := _load(str(m.get("loop", "")))
	_set_loop(loop, true)
	p.set_meta("intro", false)
	p.stream = loop
	p.play()


static func _set_loop(stream: AudioStream, on: bool) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = on
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = on
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if on else AudioStreamWAV.LOOP_DISABLED


# ------------------------------------------------------------ 설정 ----
func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply()


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply()


func set_muted(on: bool) -> void:
	muted = on
	_apply()
	if muted:
		for p in _voices:
			p.stop()
		var keep := track
		_fade_out(_music_i, 0.2)
		track = keep
	elif track != "":
		_start(track, FADE)
	save_settings()


func _apply() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(SFX_BUS), linear_to_db(maxf(0.9 * sfx_volume, 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MUSIC_BUS), linear_to_db(maxf(music_volume, 0.0001)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index(SFX_BUS), muted or sfx_volume <= 0.0)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(MUSIC_BUS), muted or music_volume <= 0.0)
	changed.emit()


func load_settings(path: String = "") -> void:
	if path == "":
		path = settings_path
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		music_volume = clampf(float(cfg.get_value(SECTION, "music", music_volume)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value(SECTION, "sfx", sfx_volume)), 0.0, 1.0)
		muted = bool(cfg.get_value(SECTION, "muted", false))
	_apply()


func save_settings(path: String = "") -> Error:
	if path == "":
		path = settings_path
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION, "music", music_volume)
	cfg.set_value(SECTION, "sfx", sfx_volume)
	cfg.set_value(SECTION, "muted", muted)
	return cfg.save(path)


## 게임을 끝내기 전에 부른다: 소리를 멈추고 엔진이 재생을 놓을 때까지 잠깐 기다린 뒤 끝낸다.
## (OGG를 재생하는 채로 끝내면 엔진이 재생 객체를 놓기 전에 닫혀 "resources still in use" 경고가 뜬다)
func quit_game(code: int = 0) -> void:
	stop_music(0.0)
	for p in _voices:
		p.stop()
	# 오디오 스레드는 실제 시간으로 돈다 (--fixed-fps 테스트에서는 게임 시간이 훨씬 빨리 흐른다)
	var until := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
	get_tree().quit(code)


## 끝낼 때 재생 중인 스트림을 놓는다
func _exit_tree() -> void:
	for p in _music + _voices:
		p.stop()
		p.stream = null
	_cache.clear()


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_M:
		set_muted(not muted)
