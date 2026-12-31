# scenes/battle/hand/card_targeting.gd
# 카드가 누구를 고르게 하는지 카드의 효과에서 알아낸다.
extends RefCounted

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const _Effect := EffectResource.EffectType
# 언제나 적 하나를 고르는 효과
const _ENEMY_EFFECTS := [
	_Effect.COUNTER_BLOCK, _Effect.CONSUME_MORALE, _Effect.POISON_BURST, _Effect.CONDITIONAL_DMG,
	_Effect.DAMAGE_PER_BLOCK, _Effect.DAMAGE_PER_HAND_SIZE, _Effect.DAMAGE_PER_DEAD_ALLY,
	_Effect.ENERGY_TO_DAMAGE, _Effect.DAMAGE_PER_TOKEN, _Effect.DAMAGE_PER_TEAM_MORALE,
	_Effect.DAMAGE_PER_TEAM_TOKEN,
]
# 대상이 SINGLE 일 때만 적 하나를 고르는 효과
const _SINGLE_ENEMY_EFFECTS := [
	_Effect.DAMAGE, _Effect.PER_DRAW_DMG, _Effect.APPLY_STATUS, _Effect.CHARM, _Effect.MARK_ENEMY,
	_Effect.DEBUFF_SPEED,
]
# 대상이 ALLY 일 때 아군을 고르는 효과. 방어의 SINGLE 은 낸 영웅이 얻는다 — 묻지 않는다.
const _ALLY_EFFECTS := [_Effect.HEAL, _Effect.BLOCK, _Effect.BUFF_SPEED]
# rule_id 효과는 기존 EffectType 을 확장한다. 아군이 필요한 규칙을 일반 효과와 같은 흐름으로 합친다.
const _ALLY_RULES := [
	"heal_ally_if_owner_hp_below", "block_ally_if_owner_survives", "ally_attack_discount",
	"ally_next_card_free", "block_transfer", "overflow_heal", "block_to_heal",
]


## "enemy" / "ally" / "enemy_ally" / "dead_ally" / "none"
static func target_type(card: Resource, board: BattleBoard) -> String:
	if card.card_type == CardResource.CardType.POWER:
		return "none"
	var needs_enemy := false
	var needs_ally := false
	for effect: Resource in card.effects:
		if effect.effect_type == _Effect.REVIVE:
			return "dead_ally"
		if effect.rule_id == "revive_or_heal":
			if _has_fallen_hero(board):
				return "dead_ally"
			needs_ally = true
		needs_enemy = needs_enemy or _picks_enemy(effect)
		needs_ally = needs_ally or _picks_ally(effect)
	if needs_enemy:
		return "enemy_ally" if needs_ally else "enemy"
	return "ally" if needs_ally else "none"


## 적을 고른 뒤 아군도 물어야 하는가. 회복이 일어나지 않거나 고를 아군이 하나뿐이면 묻지 않는다.
static func needs_ally_step(card: Resource) -> bool:
	if TeamManager.get_living_heroes().size() <= 1:
		return false
	var owner_id: String = card.owner_id
	var hero: Resource = TeamManager.get_hero(owner_id)
	for effect: Resource in card.effects:
		if effect.rule_id == "heal_ally_if_owner_hp_below" and hero != null:
			var hp_percent := int(effect.rule_params.get("hp_percent", 100))
			if TeamManager.get_current_hp(owner_id) * 100 > hero.max_hp * hp_percent:
				return false
	return true


static func is_counter(card: Resource) -> bool:
	return card.effects.any(func(effect: Resource) -> bool:
		return effect.effect_type == _Effect.COUNTER_REFLECT)


static func _picks_enemy(effect: Resource) -> bool:
	if effect.effect_type == _Effect.STATUS_DOUBLE:
		return effect.target != "ALL"
	return (
			effect.effect_type in _ENEMY_EFFECTS
			or effect.effect_type in _SINGLE_ENEMY_EFFECTS and effect.target == "SINGLE")


static func _picks_ally(effect: Resource) -> bool:
	return (
			effect.rule_id in _ALLY_RULES
			or effect.effect_type in _ALLY_EFFECTS and effect.target == "ALLY"
			or effect.effect_type == _Effect.HEAL and effect.target == "SINGLE")


static func _has_fallen_hero(board: BattleBoard) -> bool:
	return board.hero_slots.any(func(entry: Dictionary) -> bool:
		return entry["panel"].visible and not TeamManager.is_alive(entry["hero_id"]))
