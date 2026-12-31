# scenes/battle/battle_backdrop.gd
# 전투 배경: 막의 신화에 맞는 풍경과 무작위 시각·날씨, 새와 별똥별, 비와 눈.
extends RefCounted

const Layout := preload("res://scenes/battle/battle_layout.gd")
const _TUTORIAL_SEED := 7

var scenery := SceneBackground.new()
var weather := WeatherParticles.new()


func build(stage: Node2D) -> void:
	var rects := _character_rects(stage)
	if GameManager.tutorial_lesson_id != "":  # 튜토리얼은 언제나 같은 맑은 낮
		scenery.force_env(
				_mythology(), GameManager.current_act, _TUTORIAL_SEED, "day", "clear", rects)
	else:
		scenery.setup(_mythology(), GameManager.current_act, randi(), rects)
	stage.add_child(scenery)
	scenery.spawn_front(stage)  # 전경은 장면에 바로 넣어 캐릭터와 앞뒤가 자동으로 정렬된다
	var critters := SceneCritters.new()
	stage.add_child(critters)
	critters.setup(scenery.current_env)
	stage.add_child(weather)
	_apply_weather()


## 픽셀 그림과 옛 일러스트를 바꿀 때 다시 그린다.
func rebuild() -> void:
	scenery.rebuild()
	_apply_weather()


func _apply_weather() -> void:
	weather.setup(scenery.current_env.get("weather", "clear"))


# 전경 물건이 가리면 안 되는 캐릭터 자리. UI 는 언제나 전경 위라 넣지 않는다.
# 바닥이 칸보다 위인 물건은 캐릭터 뒤에 그려지므로 배경 쪽에서 스스로 통과시킨다.
func _character_rects(stage: Node2D) -> Array:
	var rects: Array = []
	for marker: String in [
		"HeroSlot1", "HeroSlot2", "HeroSlot3",
		"EnemySlot1", "EnemySlot2", "EnemySlot3", "EnemySlot4", "EnemySlot5", "EnemySlot6",
	]:
		var corner: Vector2 = (stage.get_node(marker) as Marker2D).position
		rects.append(Rect2(corner, Vector2(Layout.SLOT_W, Layout.SLOT_H)))
	return rects


# F6 으로 전투만 띄우면 막의 신화가 아직 정해지지 않았다.
func _mythology() -> String:
	var index: int = GameManager.current_act - 1
	var pool: Array = GameManager.act_mythologies
	return pool[index] if index >= 0 and index < pool.size() else "greek"
