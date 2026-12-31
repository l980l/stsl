extends RefCounted
# 머리 재생: 히드라의 차례가 돌아올 때까지 최대 체력의 pct_threshold % 를 깎지 못하면 pct_heal % 회복(전투당 n_max 번).
# 페이즈를 넘을 때마다 다음 차례 시작에 히드라의 머리를 n_heads 마리 부른다.
const ID := "hydra_regrow"
const EliteCounters = preload("res://resources/enemies/elite_counters.gd")
const SmallNumbers = preload("res://resources/balance/enemy_small_numbers.gd")
const HEADS := "res://resources/enemies/greek/greek_normals.gd"


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	# dealt = 지난 판정 뒤에 받은 피해. 기반의 라운드 기록은 자기 차례가 끝날 때 비워져,
	# 차례 시작 판정 바로 뒤에 도는 독 피해가 통째로 빠진다. 그래서 여기서 따로 센다.
	bm.mech_state(me, ID).merge({"turns": 0, "n_done": 0, "phase_seen": 0, "dealt": 0}, true)


static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.target != me:
		return
	bm.mech_state(me, ID)["dealt"] += ev.hp_lost
	bm.mech_notify("enemy_%d" % me)


static func enemy_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	var state: Dictionary = bm.mech_state(me, ID)
	var params: Dictionary = bm.mech_params(me, ID)
	var max_hp: int = bm.get_enemy(me).max_hp
	state["turns"] += 1
	var dealt: int = state["dealt"]
	state["dealt"] = 0
	if (
			state["turns"] > 1
			and dealt < _share(max_hp, params["pct_threshold"])
			and state["n_done"] < params["n_max"]
			and bm._enemy_hp[me] < max_hp
	):
		# heal_ally 는 회복한 뒤의 체력을 피해 숫자로 띄우므로 쓰지 않는다. 체력 막대는 아래 mech_notify 가 다시 그린다.
		var heal: int = mini(_share(max_hp, params["pct_heal"]), max_hp - bm._enemy_hp[me])
		bm._enemy_hp[me] += heal
		state["n_done"] += 1
		bm.mech_toast.emit(me, "mech.hydra_regrow.toast_heal", [heal], "intent:heal")
	while state["phase_seen"] < bm._enemy_phase[me]:
		state["phase_seen"] += 1
		for _i in range(params["n_heads"]):
			var head: Resource = load(HEADS).call("hydra_head", bm.get_enemy(me).character_scene)
			EliteCounters.fit_summon(bm.get_enemy(me), head)
			if bm.mech_spawn(head) >= 0:
				bm.mech_toast.emit(me, "mech.hydra_regrow.toast_head", [], "intent:summon")
	bm.mech_notify("enemy_%d" % me)


static func readouts(bm: Object, me: int) -> Array:
	var state: Dictionary = bm.mech_state(me, ID)
	var params: Dictionary = bm.mech_params(me, ID)
	if state["n_done"] >= params["n_max"]:
		return []
	var max_hp: int = bm.get_enemy(me).max_hp
	var goal := _share(max_hp, params["pct_threshold"])
	return [{"icon": "intent:heal", "text": "%d/%d" % [
		state["dealt"],
		goal,
	], "tip_key": "mech.hydra_regrow.tip",
		"tip_args": [goal, _share(max_hp, params["pct_heal"]), params["n_max"] - state["n_done"]],
		# 첫 차례에는 판정이 없으니 회색으로 미리 알리기만 한다.
		"color": Color(0.6, 0.6, 0.6)
				if state["turns"] == 0 or state["dealt"] >= goal
				else Color(0.5, 1.0, 0.6)}]


static func describe(enemy: Resource, params: Dictionary) -> Dictionary:
	var max_hp: int = (
			enemy.max_hp
			if SmallNumbers.is_converted(enemy)
			else SmallNumbers.CombatScale.amount(enemy.max_hp)
	)
	return {"name_key": "mech.hydra_regrow.name", "desc_key": "mech.hydra_regrow.desc",
		"desc_args": [_share(
				max_hp, params["pct_threshold"]
		), _share(max_hp, params["pct_heal"]), params["n_max"],
			roundi(enemy.phase_thresholds[0] * 100), roundi(enemy.phase_thresholds[1] * 100)]}


static func _share(max_hp: int, pct: int) -> int:
	return ceili(max_hp * pct / 100.0)
