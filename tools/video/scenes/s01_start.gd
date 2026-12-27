extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(7): return
	d.pm.run_count = 1
	await d.go("res://scenes/main_menu/main_menu_scene.tscn")
	await d.title("게임 설명 영상", "Of Myth and Memory", "역사 속 영웅들의 팀으로 신화의 괴물과 싸우는 덱빌딩 로그라이크", 3.5)
	await d.title_off()
	await d.say("메인 메뉴에서 새 게임, 도감, 튜토리얼, 크레딧을 고릅니다. 하던 판이 있으면 *이어하기*가 맨 위에 나옵니다.", "시작하기", Vector2(130, 640), 760)
	d.cap_off()
	await d.press(d.button("새 게임"))
	await d.wait_for(d.in_scene.bind("chapter_select_scene.tscn"), "챕터 선택")
	await d.wait(0.4)
	await d.cap("챕터는 두 개입니다. 챕터마다 *다른 신화 세 곳*을 지나갑니다. 챕터 2는 챕터 1을 끝내면 열립니다.", "챕터 선택", "bottom")
	var cards: Array = d.scene().find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.size.x == 600)
	for b in cards:
		await d.hover(b)
		await d.wait(1.0)
	await d.read()
	d.cap_off()
	await d.press(cards[0])
	await d.wait_for(d.in_scene.bind("hero_select_scene.tscn"), "영웅 선택")
	await d.wait(0.4)
	await d.cap("함께 떠날 첫 영웅을 고릅니다. 영웅은 모두 *여섯 명*이고, 세 명은 조건을 채우면 열립니다.", "", Vector2(1490, 420), 400)
	for spot in [Vector2(618, 370), Vector2(951, 370), Vector2(1284, 370), Vector2(618, 745), Vector2(951, 745), Vector2(1284, 745)]:
		await d.move(spot)
		await d.wait(0.8)
	await d.read()
	d.cap_off()
	await d.press(d.button("아우스터리츠의 태양"))
	await d.wait_for(d.in_scene.bind("map_scene.tscn"), "지도")
	await d.wait(4.5)
	for i in 6:
		if d.scene().get("_story_overlay") == null: break
		await d.click(Vector2(960, 900))
		await d.wait(1.0)
	await d.wait(0.6)
	d.finish()
