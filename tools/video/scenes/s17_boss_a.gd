extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(1):
		return
	await d.title("적", "신화의 보스", "모두 열여덟. 몰아붙이면 모습도 공격도 달라져요")
	await d.boss("greek.hydra", 1, 1, "그리스 1막. 틈을 주면 *체력을 회복*하고, 몰리면 *머리가 더 돋아나요*.", 2)
	await d.boss("egyptian.sekhmet", 1, 1, "이집트 1막. 피에 굶주린 *전쟁의 여신*이에요.", 1)
	await d.boss("norse.fjorgynn", 1, 1, "북유럽 1막. 좀처럼 쓰러지지 않는 *대지의 여신*이에요.", 1)
	await d.boss("greek.hades", 2, 1, "그리스 2막. 우리 팀을 약하게 만든 다음 몰아치는 *저승의 왕*이에요.", 1)
	await d.wait(0.6)
	d.finish()
