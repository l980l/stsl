extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(5): return
	var team := {"cleopatra": ["저주의 낙인", "독침", "디펜드", "스트라이크", "독의 향연", "디펜드"], "napoleon": ["디펜드", "스트라이크", "경기병 돌격", "정찰", "스트라이크", "디펜드", "일기당천"]}
	d.party(team)
	for r in ["war_drum", "ancient_shield"]: d.gm.add_relic(d.relic(r))
	await d.fight(team, ["greek.satyr", "greek.snake"])
	var s: Node = d.scene()
	var t := "전투 기본"
	await d.cap("왼쪽이 우리 팀, 오른쪽이 적입니다. *영웅마다 덱과 손패, 에너지가 따로* 있습니다.", t)
	await d.read()
	await d.cap("왼쪽 위는 *차례 순서*입니다. 속도가 빠를수록 먼저, 더 자주 움직입니다.", t, Vector2(230, 150), 800)
	await d.hover(s._turn_queue_slots[1]["root"])
	await d.read()
	await d.cap("적 머리 위의 그림은 *다음 행동 예고*입니다. 칼과 숫자는 그만큼 때린다는 뜻입니다.", t)
	await d.hover(s._enemy_nodes[0]["intent_box"], Vector2(-10, 8))
	await d.read()
	await d.cap("카드를 쓰면 왼쪽 위 숫자만큼 *에너지*가 듭니다. 차례마다 3이 다시 찹니다.", t)
	await d.hover(s._energy_hbox)
	await d.read()
	await d.cap("카드를 적에게 끌어다 놓습니다. 적에게 가져가면 *예상 피해*를 미리 보여 줍니다.", t)
	var first: bool = d.hero_now() == "cleopatra"
	await d.play("저주의 낙인" if first else "경기병 돌격", 0, 1.4, 0.7)
	await d.read()
	await d.cap("체력 막대 아래에 *상태*가 붙습니다. 그림에 마우스를 올리면 설명이 나옵니다.", t)
	for c in s._enemy_nodes[0]["status_box"].get_children().slice(0, 3):
		if is_instance_valid(c):
			await d.hover(c)
			await d.wait(1.1)
	await d.read()
	await d.cap("*방어도*는 받을 피해를 먼저 막아 줍니다.", t)
	await d.play("디펜드", null)
	await d.read()
	await d.cap("할 일을 마치면 *차례 넘기기*를 누릅니다. 다음 영웅이나 적이 움직입니다.", t)
	await d.end_turn()
	await d.my_turn()
	await d.read()
	await d.cap("카드 뭉치를 누르면 *현재 덱, 사용한 덱, 이용불가 카드*를 볼 수 있습니다.", t)
	await d.press(s._deck_btn)
	await d.wait(2.6)
	d.cap_off()
	await d.wait(1.2)
	await d.key(KEY_ESCAPE)
	await d.wait(0.6)
	d.hp(0, 6)
	await d.cap("마지막 일격에는 *처치 카메라*가 따라붙습니다.", t)
	for i in 6:
		if not d.bm.is_battle_active or not d.bm.is_enemy_alive(0): break
		await d.my_turn()
		var hit := ""
		for n in ["스트라이크", "독침", "경기병 돌격", "독의 향연", "저주의 낙인"]:
			if d.hand_card(n) != null and d.dm.can_play(d.hand_card(n).get_meta("_card_res")):
				hit = n
				break
		if hit == "": await d.end_turn()
		else: await d.play(hit, 0, 1.6)
	await d.read(0.5)
	await d.wait(0.6)
	d.finish()
