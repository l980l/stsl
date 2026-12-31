# 저장 파일을 안전하게 쓰고 읽는 도우미. 쓰는 도중 꺼져도 앞의 내용이 남는다.
extends RefCounted

const TMP_SUFFIX := ".tmp"


# 임시 파일에 끝까지 쓴 뒤에만 원본과 바꾼다. 실패하면 원본은 그대로다.
static func write_text(path: String, text: String) -> bool:
	var tmp := path + TMP_SUFFIX
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_warning("[SafeFile] %s 를 열지 못함: %d" % [tmp, FileAccess.get_open_error()])
		return false
	var written := file.store_string(text)
	file.flush()
	written = written and file.get_error() == OK
	file.close()
	if not written:
		push_warning("[SafeFile] %s 를 끝까지 쓰지 못함" % tmp)
		DirAccess.remove_absolute(tmp)
		return false
	var error := DirAccess.rename_absolute(tmp, path)
	if error != OK:
		push_warning("[SafeFile] %s 를 바꾸지 못함: %d" % [path, error])
	return error == OK


# JSON 사전이 아니면 null. JSON.parse_string 과 달리 깨진 파일을 엔진 오류로 찍지 않는다.
static func read_dict(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return json.data if json.data is Dictionary else null


# Windows 는 원본을 지운 뒤 이름을 바꾸므로 그 사이에 꺼지면 임시 파일만 남는다. 온전하면 되살린다.
static func recover(path: String) -> bool:
	if FileAccess.file_exists(path) or read_dict(path + TMP_SUFFIX) == null:
		return false
	return DirAccess.rename_absolute(path + TMP_SUFFIX, path) == OK


# 읽지 못한 파일을 지우지 않고 옆에 보관한다. 돌려주는 값은 새 파일 이름, 실패하면 빈 글자.
static func set_aside(path: String) -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("T", "-")
	var base := "%s_backup_%s" % [path.get_basename(), stamp]
	var kept := "%s.%s" % [base, path.get_extension()]
	var n := 2
	while FileAccess.file_exists(kept):
		kept = "%s_%d.%s" % [base, n, path.get_extension()]
		n += 1
	if DirAccess.rename_absolute(path, kept) != OK:
		push_warning("[SafeFile] %s 를 보관하지 못함" % path)
		return ""
	return kept.get_file()


# 임시 파일부터 지운다. 거꾸로 하면 사이에 꺼졌을 때 지운 저장이 되살아난다.
static func remove(path: String) -> void:
	for target: String in [path + TMP_SUFFIX, path]:
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)
