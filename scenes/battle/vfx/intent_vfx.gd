# scenes/battle/vfx/intent_vfx.gd
# 적 의도의 연출. 이펙트가 닿는 순간(screen_effect)에 맞춰 BattleManager 가 효과를 적용한다.
extends Node

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const Catalog := preload("res://scenes/battle/vfx/effect_catalog.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const IntentRes := preload("res://resources/intent_resource.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const MotionPick := preload("res://characters/motion_pick.gd")
const UnitMotion := preload("res://scenes/battle/vfx/unit_motion.gd")
# 자기 몸에만 뜨는 행동. 나머지는 _play 가 하나씩 다룬다.
const _SELF_EFFECTS := {
	IntentRes.ActionType.CHARGE_UP: "charge_up",
	IntentRes.ActionType.SUMMON: "summon_circle",
	IntentRes.ActionType.FORM_SWITCH: "form_change",
	IntentRes.ActionType.SACRIFICE: "sacrifice",
	IntentRes.ActionType.COUNTER_PREPARE: "counter_prepare",
	IntentRes.ActionType.PREPARE: "prepare",
	IntentRes.ActionType.WARD: "ward",
}
const _STEAL_STATUSES := ["", "weak", "remove_card"]

var _board: BattleBoard
var _effects: EffectSpawner


func _init(board: BattleBoard, effects: EffectSpawner) -> void:
	_board = board
	_effects = effects


func on_intent_charge(enemy_index: int, intent: Resource, target_hero_id: String) -> void:
	var caster := _board.enemy_char(enemy_index)
	if caster == null:
		return
	var act := Act.new()
	act.intent = intent
	act.enemy_index = enemy_index
	act.target_hero_id = target_hero_id
	act.caster = caster
	act.foot = BattleBoard.foot_pos(caster)
	act.from = caster.global_position
	var wait := 0.0  # 죽으면서 쓰는 행동은 쓰러지는 동작과 함께 이펙트만 나온다
	if BattleManager.is_enemy_alive(enemy_index):
		wait = _start_motion(act)
	act.origin = UnitMotion.attack_origin(caster, -INF)
	if caster.get("pixel") != null and caster.pixel.tip().is_finite():
		act.origin = caster.pixel.tip()
		act.from = act.origin
	if wait > 0.0:
		BattleManager.motion_wait = wait
		await get_tree().create_timer(wait).timeout
		if not is_instance_valid(caster) or not BattleManager.is_enemy_alive(enemy_index):
			return
	_play(act)


## phase_buffs / 시그니처 등 의도 밖의 자동 강화. BattleManager 가 신호를 기다린다.
func on_passive_buff(enemy_index: int, status_type: String, _value: int) -> void:
	var caster := _board.enemy_char(enemy_index)
	if caster == null:
		BattleManager.vfx_impact_resolved.emit()  # 적 무효 → 즉시 resolve
		return
	UnitMotion.play(caster, "cast")
	_play_buff(enemy_index, status_type, caster.global_position, BattleBoard.foot_pos(caster))


func _start_motion(act: Act) -> float:
	var intent := act.intent
	var sheet: String = act.caster.sheet_id() if act.caster.has_method("sheet_id") else ""
	var strong: bool = (
			intent.action_type == IntentRes.ActionType.ATTACK
			and BattleManager.is_heavy_intent(act.enemy_index, intent))
	return UnitMotion.act(
			act.caster, sheet, MotionPick.for_intent(sheet, intent, strong),
			MotionPick.intent_flight_key(sheet, intent), BattleManager.intent_impact_delay(intent),
			strong, _rush_target(intent, act.target_hero_id))


func _play(act: Act) -> void:
	var intent := act.intent
	if _SELF_EFFECTS.has(intent.action_type):
		_effects.play(_SELF_EFFECTS[intent.action_type], act.from, act.from, act.foot)
		return
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			_fire_at_targets(act, intent.vfx_type(), act.origin, act.caster)
		IntentRes.ActionType.BUFF:
			_play_buff(act.enemy_index, intent.status_type, act.from, act.foot)
		IntentRes.ActionType.DEBUFF:
			_play_debuff(act)
		IntentRes.ActionType.DISPEL:
			_play_dispel(act)
		IntentRes.ActionType.MARK_TARGET:
			var pos := _board.hero_pos_or_first(act.target_hero_id)
			if pos != Vector2.ZERO:
				_mark(act, pos, pos + Layout.FOOT_OFFSET)
		IntentRes.ActionType.MIMIC:  # 영웅(반사 원본)과 적(시전자) 사이의 거울
			var pos := _board.hero_pos_or_first(act.target_hero_id)
			if pos != Vector2.ZERO:
				_effects.play("mimic", act.from, pos, pos + Layout.FOOT_OFFSET)
		IntentRes.ActionType.SPECIAL:
			_play_special(act)
		IntentRes.ActionType.HEAL_ALLY:  # BattleManager 가 고른 동료에게
			_effects.play_on_body("heal", _board.unit_node(act.target_hero_id))
		IntentRes.ActionType.BUFF_ALLY:
			var look := "block" if intent.status_type == "block" else "power"
			_effects.play_on_body(look, _board.unit_node(act.target_hero_id))


func _play_buff(enemy_index: int, status_type: String, at: Vector2, foot: Vector2) -> void:
	var kind := "warrior_buff"
	if status_type == "block":
		kind = "block"
	elif status_type == "speed_bonus":
		kind = "speed"
	elif _board.is_holy_enemy(enemy_index):
		kind = "holy_buff"
	_effects.play(kind, at, at, foot)


func _play_debuff(act: Act) -> void:
	var status: String = act.intent.status_type
	if status == "speed_penalty":  # 날아가는 것 없이 발치에 뜬다
		for pos: Vector2 in _target_positions(act):
			_effects.play("slow", pos, pos, pos + Layout.FOOT_OFFSET)
	elif status == "taunt":  # 시전한 적의 가슴에서 영웅으로 화살표가 간다
		for pos: Vector2 in _target_positions(act, false):
			_effects.play("taunt", act.caster.global_position, pos, act.foot)
	elif act.intent.damage_type != "" and Catalog.has_beam(act.intent.damage_type):
		# 공격 종류를 적어 둔 디버프는 그 공격으로 보인다 (전갈류: 독을 needle_sting 침으로).
		# 꼬리 침은 손이 아니라 몸에서 자란다.
		if act.intent.damage_type == "needle_sting":
			_fire_at_targets(act, "needle_sting", act.caster.global_position, null)
		else:
			_fire_at_targets(act, act.intent.damage_type, act.from, act.caster)
	else:
		for pos: Vector2 in _target_positions(act):
			_effects.afflict(status, act.from, pos, pos + Layout.FOOT_OFFSET, act.caster)


# 영웅의 강화를 낚아채 부순다.
func _play_dispel(act: Act) -> void:
	var from := act.from
	if from == act.origin:
		from += Vector2(30.0, 20.0)  # dispel.gd 가 몸 가운데에서 손까지 더하는 거리를 미리 뺀다
	for pos: Vector2 in _target_positions(act):
		_effects.play("dispel", from, pos)


func _play_special(act: Act) -> void:
	if act.intent.status_type in _STEAL_STATUSES:
		var pos := _board.first_living_hero_pos()
		if pos != Vector2.ZERO:
			_effects.play("steal_card", act.from, pos)
		return
	var look: String = BattleManager.special_look(act.intent.status_type)
	if look == "hex":
		for pos: Vector2 in _board.living_hero_positions():
			_effects.afflict("hex", act.from, pos, pos + Layout.FOOT_OFFSET, act.caster)
	elif look == "mark":
		var marked := _board.unit_node(act.target_hero_id)
		if marked != null:
			_mark(act, marked.global_position, BattleBoard.foot_pos(marked))
	elif look != "":
		_effects.play_on_body(look, act.caster, _board.is_holy_enemy(act.enemy_index))


func _mark(act: Act, at: Vector2, foot: Vector2) -> void:
	_effects.carry(_effects.play("mark", act.from, at, foot), act.caster)


func _fire_at_targets(act: Act, element: String, from: Vector2, shooter: Node2D) -> void:
	for pos: Vector2 in _target_positions(act):
		_effects.fire(
				element, from, pos + EffectSpawner.jitter(), pos + Layout.FOOT_OFFSET, shooter)


# 의도가 겨누는 영웅들의 자리. 쓰러져 자리가 없으면(ZERO) 뺀다.
func _target_positions(act: Act, skip_missing := true) -> Array:
	if act.intent.target == IntentRes.TargetType.ALL:
		return _board.living_hero_positions()
	var pos := _board.hero_pos_or_first(act.target_hero_id)
	return [] if skip_missing and pos == Vector2.ZERO else [pos]


# 몬스터가 달려들 영웅의 자리. 전체 공격은 가장 앞에 선 영웅에게 간다. 공격이 아니면 INF
func _rush_target(intent: Resource, target_hero_id: String) -> Vector2:
	if intent.action_type != IntentRes.ActionType.ATTACK:
		return Vector2.INF
	if intent.target != IntentRes.TargetType.ALL:
		var at := _board.hero_pos_or_first(target_hero_id)
		return at if at != Vector2.ZERO else Vector2.INF
	var front := Vector2.INF
	for at: Vector2 in _board.living_hero_positions():
		if not front.is_finite() or at.x > front.x:
			front = at
	return front


# 한 번의 행동. 적이 움직이는 동안 자리가 바뀌므로 시작할 때 적어 둔다.
class Act:
	var intent: Resource
	var enemy_index: int
	var target_hero_id: String
	var caster: Node2D
	var foot: Vector2
	var origin: Vector2  # 공격이 나오는 손·무기
	var from: Vector2  # 주문이 나오는 자리
