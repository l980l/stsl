extends RefCounted
# 카드에 적힌 조건이 지금 채워졌는가. 효과의 condition 과 CONDITIONAL_DMG 의 status_type 을 읽는다.

const CardPlay = preload("res://autoload/battle/card_play.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")


# 효과의 condition. 알 수 없는 조건 키는 조건 불충족으로 처리
static func condition_met(bm: Object, cond: String, card: Resource) -> bool:
	match cond:
		"hand_size_0":
			return bm.deck_mgr != null and bm.deck_mgr.get_hand(card.owner_id).is_empty()
		"owner_hp_below_50", "low_hp":
			return _owner_hp_at_most(bm, card.owner_id, 50)
		"very_low_hp":
			return _owner_hp_at_most(bm, card.owner_id, 30)
		"team_count_3":
			return bm.team_mgr != null and bm.team_mgr.get_living_heroes().size() >= 3
		"enemy_count_1":
			return solo_condition_met(bm, card.owner_id)
		"not_enemy_count_1":
			return not solo_condition_met(bm, card.owner_id)
		"team_hp_below_30":
			return _any_hero_below_30(bm)
		"dead_ally_any":
			return Targeting.dead_hero_count(bm) > 0
	return false


# CONDITIONAL_DMG 가 큰 피해를 주는가. 목록에 없는 키는 적에게 걸린 상태 이름으로 본다.
static func damage_condition_met(bm: Object, cond: String, play: CardPlay) -> bool:
	var status: Dictionary = bm._enemy_status[play.target]
	match cond:
		"low_hp", "very_low_hp", "hand_size_0", "enemy_count_1", "team_hp_below_30":
			return bm._evaluate_condition(cond, play.card)
		"morale":
			return bm._hero_status.get(play.owner_id, {}).get("morale", 0) > 0
		"has_poison":
			return status.get("poison_dmg", 0) > 0
		"has_poison_1", "has_poison_2", "has_poison_5", "has_poison_10":
			return status.get("poison_dmg", 0) >= poison_gate(bm, cond)
		"has_debuffs_3":
			return has_three_debuffs(status)
		"cards_played_before":
			return (
					bm.deck_mgr != null
					and bm.deck_mgr.get_cards_played_this_turn(play.owner_id) >= 2
			)
		"enemy_hp_below_30":
			return enemy_hp_at_most(bm, play.target, 0.30)
		"enemy_hp_below_50":
			return enemy_hp_at_most(bm, play.target, 0.50)
	return status.get(cond, 0) > 0


# 운명의 결투: 이 영웅이 결투 중이면 '적이 1명' 조건을 채운 것으로 본다.
static func solo_condition_met(bm: Object, hero_id: String) -> bool:
	if bm._get_living_enemy_count() == 1:
		return true
	for i: int in Targeting.living_enemies(bm):
		if StatusRules.in_duel_with(bm._enemy_status[i], hero_id):
			return true
	return false


static func enemy_hp_at_most(bm: Object, index: int, ratio: float) -> bool:
	var max_hp: int = bm._enemies[index].max_hp
	return max_hp > 0 and float(bm._enemy_hp[index]) / float(max_hp) <= ratio


# "has_poison_N" 의 N. 5 이상은 전투 단위로 바꾼다.
static func poison_gate(bm: Object, cond: String) -> int:
	var gate: int = cond.trim_prefix("has_poison_").to_int()
	return bm.combat_literal(gate) if gate >= 5 else gate


static func has_three_debuffs(status: Dictionary) -> bool:
	for key: String in ["weak", "vulnerable", "poison_dmg"]:
		if status.get(key, 0) <= 0:
			return false
	return true


static func _owner_hp_at_most(bm: Object, hero_id: String, percent: int) -> bool:
	var hero: Resource = bm.team_mgr.get_hero(hero_id) if bm.team_mgr else null
	return hero != null and bm.team_mgr.get_current_hp(hero_id) * 100 <= hero.max_hp * percent


static func _any_hero_below_30(bm: Object) -> bool:
	if not bm.team_mgr:
		return false
	for hero: Resource in bm.team_mgr.get_living_heroes():
		if float(bm.team_mgr.get_current_hp(hero.hero_id)) / float(hero.max_hp) <= 0.30:
			return true
	return false
