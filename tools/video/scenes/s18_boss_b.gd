extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(2): return
	await d.boss("egyptian.osiris", 2, 1, "이집트 2막. 처음 쓰러뜨리면 칭기즈 칸이 *해금*됩니다.", 1)
	await d.boss("norse.surtr", 2, 1, "북유럽 2막. *불의 거인*이 전장을 태웁니다.", 1)
	await d.boss("greek.kronos", 3, 1, "그리스 3막. 신들의 아버지였던 *거신*입니다.", 1)
	await d.boss("egyptian.ra_horakhty", 3, 1, "이집트 3막. *태양신*이 영웅에게 약점을 새깁니다.", 1)
	await d.boss("norse.jormungandr", 3, 1, "북유럽 3막. *똬리를 틀면* 피해가 절반만 들어갑니다. 태세가 바뀌면 거세게 때립니다.", 1)
	await d.wait(0.6)
	d.finish()
