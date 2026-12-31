extends RefCounted
# C16 천적: 가루다는 첫 차례가 지나면 차례를 시작할 때마다 나가 알 하나를 삼킨다(죽음이 아니라 퇴장 — 알의 단말마 없음).
# 힘과 독을 함께 얻고 그 차례 행동은 그대로 한다. role 이 "prey" 인 쪽은 표시만 한다.
const ID := "predator"
const PREY := "enemy.buddhist.naga_spawn"
const ALERT := Color(1, 0.75, 0.3)
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")


static func _state(bm: Object, me: int) -> Dictionary:
	var s: Dictionary = bm.mech_state(me, ID)
	s.merge({"turns": 0, "eaten": 0, "started": false})  # started = 이번 차례의 삼키기 판정이 끝났나
	return s


static func _is_prey(bm: Object, me: int) -> bool:
	return bm.mech_params(me, ID).get("role", "") == "prey"


static func _can_eat(bm: Object, me: int) -> bool:
	var status: Dictionary = bm._enemy_status[me]
	return (
			_state(bm, me).turns >= bm.mech_params(me, ID).n_wait
			and status.get("stun", 0) <= 0
			and status.get("enthrall", 0) <= 0
			and _find_prey(bm, me) >= 0
	)


# 살아 있는 먹이 가운데 가장 작은 번호. 없으면 -1.
static func _find_prey(bm: Object, me: int) -> int:
	var prey: String = bm.mech_params(me, ID).get("prey", PREY)
	for i in range(bm.get_enemy_count()):
		if i != me and bm.is_enemy_alive(i) and bm.get_enemy(i).enemy_name == prey:
			return i
	return -1


static func enemy_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	if _is_prey(bm, me):
		return
	var s := _state(bm, me)
	var p: Dictionary = bm.mech_params(me, ID)
	s.started = true
	if not _can_eat(bm, me):
		return
	var prey := _find_prey(bm, me)
	bm.mech_toast.emit(me, "mech.predator.toast", [], "status:strength")
	bm.mech_remove_enemy(prey, "eaten")
	bm._apply_status_to_enemy(me, "strength", p.amt_strength)
	bm.passive_buff_applied.emit(me, "strength", p.amt_strength)
	bm._apply_status_to_enemy(me, "poison", p.amt_poison)
	s.eaten += 1
	bm.mech_notify("")


# 다음 차례에 삼키고 바로 치므로, 얻을 힘을 의도 숫자에 미리 더한다. 삼킨 뒤에는 이미 상태의 힘에 들어 있다.
static func enemy_outgoing(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.preview and not _is_prey(bm, me) and not _state(bm, me).started and _can_eat(bm, me):
		ev.ctx.flat += int(bm.mech_params(me, ID).amt_strength)


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	if not _is_prey(bm, me):
		_state(bm, me).turns += 1
		_state(bm, me).started = false
		bm.mech_notify("enemy_%d" % me)


# 가루다나 알이 쓰러지면 서로의 칩이 달라진다.
static func enemy_death(bm: Object, _me: int, _ev: Dictionary) -> void:
	bm.mech_notify("")


static func readouts(bm: Object, me: int) -> Array:
	if _is_prey(bm, me):
		for i in range(bm.get_enemy_count()):
			if bm.is_enemy_alive(i) and bm.mech_has(i, ID) and not _is_prey(bm, i):
				var hunter: Dictionary = bm.mech_params(i, ID)
				return [{
					"icon": "intent:warning",
					"text": "",
					"tip_key": "mech.predator.tip_prey",
					"tip_args": [hunter.amt_strength, hunter.amt_poison],
				}]
		return []
	if _find_prey(bm, me) < 0:
		return []
	var p: Dictionary = bm.mech_params(me, ID)
	var chip := {
		"icon": "status:strength",
		"text": "+%d" % p.amt_strength,
		"tip_key": "mech.predator.tip",
		"tip_args": [p.amt_strength, p.amt_poison],
	}
	if _state(bm, me).turns >= p.n_wait:
		chip.color = ALERT
	return [chip]


static func describe(enemy: Resource, params: Dictionary) -> Dictionary:
	if params.get("role", "") == "prey":
		return {}
	var args: Array = [params.amt_strength, params.amt_poison]
	if not SmallNumbers.is_converted(enemy):
		args = args.map(SmallNumbers.CombatScale.amount)
	return {"name_key": "mech.predator.name", "desc_key": "mech.predator.desc", "desc_args": args}
