extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(20):
		return
	for c in CardCatalog.get_all_cards():
		d.pm.discover_card(c.owner_id + "|" + c.card_name)
	var t := "여정의 끝"
	d.party(
			{"napoleon": ["맞서는 일격", "버텨 내기"], "yi_sun_sin": ["버텨 내기"], "cleopatra": ["독침"]},
			1,
			3,
			"norse"
	)
	for r in ["war_drum", "burning_blood", "ancient_shield", "idun_apple", "mjolnir_shard"]:
		d.gm.add_relic(d.relic(r))
	d.gm.current_floor = 14
	d.gm.gold = 312
	d.gm.battles_completed = 24
	d.gm.enemies_killed_this_run = 51
	d.gm.run_won = true
	await d.go("res://scenes/chapter_clear/chapter_clear_scene.tscn")
	await d.cap("3막 보스를 쓰러뜨리면 챕터 클리어! 챕터 1을 깨면 *챕터 2와 오를레앙의 성녀*가 열려요.", t, "bottom")
	await d.wait(1.0)
	d.pm.mark_chapter_cleared(1)
	d.pm.check_unlock_conditions()
	await d.read(1.2)
	d.gm.run_won = false
	d.gm.current_act = 2
	d.gm.current_floor = 8
	d.gm.last_battle_enemies.assign(["enemy.norse.valkyrie", "enemy.norse.einherjar_ghost"])
	d.cap_off()
	await d.go("res://scenes/game_over/game_over_scene.tscn")
	await d.cap("모두 쓰러지면 처음부터 다시 시작해요. *해금한 영웅과 도감*은 그대로 남아요.", t, "bottom")
	await d.read(0.6)
	d.cap_off()
	d.party({"napoleon": ["맞서는 일격", "버텨 내기"]})
	d.gm.practice_run = false
	root.get_node("SaveManager").save()
	await d.go("res://scenes/main_menu/main_menu_scene.tscn")
	await d.cap("진행 상황은 알아서 저장돼요. 나갔다 와도 *이어하기*를 누르면 돼요.", t, "bottom")
	await d.hover(d.button("이어하기"))
	await d.read()
	d.cap_off()
	await d.title("Of Myth and Memory", "나만의 팀으로 신화에 맞서세요", "지금 플레이테스트 중", 4.5)
	await d.wait(0.6)
	d.finish()
