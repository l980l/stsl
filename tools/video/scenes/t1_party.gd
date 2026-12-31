extends SceneTree
# 데모 영상용 장면. IN 표시와 카드를 놓는 순간(DROP)에 맞춰 잘라 쓴다(edit.py). 글은 편집에서 얹는다.
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	d.mark("IN " + name)


func full() -> void:
	for h in d.tm.heroes:
		d.hero_hp(h.hero_id, 100)


## 그 영웅의 차례에 카드 한 장을 내고 넘긴다
func act(
		id: String, name: String, to: Variant, settle: float, card: String, pass_turn: bool = true
) -> void:
	await d.my_turn(id)
	await d.wait(0.4)
	shot(name)
	await d.play(card, to, settle)
	if pass_turn:
		await d.end_turn()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(21):
		return
	d.captions = false
	d.clean = true
	d.show_cursor(false)
	root.get_node("GameSettings").hero_zoom_enabled = false  # 셋과 적이 한 화면에 보이게
	d.quiet = true
	# 셋이 차례로 한 수씩
	await d.cut(
			{
				"cleopatra": ["파라오의 역병", "버텨 내기", "독침", "맞서는 일격"],
				"napoleon": ["보로디노 포격", "버텨 내기", "맞서는 일격", "버텨 내기"],
				"yi_sun_sin": ["철갑 충각", "버텨 내기", "맞서는 일격", "버텨 내기"],
			},
			["greek.satyr", "greek.minotaur", "greek.lamia"],
			"greek"
	)
	full()
	d.bm._hero_status.get_or_add("napoleon", {})["morale"] = 6
	for i in 3:
		d.hp(i, d.bm.get_enemy(i).max_hp)
		d.bm._enemy_status[i]["poison_dmg"] = 6
		d.bm._enemy_status[i]["poison_dur"] = 3
		d.scene().panels.update_enemy(i)
	shot("lineup")
	await d.wait(2.5)
	await act("cleopatra", "cleopatra", null, 2.4, "파라오의 역병")
	await act("napoleon", "napoleon", 1, 2.4, "보로디노 포격")
	await d.my_turn("yi_sun_sin")
	d.bm._hero_block["yi_sun_sin"] = 40
	d.scene().panels.update_hero("yi_sun_sin")
	await act("yi_sun_sin", "yi", null, 2.8, "철갑 충각", false)
	# 다른 셋
	await d.cut(
			{
				"musashi": ["마지막 결투", "이도 베기", "선풍참", "버텨 내기"],
				"genghis_khan": ["토큰 일제 사격", "기마 돌격", "측면 우회", "버텨 내기"],
				"joan_of_arc": ["성녀의 화염", "신성 강타", "버텨 내기", "신성 화살"],
			},
			["norse.jotun_soldier", "norse.frost_giant", "norse.berserker"],
			"norse"
	)
	full()
	d.hp(0, 30)
	d.bm._hero_status.get_or_add("genghis_khan", {})["tokens"] = 5
	d.scene().panels.update_hero("genghis_khan")
	await act("musashi", "musashi", 0, 2.6, "마지막 결투")
	await act("genghis_khan", "genghis", null, 3.0, "토큰 일제 사격")
	await act("joan_of_arc", "joan", null, 2.4, "성녀의 화염", false)
	d.finish()
