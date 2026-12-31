extends RefCounted
# C1 충전 끊기 — 충전 중인 적에게 그 적의 다음 차례 전까지 체력 피해를 문턱만큼 주면 충전이 끊기고 기절한다.
# CHARGE_UP 을 가진 적에게 저절로 붙는다. 적마다 바꾸기: {"id": "charge_break", "pct_break": 30, "pct_step": 50,
# "n_stun": 1}
# 상태: dmg = 이번 라운드에 준 체력 피해, breaks = 끊긴 횟수, acting = 자기 충전·강타를 실행하는 중
const EnemyRes := preload("res://resources/enemy_resource.gd")
const IntentRes := preload("res://resources/intent_resource.gd")
const ID := "charge_break"
const PCT_BREAK_NORMAL := 40
const PCT_BREAK_ELITE := 20
const PCT_BREAK_BOSS := 20
const PCT_STEP := 50  # 끊길 때마다 문턱이 처음 문턱의 몇 % 씩 오르나
const N_STUN := 1


# 문턱 = 최대 체력의 몇 %. 적에 적힌 값이 등급 기본값보다 먼저다.
static func pct_break(enemy: Resource, params: Dictionary) -> int:
	var base: int = PCT_BREAK_NORMAL
	match enemy.grade:
		EnemyRes.Grade.ELITE:
			base = PCT_BREAK_ELITE
		EnemyRes.Grade.BOSS:
			base = PCT_BREAK_BOSS
	return int(params.get("pct_break", base))


static func threshold(bm: Object, me: int) -> int:
	var enemy: Resource = bm._enemies[me]
	var params: Dictionary = bm.mech_params(me, ID)
	var growth: int = 100 + int(params.get("pct_step", PCT_STEP)) * int(
			bm.mech_state(me, ID).get("breaks", 0)
	)
	return maxi(1, ceili(enemy.max_hp * pct_break(enemy, params) * growth / 10000.0))


# 지금 의도가 충전인가. charge_remaining 은 반함·페이즈 전환 뒤에 낡은 값이 남을 수 있어 보지 않는다.
static func is_charging(bm: Object, me: int) -> bool:
	var pattern: Array = bm._get_active_pattern(me)
	if pattern.is_empty():
		return false
	var intent: Resource = pattern[bm._enemy_intent_index[me]]
	return intent != null and intent.action_type == IntentRes.ActionType.CHARGE_UP


static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if (
			ev.target != me
			or ev.amount <= 0
			or ev.hp_left <= 0
			or s.get("acting", false)
			or not is_charging(bm, me)
	):
		return
	s["dmg"] = int(s.get("dmg", 0)) + int(ev.amount)
	if (
			s["dmg"] >= threshold(bm, me)
			and bm.mech_break_charge(me, int(bm.mech_params(me, ID).get("n_stun", N_STUN)))
	):
		s["breaks"] = int(s.get("breaks", 0)) + 1
		s["dmg"] = 0
		bm.mech_toast.emit(me, "mech.charge_break.toast", [], "intent:stun")
	bm.mech_notify("enemy_%d" % me)


# 충전·강타가 나가는 동안 돌아온 피해(반사·반격)는 세지 않는다. 강타가 나간 뒤에 끊기는 것을 막는다.
static func before_intent(bm: Object, me: int, ev: Dictionary) -> bool:
	if ev.intent.action_type == IntentRes.ActionType.CHARGE_UP:
		bm.mech_state(me, ID)["acting"] = true
	return false


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	s["dmg"] = 0
	s["acting"] = false
	bm.mech_notify("enemy_%d" % me)


static func readouts(bm: Object, me: int) -> Array:
	if not is_charging(bm, me):
		return []
	var dealt: int = int(bm.mech_state(me, ID).get("dmg", 0))
	var need: int = threshold(bm, me)
	return [{"icon": "intent:charge_up", "text": "%d/%d" % [
		dealt,
		need,
	], "tip_key": "mech.charge_break.tip",
		"tip_args": [need - dealt, need], "color": Color(1.0, 0.65, 0.2)}]


static func describe(enemy: Resource, params: Dictionary) -> Dictionary:
	return {"name_key": "mech.charge_break.name", "desc_key": "mech.charge_break.desc",
		"desc_args": [pct_break(enemy, params), int(params.get("pct_step", PCT_STEP))]}
