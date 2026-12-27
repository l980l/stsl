extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(5): return
	var t := "영웅 · 이순신"
	var team := {"yi_sun_sin": ["디펜드", "거북선 방패", "연속 방어", "스트라이크", "디펜드", "철갑 충각", "스트라이크", "거북선 방패", "거북선 돌격", "반격", "디펜드", "수군 소집"]}
	d.party(team, 1, 1, "japanese")

	await d.title("불패의 통제사", "이순신", "방어를 쌓아 두었다가 공격으로 바꿉니다")
	d.fight(team, ["japanese.ushi_oni"])
	await d.wait(0.2)
	await d.wait_for(func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투")
	await d.title_off()
	await d.my_turn()

	await d.battle({"yi_sun_sin": [
		["방어도를 높이 쌓습니다. 이순신에게는 *방어가 곧 무기*입니다.", ["디펜드", null], ["거북선 방패", "yi_sun_sin"], ["연속 방어", null]],
		["*철갑 충각*은 지금 가진 방어도만큼 모든 적을 들이받습니다.", ["디펜드", null], func() -> void: d.open_guard(), ["철갑 충각", null, 1.8]],
		["방어도를 소비해 더 세게 치는 *거북선 돌격*도 있습니다.", ["디펜드", null], func() -> void: d.open_guard(), ["거북선 돌격", 0, 1.8]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
