extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(3): return
	await d.boss("buddhist.mahavairocana", 1, 2, "불교 1막. 빛으로 모두를 태우고, 궁지에 몰리면 영웅의 *힘과 방어도를 지웁니다*.", 1)
	await d.boss("daoist.eastern_king", 1, 2, "도교 1막. 신선들의 왕이 차근차근 *힘을 키웁니다*.", 1)
	await d.boss("japanese.raijin", 1, 2, "일본 1막. *천둥의 신*입니다.", 1)
	await d.boss("buddhist.guanyin", 2, 2, "불교 2막. 자비로운 얼굴 뒤에 *독과 약화*가 있습니다.", 1)
	await d.boss("daoist.xuanwu", 2, 2, "도교 2막. 북방의 신이 *단단한 방어*를 두릅니다.", 1)
	await d.wait(0.6)
	d.finish()
