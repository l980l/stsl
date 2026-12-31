extends RefCounted
# C19 가샤도쿠로의 분열: 체력이 pct_split% 이하가 되면 무너지기 시작하고, 다음 자기 행동 때 남은 체력을 반씩 가진
# 뼈 무더기 둘로 갈라진다(본체는 죽음이 아니라 퇴장). 그 전에 쓰러뜨리면 갈라지지 않는다. role "pile" 은 무더기.
const ID := "bone_split"
const ALERT := Color(1, 0.75, 0.3)
const EnemyRes := preload("res://resources/enemy_resource.gd")
const IntentRes := preload("res://resources/intent_resource.gd")


static func _state(bm: Object, me: int) -> Dictionary:
	var s: Dictionary = bm.mech_state(me, ID)
	s.merge({"splitting": false, "done": false})
	return s


static func _is_pile(bm: Object, me: int) -> bool:
	return bm.mech_params(me, ID).get("role", "") == "pile"


static func _crumbling(bm: Object, me: int) -> bool:
	var s := _state(bm, me)
	return s.splitting and not s.done


# 지금 갈라지면 무더기 하나가 갖는 체력.
static func _half(bm: Object, me: int) -> int:
	return maxi(1, ceili(bm._enemy_hp[me] / 2.0))


static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.target != me or _is_pile(bm, me):
		return
	var s := _state(bm, me)
	if s.done or ev.hp_left <= 0:
		return
	if not s.splitting:
		if ev.hp_left * 100 > bm.get_enemy(me).max_hp * bm.mech_params(me, ID).pct_split:
			return
		s.splitting = true
		bm.mech_toast.emit(me, "mech.bone_split.toast_crack", [], "intent:summon")
	bm.mech_notify("enemy_%d" % me)  # 무너지는 동안에는 깎일 때마다 무더기 체력이 달라진다


static func before_intent(bm: Object, me: int, _ev: Dictionary) -> bool:
	if not _crumbling(bm, me):
		return false
	_state(bm, me).done = true
	var left: int = bm._enemy_hp[me]
	var half := _half(bm, me)
	# 무더기를 먼저 들이고 본체를 뺀다 — 거꾸로 하면 마지막 적이 떠난 것으로 보고 이긴다.
	var first: int = bm.mech_spawn(_pile(bm, me, half))
	if first < 0:  # 자리가 없다: 갈라지지 않고 평소대로 행동한다
		bm.mech_notify("enemy_%d" % me)
		return false
	if bm.mech_spawn(_pile(bm, me, half)) < 0:  # 자리가 하나뿐: 남은 체력을 혼자 다 갖는다
		bm.get_enemy(first).max_hp = left
		bm._enemy_hp[first] = left
		bm.mech_notify("enemy_%d" % first)
	bm.mech_toast.emit(me, "mech.bone_split.toast_split", [], "intent:summon")
	bm.mech_remove_enemy(me, "split")
	return true


# 소환 전용 적. 체력과 공격은 전투 수치로 받아 옛 단위로 되돌려 넣는다(mech_spawn 이 다시 나눈다).
@warning_ignore("integer_division")
static func _pile(bm: Object, me: int, hp: int) -> Resource:
	var body: Resource = bm.get_enemy(me)
	var strike := IntentRes.new()
	strike.action_type = IntentRes.ActionType.ATTACK
	strike.value = maxi(
			1, ceili(_single_attack(body) * bm.mech_params(me, ID).pct_pile_atk / 100.0)
	) * 10 / bm.combat_literal(10)
	strike.target = IntentRes.TargetType.RANDOM
	strike.damage_type = "blunt"
	var e := EnemyRes.new()
	e.enemy_name = "enemy.japanese.bone_pile"
	e.art_id = "enemy.japanese.gashadokuro"
	e.character_scene = body.character_scene
	e.mythology = body.mythology
	e.signatures_enabled = false
	e.grade = body.grade
	e.speed = body.speed
	e.max_hp = hp * 10 / bm.combat_literal(10)
	e.intent_pattern = [strike]
	e.mechanics = [{"id": ID, "role": "pile"}]
	return e


# 본체 패턴의 첫 단일 공격 값(막 배율이 이미 곱해져 있다).
static func _single_attack(body: Resource) -> int:
	for intent: Resource in body.intent_pattern:
		if (
				intent.action_type == IntentRes.ActionType.ATTACK
				and intent.target != IntentRes.TargetType.ALL
		):
			return intent.value
	return 0


# 갈라질 차례의 의도 숫자는 0 이다.
static func enemy_outgoing(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.preview and _crumbling(bm, me):
		ev.ctx.mitigation.append(0.0)


@warning_ignore("integer_division")
static func readouts(bm: Object, me: int) -> Array:
	if _is_pile(bm, me):
		return [{
			"icon": "intent:dead",
			"text": "",
			"tip_key": "mech.bone_split.tip_pile",
			"gray": 0.35,
		}]
	if _crumbling(bm, me):
		var half := _half(bm, me)
		return [{
			"icon": "intent:summon",
			"text": "%d×2" % half,
			"tip_key": "mech.bone_split.tip_split",
			"tip_args": [half],
			"color": ALERT,
		}]
	if _state(bm, me).done:  # 자리가 없어 갈라지지 못했다
		return []
	var pct: int = bm.mech_params(me, ID).pct_split
	return [{
		"icon": "intent:summon",
		"text": str(bm.get_enemy(me).max_hp * pct / 100),
		"tip_key": "mech.bone_split.tip",
		"tip_args": [pct],
	}]


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if ev.index != me or not _crumbling(bm, me):
		return {}
	var half := _half(bm, me)
	return {
		"icon": "intent:summon",
		"number": half,
		"label_key": "mech.bone_split.intent",
		"tip_key": "mech.bone_split.intent_tip",
		"tip_args": [half],
	}


static func describe(_enemy: Resource, params: Dictionary) -> Dictionary:
	if params.get("role", "") == "pile":
		return {}
	return {
		"name_key": "mech.bone_split.name",
		"desc_key": "mech.bone_split.desc",
		"desc_args": [params.pct_split],
	}
