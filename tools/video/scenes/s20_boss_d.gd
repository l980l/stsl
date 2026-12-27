extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(4): return
	await d.boss("japanese.shuten_doji", 2, 2, "일본 2막. *술*이라면 사족을 못 쓰는 오니 두목이에요.", 1)
	await d.boss("buddhist.acalanatha", 3, 2, "불교 3막. *체력이 가장 낮은 영웅*부터 노려요.", 1)
	await d.boss("daoist.jade_emperor", 3, 2, "도교 3막. *약점이 턴마다 바뀌어요*. 약점에 맞는 카드로 때리세요.", 1)
	await d.boss("japanese.yamata_no_orochi", 3, 2, "일본 3막. 일본 신화의 끝을 지키는 *머리 여덟 달린 뱀*이에요.", 2)
	await d.wait(0.6)
	d.finish()
