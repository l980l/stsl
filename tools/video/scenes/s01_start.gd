extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(7):
		return
	d.pm.run_count = 1
	await d.go("res://scenes/main_menu/main_menu_scene.tscn")
	await d.title("게임 설명 영상", "Of Myth and Memory", "영웅을 모아 신화에 맞서는 덱빌딩 로그라이크", 3.5)
	await d.title_off()
	await d.say("*새 게임*을 누르면 시작이에요. 하던 게임이 있으면 맨 위에 *이어하기*가 보여요.", "시작하기", "bottom")
	d.cap_off()
	await d.press(d.button("새 게임"))
	await d.wait_for(d.in_scene.bind("chapter_select_scene.tscn"), "챕터 선택")
	await d.wait(0.4)
	await d.cap("챕터는 둘이고, *만나는 신화*가 서로 달라요. 챕터 1을 깨면 챕터 2가 열려요.", "챕터 선택", "bottom")
	var cards: Array = d.scene().find_children("*", "Button", true, false).filter(
			func(b: Button) -> bool: return b.size.x == 600
	)
	for b in cards:
		await d.hover(b)
		await d.wait(1.0)
	await d.read()
	d.cap_off()
	await d.press(cards[0])
	await d.wait_for(d.in_scene.bind("hero_select_scene.tscn"), "영웅 선택")
	await d.wait(0.4)
	await d.cap("함께 출발할 영웅을 골라요. 영웅은 *여섯 명*이고, 셋은 게임을 하다 보면 열려요.", "", Vector2(1490, 420), 400)
	for spot in [
		Vector2(618, 370),
		Vector2(951, 370),
		Vector2(1284, 370),
		Vector2(618, 745),
		Vector2(951, 745),
		Vector2(1284, 745),
	]:
		await d.move(spot)
		await d.wait(0.8)
	await d.read()
	d.cap_off()
	await d.press(d.button("아우스터리츠의 태양"))
	await d.wait_for(d.in_scene.bind("map_scene.tscn"), "지도")
	await d.wait(4.5)
	for i in 6:
		if d.scene().get("_story_overlay") == null:
			break
		await d.click(Vector2(960, 900))
		await d.wait(1.0)
	await d.wait(0.6)
	d.finish()
