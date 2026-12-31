# autoload/run/event_pool.gd
# 신화와 막에 맞는 이벤트 목록. 전용 이벤트가 있는 신화는 막과 상관없이 그 목록을 쓴다.
extends RefCounted

const BY_ACT := [
	preload("res://resources/events/events_act1.gd"),
	preload("res://resources/events/events_act2.gd"),
	preload("res://resources/events/events_act3.gd"),
]
const BY_MYTHOLOGY := {
	"buddhist": preload("res://resources/events/events_buddhist.gd"),
	"daoist": preload("res://resources/events/events_daoist.gd"),
	"japanese": preload("res://resources/events/events_japanese.gd"),
}


static func build(myth: String, act: int) -> Array:
	if BY_MYTHOLOGY.has(myth):
		return BY_MYTHOLOGY[myth].build_pool()
	return BY_ACT[act - 1 if act in [2, 3] else 0].build_pool()


static func build_all() -> Array:
	var all: Array = []
	for source: GDScript in BY_ACT + BY_MYTHOLOGY.values():
		all.append_array(source.build_pool())
	return all


# 파티가 가득 차면 영웅을 주는 이벤트를 뺀다. 남는 것이 없으면 그대로 쓴다.
static func pick(myth: String, act: int, party_full: bool) -> Resource:
	var pool := build(myth, act)
	if party_full:
		var others := pool.filter(func(event: Resource) -> bool: return not _gives_hero(event))
		if not others.is_empty():
			pool = others
	return pool[randi() % pool.size()]


static func _gives_hero(event: Resource) -> bool:
	return event.choices.any(
		func(choice: Resource) -> bool: return choice.effect_type == choice.EffectType.ADD_HERO
	)
