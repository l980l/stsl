extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(2):
		return
	await d.boss("egyptian.osiris", 2, 1, "이집트 2막. 처음 쓰러뜨리면 *초원의 정복자*가 열려요.", 1)
	await d.boss("norse.surtr", 2, 1, "북유럽 2막. 불타는 검을 든 *거인*이에요.", 1)
	await d.boss("greek.kronos", 3, 1, "그리스 3막. 제우스의 아버지, *티탄의 왕*이에요.", 1)
	await d.boss("egyptian.ra_horakhty", 3, 1, "이집트 3막. 영웅에게 약점을 걸고 그 약점을 노리는 *태양신*이에요.", 1)
	await d.boss("norse.jormungandr", 3, 1, "북유럽 3막. *똬리*를 틀면 피해가 절반만 들어가요. 풀리면 훨씬 세게 때려요.", 1)
	await d.wait(0.6)
	d.finish()
