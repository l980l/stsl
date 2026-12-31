extends RefCounted
# 카드 한 장을 해결하는 동안 효과 처리 함수들이 함께 보는 값.

var card: Resource
var owner_id: String
var target: int  # 노린 적 번호 (-1 = 없음)
var ally_id: String  # 고른 아군 ("" = 고르지 않음)
var hit_bonus: int = 0  # 첫 피해 효과의 첫 타에만 더하는 피해. 그 효과가 끝나면 0
var picks: Array = []  # 무작위 연타가 맞힐 적 번호 (연출이 뜨기 전에 정해 둔 것)


func _init(played: Resource, target_enemy_index: int, target_hero_id: String) -> void:
	card = played
	owner_id = played.owner_id
	target = target_enemy_index
	ally_id = target_hero_id


func ally_or_owner() -> String:
	return ally_id if ally_id != "" else owner_id


func has_target(bm: Object) -> bool:
	return target >= 0 and target < bm._enemies.size()


# 효과를 시작할 때 정해지는 대상: ALL 이면 그 순간 살아 있는 적 모두
func enemies_hit(bm: Object, effect: Resource) -> Array:
	if effect.target == "ALL":
		return range(bm._enemies.size()).filter(
				func(i: int) -> bool: return bm._enemy_alive[i]
		)
	return [target] if has_target(bm) else []


# 대상마다 차례로 부른다. ALL 이면 앞의 처리로 쓰러진 적은 건너뛴다.
func each_enemy(bm: Object, effect: Resource, act: Callable) -> void:
	if effect.target == "ALL":
		for i: int in range(bm._enemies.size()):
			if bm._enemy_alive[i]:
				act.call(i)
	elif has_target(bm):
		act.call(target)
