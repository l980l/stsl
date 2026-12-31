extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(3):
		return
	await d.boss("buddhist.mahavairocana", 1, 2, "불교 1막. 몰리면 우리가 쌓은 *힘과 방어도를 지워 버려요*.", 1)
	await d.boss("daoist.eastern_king", 1, 2, "도교 1막. 싸울수록 *세지는* 신선들의 왕이에요.", 1)
	await d.boss("japanese.raijin", 1, 2, "일본 1막. 북을 울려 벼락을 내리는 *천둥의 신*이에요.", 1)
	await d.boss("buddhist.guanyin", 2, 2, "불교 2막. 자비로운 얼굴로 *독과 약화*를 걸어요.", 1)
	await d.boss("daoist.xuanwu", 2, 2, "도교 2막. *두꺼운 방어도*로 버티는 북방의 신이에요.", 1)
	await d.wait(0.6)
	d.finish()
