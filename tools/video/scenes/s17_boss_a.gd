extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(1): return
	await d.title("적", "신화의 보스", "막마다 한 명, 모두 열여덟입니다. 체력이 줄면 모습과 공격이 바뀝니다")
	await d.boss("greek.hydra", 1, 1, "그리스 1막. 틈을 주면 *머리가 다시 자랍니다*. 쉬지 않고 몰아쳐야 합니다.", 2)
	await d.boss("egyptian.sekhmet", 1, 1, "이집트 1막. 피에 굶주린 *전쟁의 여신*입니다.", 1)
	await d.boss("norse.fjorgynn", 1, 1, "북유럽 1막. *대지의 여신*이 단단한 방어로 버팁니다.", 1)
	await d.boss("greek.hades", 2, 1, "그리스 2막. *저승의 왕*은 약화를 걸고 거세게 때립니다.", 1)
	await d.wait(0.6)
	d.finish()
