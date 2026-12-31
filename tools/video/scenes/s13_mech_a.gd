extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(6):
		return
	var t := "특별한 적"
	var yi := {"yi_sun_sin": [
		"버텨 내기",
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
	]}
	var na := {"napoleon": [
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
		"일기당천",
		"버텨 내기",
		"맞서는 일격",
	]}
	await d.title("적", "특별한 적", "하던 대로 싸우면 큰코다치는 적들")
	await d.cut(yi, ["egyptian.sphinx_cub"], "egyptian")
	d.intent(0, 2)
	await d.cap("*스핑크스*가 수수께끼로 금지 규칙을 내요. 지키면 스핑크스가 기절하고, 어기면 크게 맞아요.", t)
	await d.end_turn()
	await d.my_turn()
	await d.tip(0)
	await d.play("버텨 내기", null)
	await d.end_turn()
	await d.my_turn()
	await d.read(1.0)
	d.start_hp = {0: 5}
	await d.cut(na, ["egyptian.sand_wraith", "egyptian.sand_scout"], "egyptian")
	await d.cap("*모래 망령*은 다른 적의 다음 행동을 가려요. 먼저 잡으면 다시 보여요.", t)
	await d.tip(0)
	await d.play("맞서는 일격", 0, 2.4)
	await d.read(0.6)
	await d.cut(yi, ["greek.medusa"], "greek", 1)
	await d.cap("*메두사*를 때리면 몸이 굳어 가요. 방어 카드를 먼저 쓰면 메두사가 대신 굳어요.", t)
	await d.tip(0)
	await d.play("버텨 내기", null)
	await d.play("맞서는 일격", 0, 2.2)
	await d.read()
	await d.cut(yi, ["greek.charon"], "greek", 2)
	d.gm.add_gold(100)
	d.intent(0, 2)
	await d.cap("*카론*은 때릴 때마다 뱃삯으로 골드를 뺏어요. 빨리 잡으면 돌려받아요.", t)
	await d.tip(0)
	await d.play("버텨 내기", null)
	await d.play("버텨 내기", null)
	await d.end_turn()
	await d.my_turn()
	await d.read(1.0)
	await d.wait(0.6)
	d.finish()
