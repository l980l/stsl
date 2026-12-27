extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(4): return
	await d.boss("japanese.shuten_doji", 2, 2, "일본 2막. *술을 좋아하는 오니*의 우두머리입니다.", 1)
	await d.boss("buddhist.acalanatha", 3, 2, "불교 3막. *분노한 명왕*이 체력이 가장 낮은 영웅을 노립니다.", 1)
	await d.boss("daoist.jade_emperor", 3, 2, "도교 3막. *약점이 차례마다 바뀝니다*. 무엇으로 때릴지 골라야 합니다.", 1)
	await d.boss("japanese.yamata_no_orochi", 3, 2, "일본 3막. *머리 여덟 달린 뱀*이 마지막에 기다립니다.", 2)
	await d.wait(0.6)
	d.finish()
