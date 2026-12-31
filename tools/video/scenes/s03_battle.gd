extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(5):
		return
	var team := {
		"cleopatra": ["저주의 낙인", "독침", "버텨 내기", "맞서는 일격", "독의 향연", "버텨 내기"],
		"napoleon": ["버텨 내기", "맞서는 일격", "경기병 돌격", "정찰", "맞서는 일격", "버텨 내기", "일기당천"],
	}
	d.party(team)
	for r in ["war_drum", "ancient_shield"]:
		d.gm.add_relic(d.relic(r))
	await d.fight(team, ["greek.satyr", "greek.snake"])
	var s: Node = d.scene()
	var t := "전투 기본"
	await d.cap("왼쪽이 우리 팀, 오른쪽이 적이에요. 덱과 손패, 에너지는 *영웅마다 따로* 써요.", t)
	await d.read()
	await d.cap("왼쪽 위가 *행동 순서*예요. 빠를수록 먼저, 더 자주 움직여요.", t, Vector2(230, 150), 800)
	await d.hover(s.turn_queue.slots[1]["root"])
	await d.read()
	await d.cap("적의 머리 위에 *다음 행동*이 미리 보여요. 칼 옆 숫자가 받을 피해예요.", t)
	await d.hover(s._enemy_nodes[0]["intent_box"], Vector2(-10, 8))
	await d.read()
	await d.cap("카드 왼쪽 위 숫자가 *에너지* 비용이에요. 에너지는 턴마다 3까지 다시 차요.", t)
	await d.hover(s.energy)
	await d.read()
	await d.cap("카드는 끌어다 놓으면 돼요. 적 위로 가져가면 *예상 피해*부터 보여 줘요.", t)
	var first: bool = d.hero_now() == "cleopatra"
	await d.play("저주의 낙인" if first else "경기병 돌격", 0, 1.4, 0.7)
	await d.read()
	await d.cap("*걸린 효과*는 체력 막대 아래에 떠요. 마우스를 올리면 설명이 나와요.", t)
	for c in s._enemy_nodes[0]["status_box"].get_children().slice(0, 3):
		if is_instance_valid(c):
			await d.hover(c)
			await d.wait(1.1)
	await d.read()
	await d.cap("맞을 때는 체력보다 *방어도*가 먼저 깎여요.", t)
	await d.play("버텨 내기", null)
	await d.read()
	await d.cap("다 썼으면 *턴을 끝내요*. 이제 다음 순서가 움직여요.", t)
	await d.end_turn()
	await d.my_turn()
	await d.read()
	await d.cap("카드 더미를 누르면 *남은 카드와 쓴 카드*를 볼 수 있어요.", t)
	await d.press(s.deck_btn)
	await d.wait(2.6)
	d.hp(0, 6)  # 창에 가려진 동안
	d.cap_off()
	await d.wait(1.2)
	await d.key(KEY_ESCAPE)
	await d.wait(0.6)
	await d.cap("마지막 한 방은 *느린 화면*으로 나와요.", t)
	for i in 6:
		if not d.bm.is_battle_active or not d.bm.is_enemy_alive(0):
			break
		await d.my_turn()
		var hit := ""
		for n in ["맞서는 일격", "독침", "경기병 돌격", "독의 향연", "저주의 낙인"]:
			if d.hand_card(n) != null and d.dm.can_play(d.hand_card(n).get_meta("_card_res")):
				hit = n
				break
		if hit == "":
			await d.end_turn()
		else:
			await d.play(hit, 0, 1.6)
	await d.read(0.5)
	await d.wait(0.6)
	d.finish()
