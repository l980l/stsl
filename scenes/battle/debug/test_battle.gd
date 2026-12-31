# scenes/battle/debug/test_battle.gd
# battle_scene 을 단독으로 실행했을 때(에디터 F6) 쓰는 파티·덱·적.
# 교차 영웅 시너지 시험용 — 잔다르크·클레오파트라·무사시, 성스러운 독(#8) 확인.
extends RefCounted

const CardRevision := preload("res://resources/cards/card_revision_v3.gd")
const CleopatraCards := preload("res://resources/cards/cards_cleopatra.gd")
const CombatScale := preload("res://resources/balance/combat_scale.gd")
const EnemyRes := preload("res://resources/enemy_resource.gd")
const HeroRes := preload("res://resources/hero_resource.gd")
const IntentRes := preload("res://resources/intent_resource.gd")
const JoanCards := preload("res://resources/cards/cards_joan_of_arc.gd")
const MusashiCards := preload("res://resources/cards/cards_musashi.gd")
const _PARTY := ["joan_of_arc", "cleopatra", "musashi"]
const _ENEMIES := ["enemy.greek.satyr", "enemy.greek.hydra"]


static func setup() -> void:
	_set_party()
	_set_deck()
	var enemies: Array = []
	for enemy_name: String in _ENEMIES:
		enemies.append(_make_enemy(enemy_name))
	BattleManager.setup_battle(enemies)


static func _set_party() -> void:
	TeamManager.clear()
	for hero_id: String in _PARTY:
		var hero := HeroRes.new()
		hero.hero_id = hero_id
		hero.hero_name = "hero.%s.name" % hero_id
		hero.max_hp = BattleManager.combat_literal(1000)
		hero.character_scene = load("res://characters/heroes/%s/%s.tscn" % [hero_id, hero_id])
		TeamManager.add_hero(hero)


# 클레오파트라가 독을 걸면 잔다르크가 살아 있는 것만으로 아군이 회복한다. 무사시는 일반 공격.
static func _set_deck() -> void:
	DeckManager.clear()
	var deck: Array = [
		CleopatraCards._venom_needle(), CleopatraCards._venom_needle(),
		CleopatraCards._poison_seed(), CleopatraCards._asp_fang(),
		CleopatraCards._strike(), CleopatraCards._defend(),
		JoanCards._strike(), JoanCards._strike(), JoanCards._holy_smite(),
		JoanCards._holy_bolt(), JoanCards._shield_prayer(), JoanCards._defend(),
		MusashiCards._strike(), MusashiCards._strike(), MusashiCards._twin_blades_basic(),
		MusashiCards._niten_slash(), MusashiCards._whirlwind_cut(), MusashiCards._defend(),
	]
	for card: Resource in CardRevision.apply_all(deck):
		DeckManager.add_card_to_deck(card)


static func _make_enemy(enemy_name: String) -> Resource:
	var enemy := EnemyRes.new()
	enemy.enemy_name = enemy_name
	enemy.max_hp = BattleManager.combat_literal(3000)
	enemy.character_scene = load("res://characters/enemies/enemy_placeholder.tscn")
	var intent := IntentRes.new()
	intent.action_type = IntentRes.ActionType.ATTACK
	intent.value = BattleManager.combat_literal(30)
	intent.target = IntentRes.TargetType.RANDOM
	enemy.intent_pattern = [intent]
	if CombatScale.enabled():
		enemy.set_meta("stsl_enemy_small_numbers_v1", true)
	return enemy
