# scenes/debug/frame_profiler.gd
# 프레임이 튀는 순간을 log/spike_log.txt에 적는다. 트리에 있는 동안만 잰다.
extends Node

const BUFFER_FRAMES: int = 60
const THRESHOLD_MS: float = 33.3
const RATIO: float = 2.5
const WARMUP_FRAMES: int = 60
const LOG_PATH := "res://log/spike_log.txt"

var _recent_ms: Array[float] = []
var _warmup_left: int = WARMUP_FRAMES
var _last_spike_msec: int = 0
var _log_file: FileAccess = null


func _enter_tree() -> void:
	_open_log_file()


func _exit_tree() -> void:
	if _log_file == null:
		return
	_log_file.store_line("=== OFF ===")
	_log_file.close()
	_log_file = null


func _process(delta: float) -> void:
	var frame_ms := delta * 1000.0
	_recent_ms.append(frame_ms)
	if _recent_ms.size() > BUFFER_FRAMES:
		_recent_ms.pop_front()
	if _warmup_left > 0:
		_warmup_left -= 1
		return
	var average_ms := _average_ms()
	if frame_ms >= THRESHOLD_MS or (average_ms > 0.0 and frame_ms >= average_ms * RATIO):
		_write_spike(frame_ms, average_ms)


func _average_ms() -> float:
	var total := 0.0
	for frame_ms in _recent_ms:
		total += frame_ms
	return total / float(_recent_ms.size())


func _open_log_file() -> void:
	var real_path := ProjectSettings.globalize_path(LOG_PATH)
	DirAccess.make_dir_recursive_absolute(real_path.get_base_dir())
	if FileAccess.file_exists(real_path):
		_log_file = FileAccess.open(real_path, FileAccess.READ_WRITE)
		if _log_file:
			_log_file.seek_end(0)
	else:
		_log_file = FileAccess.open(real_path, FileAccess.WRITE)
	if _log_file == null:
		push_error("[Profiler] 로그 파일 열기 실패: " + real_path)
		return
	var now := Time.get_datetime_dict_from_system()
	_log_file.store_line("")
	_log_file.store_line(
		"=== ON  %04d-%02d-%02d %02d:%02d:%02d  임계=%.0fms  평균비율=%.1fx ===" % [
			now["year"], now["month"], now["day"],
			now["hour"], now["minute"], now["second"],
			THRESHOLD_MS, RATIO,
		]
	)
	_log_file.flush()


func _write_spike(frame_ms: float, average_ms: float) -> void:
	if _log_file == null:
		return
	var now_msec := Time.get_ticks_msec()
	if _last_spike_msec > 0 and (now_msec - _last_spike_msec) > 2000:
		_log_file.store_line("")
	_last_spike_msec = now_msec

	var scene_name := ""
	if get_tree().current_scene:
		scene_name = get_tree().current_scene.scene_file_path.get_file().get_basename()
	var now := Time.get_datetime_dict_from_system()
	var line := "[%02d:%02d:%02d | %dms | %s]  dt=%.1f  fps=%d  proc=%.2f  draw=%d  nodes=%d  mem=%.1f  %s"
	_log_file.store_line(line % [
		now["hour"], now["minute"], now["second"], now_msec, scene_name,
		frame_ms,
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"x%.1favg" % (frame_ms / average_ms) if average_ms > 0.0 else "",
	])
	_log_file.flush()
