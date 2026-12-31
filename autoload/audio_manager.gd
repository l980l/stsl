# autoload/audio_manager.gd
class_name AudioManagerClass
extends Node

const _SETTINGS_PATH := "user://audio_settings.json"
const _SFX_BASE := "res://assets/audio/sfx/"
const _BGM_BASE := "res://assets/audio/bgm/"
const _RATE_MS := 50
const _POOL_SIZE := 16
const _BUS_MAP: Dictionary = {"master": "Master", "sfx": "SFX", "music": "Music", "ui": "UI"}
const _BGM_FADE_IN := 1.0  # 페이드인 시간(초)
const _BGM_FADE_OUT := 1.2  # 페이드아웃 시간(초)
const _BGM_PHASES := ["", "_p2", "_p3"]
# 중국·한국 신화를 도교·불교로 바꾸기 전에 만든 곡이라 파일은 옛 이름이다.
# 짝은 docs/game_design/enemies_daoist.md 와 enemies_buddhist.md 의 "검증" 표를 따른다.
const _BGM_FILE_NAMES := {
	"daoist": "chinese",
	"eastern_king": "chiyou",
	"xuanwu": "erlang_shen",
	"jade_emperor": "pangu",
	"buddhist": "korean",
	"mahavairocana": "dangun",
	"guanyin": "samsin_grandma",
	"acalanatha": "gusamseung_halmang",
}

var _pool: Array[AudioStreamPlayer] = []
var _ui_player: AudioStreamPlayer
var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_cur: int = 0
var _bgm_fadeout_timer: Timer
var _bgm_tween: Tween = null  # 배경 음악 크기를 바꾸는 트윈은 언제나 하나

var _sfx_variants: Dictionary = {}  # key → Array[AudioStream]
var _sfx_rr: Dictionary = {}  # key → 다음 재생 인덱스 (라운드로빈)
var _last_ms: Dictionary = {}
var _warned: Dictionary = {}

var _vol: Dictionary = {"master": 1.0, "sfx": 1.0, "music": 0.8, "ui": 1.0}
var _bgm_base_key: String = ""
var _bgm_category: String = ""
var _bgm_identifier: String = ""
var _bgm_phase: int = 0


func _ready() -> void:
	_ensure_buses()
	_build_pool()
	_load_settings()
	_apply_volumes()


func _ensure_buses() -> void:
	for bname: String in ["SFX", "Music", "UI"]:
		if AudioServer.get_bus_index(bname) < 0:
			var idx := AudioServer.get_bus_count()
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, &"Master")
	# SFX 버스 컴프레서 — 효과음이 겹쳐 출력이 누적되면 임계값 초과분을 자동 압축.
	# 사운드마다 수동으로 dB 맞출 필요 없이 버스 단에서 전체 라우드니스를 제어.
	var _sfx_idx := AudioServer.get_bus_index("SFX")
	if _sfx_idx >= 0 and AudioServer.get_bus_effect_count(_sfx_idx) == 0:
		var _comp := AudioEffectCompressor.new()
		_comp.threshold = -4.0  # 이 레벨 이상부터 감쇠 — 단일 효과음은 통과, 겹침 누적만 억제
		_comp.ratio = 2.0  # 초과분을 1/2 로 압축
		_comp.attack_us = 20.0  # 빠른 반응 — 타격음 어택 보존
		_comp.release_ms = 120.0
		AudioServer.add_bus_effect(_sfx_idx, _comp)


func _build_pool() -> void:
	for _i in _POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	_ui_player = AudioStreamPlayer.new()
	_ui_player.bus = &"UI"
	add_child(_ui_player)
	for _i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		p.volume_db = -80.0
		p.finished.connect(_on_bgm_finished.bind(p))
		add_child(p)
		_bgm_players.append(p)
	_bgm_fadeout_timer = Timer.new()
	_bgm_fadeout_timer.one_shot = true
	_bgm_fadeout_timer.ignore_time_scale = true  # 음악은 킬캠의 느린 화면에도 느려지지 않는다
	_bgm_fadeout_timer.timeout.connect(_on_bgm_fadeout_timer)
	add_child(_bgm_fadeout_timer)


func _resolve_variants(key: String) -> Array:
	if _sfx_variants.has(key):
		return _sfx_variants[key]
	var streams: Array = []
	# key_1, key_2, ... 순서로 존재하는 것까지 로드
	for i in range(1, 10):
		var found := false
		for ext: String in [".wav", ".ogg", ".mp3"]:
			var path := _SFX_BASE + key + "_" + str(i) + ext
			if ResourceLoader.exists(path):
				streams.append(ResourceLoader.load(path) as AudioStream)
				found = true
				break
		if not found:
			break
	# fallback: 번호 없는 단일 파일
	if streams.is_empty():
		for ext: String in [".wav", ".ogg", ".mp3"]:
			var path := _SFX_BASE + key + ext
			if ResourceLoader.exists(path):
				streams.append(ResourceLoader.load(path) as AudioStream)
				break
	if streams.is_empty() and not _warned.get(key, false):
		_warned[key] = true
		push_warning("[AudioManager] SFX 없음: " + key)
	_sfx_variants[key] = streams
	return streams


func play_sfx(key: String, vol_db: float = 0.0) -> void:
	var now := Time.get_ticks_msec()
	if _last_ms.get(key, 0) + _RATE_MS > now:
		return
	_last_ms[key] = now
	var variants := _resolve_variants(key)
	if variants.is_empty():
		return
	var idx: int = _sfx_rr.get(key, 0) % variants.size()
	_sfx_rr[key] = idx + 1
	var s: AudioStream = variants[idx]
	for p: AudioStreamPlayer in _pool:
		if not p.playing:
			p.stream = s
			p.volume_db = vol_db
			p.play()
			return


func play_ui(key: String) -> void:
	var variants := _resolve_variants(key)
	if variants.is_empty():
		return
	var idx: int = _sfx_rr.get(key, 0) % variants.size()
	_sfx_rr[key] = idx + 1
	_ui_player.stream = variants[idx]
	_ui_player.play()


func play_bgm(key: String, fade: float = _BGM_FADE_IN) -> void:
	for ext: String in [".ogg", ".wav", ".mp3"]:
		var path := _BGM_BASE + key + ext
		if ResourceLoader.exists(path):
			_bgm_fadeout_timer.stop()
			var nxt := 1 - _bgm_cur
			var prev := _bgm_players[_bgm_cur]
			_bgm_players[nxt].stream = ResourceLoader.load(path)
			_bgm_players[nxt].volume_db = -80.0
			_bgm_players[nxt].play()
			var tw := _new_bgm_tween().set_parallel(true)
			tw.tween_property(prev, "volume_db", -80.0, fade)
			tw.tween_property(_bgm_players[nxt], "volume_db", 0.0, fade)
			tw.chain().tween_callback(prev.stop)
			_bgm_cur = nxt
			# 트랙 종료 전 페이드아웃 타이머 설정
			var length: float = _bgm_players[nxt].stream.get_length()
			if length > _BGM_FADE_OUT + fade:
				_bgm_fadeout_timer.start(length - _BGM_FADE_OUT)
			return
	if not _warned.get("bgm_" + key, false):
		_warned["bgm_" + key] = true
		push_warning("[AudioManager] BGM 없음: " + key)


func _on_bgm_fadeout_timer() -> void:
	var p := _bgm_players[_bgm_cur]
	if not p.playing:
		return
	var tw := _new_bgm_tween()
	tw.tween_property(p, "volume_db", -80.0, _BGM_FADE_OUT)
	tw.tween_callback(p.stop)
	tw.tween_callback(_play_next_bgm)


# 컴퓨터가 심하게 느려져 타이머나 페이드아웃보다 곡이 먼저 끝난 경우. stop()으로 멈추면 오지 않는다.
func _on_bgm_finished(p: AudioStreamPlayer) -> void:
	if p == _bgm_players[_bgm_cur]:
		_play_next_bgm()


func _play_next_bgm() -> void:
	if not _bgm_category.is_empty():
		play_bgm_dynamic(_bgm_category, _bgm_identifier, _bgm_phase)


# 앞의 트윈을 끊는다. 남겨 두면 뒤늦게 새 곡을 멈추거나 앞 화면의 곡을 다시 부른다.
func _new_bgm_tween() -> Tween:
	if _bgm_tween != null:
		_bgm_tween.kill()
	_bgm_tween = create_tween().set_ignore_time_scale(true)
	return _bgm_tween


func play_bgm_dynamic(category: String, identifier: String, phase: int = 0) -> void:
	# category="battle", identifier="greek" → bgm_battle_greek (variant 랜덤)
	# category="boss", identifier="hydra", phase=0 → bgm_boss_hydra
	# category="boss", identifier="hydra", phase=1 → bgm_boss_hydra_p2
	var base_key := bgm_base_key(category, identifier, phase)
	var resolved_key := base_key
	var available_variants := _bgm_variants(base_key)

	if base_key == _bgm_base_key and _bgm_players[_bgm_cur].playing:
		return

	if not available_variants.is_empty():
		resolved_key = base_key + "_" + str(available_variants[randi() % available_variants.size()])

	_bgm_base_key = base_key
	_bgm_category = category
	_bgm_identifier = identifier
	_bgm_phase = phase
	play_bgm(resolved_key)


func bgm_base_key(category: String, identifier: String, phase: int = 0) -> String:
	if identifier.is_empty():
		return "bgm_" + category
	var base := "bgm_%s_%s" % [category, _BGM_FILE_NAMES.get(identifier, identifier)]
	if category != "boss":
		return base
	# 1·2막 보스는 3국면 곡이 없다. 끊기지 않게 가장 가까운 앞 국면의 곡을 이어 쓴다.
	var last: int = clampi(phase, 0, _BGM_PHASES.size() - 1)
	for i in range(last, -1, -1):
		if has_bgm(base + _BGM_PHASES[i]):
			return base + _BGM_PHASES[i]
	return base + _BGM_PHASES[last]


func has_bgm(base_key: String) -> bool:
	return _bgm_file_exists(base_key) or not _bgm_variants(base_key).is_empty()


# base_key_1, _2, ... 1~9 중 존재하는 것 모두 — gap 허용
func _bgm_variants(base_key: String) -> Array[int]:
	var found: Array[int] = []
	for i in range(1, 10):
		if _bgm_file_exists("%s_%d" % [base_key, i]):
			found.append(i)
	return found


func _bgm_file_exists(key: String) -> bool:
	return [".ogg", ".wav", ".mp3"].any(func(ext: String) -> bool:
		return ResourceLoader.exists(_BGM_BASE + key + ext))


func stop_bgm(fade: float = _BGM_FADE_OUT) -> void:
	_bgm_base_key = ""
	_bgm_category = ""
	_bgm_fadeout_timer.stop()
	# 곡이 바뀌는 중이면 두 곡이 함께 나오고 있다.
	var tw := _new_bgm_tween().set_parallel(true)
	for p in _bgm_players:
		tw.tween_property(p, "volume_db", -80.0, fade)
		tw.tween_callback(p.stop).set_delay(fade)


func get_bus_volume(bus_name: String) -> float:
	return _vol.get(bus_name.to_lower(), 1.0)


func set_bus_volume(bus_name: String, linear: float) -> void:
	var actual: String = _BUS_MAP.get(bus_name.to_lower(), bus_name)
	var idx := AudioServer.get_bus_index(actual)
	if idx < 0:
		return
	linear = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_volume_db(idx, linear_to_db(linear) if linear > 0.001 else -80.0)
	_vol[bus_name.to_lower()] = linear
	_save_settings()


func _apply_volumes() -> void:
	for key: String in _BUS_MAP:
		var idx := AudioServer.get_bus_index(_BUS_MAP[key])
		if idx < 0:
			continue
		var linear: float = _vol.get(key, 1.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear) if linear > 0.001 else -80.0)


func _load_settings() -> void:
	if not FileAccess.file_exists(_SETTINGS_PATH):
		return
	var file := FileAccess.open(_SETTINGS_PATH, FileAccess.READ)
	if not file:
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if data is Dictionary:
		for k: String in data:
			if _vol.has(k):
				_vol[k] = float(data[k])


func _save_settings() -> void:
	var file := FileAccess.open(_SETTINGS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_vol))
		file.close()
