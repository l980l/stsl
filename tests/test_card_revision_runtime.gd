extends RefCounted

const BM = preload("res://autoload/battle_manager.gd")
const TM = preload("res://autoload/team_manager.gd")
const DM = preload("res://autoload/deck_manager.gd")
const Card = preload("res://resources/card_resource.gd")
const Effect = preload("res://resources/effect_resource.gd")
const Hero = preload("res://resources/hero_resource.gd")
const Enemy = preload("res://resources/enemy_resource.gd")
const Intent = preload("res://resources/intent_resource.gd")
var passed := 0
var failed := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: v3 " + label)


# signature: 신화 이름을 주면 적에게 그 신화의 시그니처 장치가 붙는다(붙는 때가 전투 준비라 미리 정해야 한다).
func _battle(
		ids: Array = ["napoleon", "musashi"], enemy_count: int = 1, signature: String = ""
) -> Variant:
	var bm: Variant = BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for id in ids:
		var hero: Variant = Hero.new()
		hero.hero_id = id
		hero.max_hp = 1000
		bm.team_mgr.add_hero(hero)
	var enemies: Array = []
	for _i in range(enemy_count):
		var enemy: Variant = Enemy.new()
		enemy.max_hp = 5000
		enemy.mythology = signature
		enemy.signatures_enabled = signature != ""
		var intent: Variant = Intent.new()
		intent.action_type = Intent.ActionType.ATTACK
		intent.value = 100
		enemy.intent_pattern = [intent]
		enemies.append(enemy)
	bm.setup_battle(enemies)
	return bm


func _free(bm) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _card(owner_id: String, type: int, value: int) -> Variant:
	var card: Variant = Card.new()
	card.owner_id = owner_id
	var effect: Variant = Effect.new()
	effect.effect_type = type
	effect.value = value
	card.effects = [effect]
	return card


func run_all() -> Dictionary:
	var bm: Variant = _battle()
	var draw_card: Variant = _card("musashi", Effect.EffectType.DRAW, 1)
	bm.deck_mgr._heroes["musashi"]["draw"].append(draw_card)
	bm._apply_card_effects(draw_card, 0)
	_check(
			bm.deck_mgr.get_hand("musashi").size() == 1
					and bm.deck_mgr.get_hand("napoleon").is_empty(),
			"draw belongs to second hero"
	)
	bm._apply_card_effects(_card("musashi", Effect.EffectType.ENERGY, 1), 0)
	_check(
			bm.deck_mgr.get_energy("musashi") == 1 and bm.deck_mgr.get_energy("napoleon") == 0,
			"energy belongs to second hero"
	)
	bm._hero_status["musashi"] = {"strength": 10}
	var attack: Variant = _card("musashi", Effect.EffectType.DAMAGE, 100)
	attack.effects[0].hit_count = 2
	bm._apply_card_effects(attack, 0)
	_check(bm.get_enemy_hp(0) == 4780, "normal strength applies to every hit")
	_check(
			bm.estimate_effect_damage(attack.effects[0], "musashi", 0) == 110,
			"strength preview matches"
	)
	bm.deck_mgr.get_hand("musashi").clear()
	bm.deck_mgr._heroes["napoleon"]["hand"].append(attack)
	_check(bm._evaluate_condition("hand_size_0", attack), "empty hand uses owner not first hero")
	_free(bm)
	bm = _battle(["napoleon"])
	bm._enemy_status[0]["weak"] = 1
	bm._run_one_enemy_turn(0, true)
	_check(bm.team_mgr.get_current_hp("napoleon") == 925, "weak one affects next attack")
	_check(bm._enemy_status[0].get("weak", 0) == 0, "weak expires after attack")
	_free(bm)
	bm = _battle(["napoleon"], 1, "buddhist")
	bm._enemy_hp[0] = 1000
	bm._deal_damage_to_enemy(0, 900, "", false, "napoleon")
	bm._current_actor_id = "hero:napoleon"
	bm._apply_status_to_enemy(0, "poison", 100)
	bm._tick_enemy_poison(0)
	_check(
			bm.team_mgr.get_current_hp("napoleon") == 750,
			"poison death includes damage and karma hooks"
	)
	_free(bm)
	# 인과응보는 이긴 전투를 뒤집지 않는다. 취약(받는 피해 1.5배)이어도 체력 1은 남는다.
	bm = _battle(["napoleon", "musashi"], 1, "buddhist")
	var karma_lost := [false]
	bm.battle_lost.connect(func() -> void: karma_lost[0] = true)
	for id: String in ["napoleon", "musashi"]:
		bm.team_mgr._hero_hp[id] = 300
	bm._apply_status_to_hero("napoleon", "vulnerable", 3)
	bm._hero_block["napoleon"] = 100
	bm._deal_damage_to_enemy(0, 2500, "", false, "napoleon")
	bm._deal_damage_to_enemy(0, 2500, "", false, "musashi")
	_check(not bm._enemy_alive[0], "karma test enemy dies")
	_check(bm.team_mgr.get_current_hp("napoleon") == 1, "karma leaves a vulnerable hero at 1 hp")
	_check(bm.team_mgr.get_current_hp("musashi") == 1, "karma leaves a normal hero at 1 hp")
	_check(bm._hero_block.get("napoleon", 0) == 0, "karma spends block before health")
	_check(
			bm.team_mgr.get_living_heroes().size() == 2 and not karma_lost[0],
			"karma never turns a won battle into a loss"
	)
	_free(bm)
	# 체력이 넉넉하면 취약 배율은 그대로 붙는다 (바뀌지 않은 동작).
	bm = _battle(["napoleon", "musashi"], 1, "buddhist")
	bm._enemy_hp[0] = 400
	bm._apply_status_to_hero("napoleon", "vulnerable", 3)
	bm._deal_damage_to_enemy(0, 200, "", false, "napoleon")
	bm._deal_damage_to_enemy(0, 200, "", false, "musashi")
	_check(
			bm.team_mgr.get_current_hp("napoleon") == 925,
			"karma still grows by half on a vulnerable hero"
	)
	_check(
			bm.team_mgr.get_current_hp("musashi") == 950,
			"karma returns a quarter of the damage that hero dealt"
	)
	_free(bm)
	return {"passed": passed, "failed": failed}
