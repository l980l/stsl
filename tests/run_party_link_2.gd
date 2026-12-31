extends SceneTree

# 파티 연결 개편 2차 15장(resources/cards/party_link_revision_2.gd)의 실제 전투 규칙 검사.
# 규칙을 테스트에서 다시 계산하지 않고 BattleManager 를 그대로 돌려 0강·1강 결과를 본다.

const Catalog = preload("res://resources/card_catalog.gd")
const Profile = preload("res://resources/balance/small_number_profile.gd")
const GM = preload("res://autoload/game_manager.gd")
const Fixture = preload("res://tests/test_card_revision_runtime.gd")
const Card = preload("res://resources/card_resource.gd")
const Effect = preload("res://resources/effect_resource.gd")
const Intent = preload("res://resources/intent_resource.gd")
const DM = preload("res://autoload/deck_manager.gd")
const Policy = preload("res://tools/synergy_decision_policy.gd")

const BORODINO := "card.napoleon.borodino_bombardment.name"
const GLORY := "card.napoleon.empire_glory.name"
const VOLLEY := "card.napoleon.artillery_volley.name"
const BLOOM := "card.cleopatra.venom_bloom.name"
const PLAGUE := "card.cleopatra.pharaohs_plague.name"
const FORMATION := "card.yi_sun_sin.formation_strength.name"
const BREAKTHROUGH := "card.yi_sun_sin.crisis_breakthrough.name"
const DECISIVE := "card.yi_sun_sin.decisive_strike.name"
const WAVE := "card.joan_of_arc.holy_wave.name"
const FLAME := "card.joan_of_arc.saints_flame.name"
const MOBILITY := "card.genghis_khan.mobility_power.name"
const MASSACRE := "card.genghis_khan.massacre_khan.name"
const INSTINCT := "card.genghis_khan.plunderers_instinct.name"
const STEEL := "card.musashi.steel_strike.name"
const WHIRLWIND := "card.musashi.whirlwind_cut.name"

const REVISED := [
	BORODINO,
	GLORY,
	VOLLEY,
	BLOOM,
	PLAGUE,
	FORMATION,
	BREAKTHROUGH,
	DECISIVE,
	WAVE,
	FLAME,
	MOBILITY,
	MASSACRE,
	INSTINCT,
	STEEL,
	WHIRLWIND,
]

var passed := 0
var failed := 0
var cards: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String, details: Dictionary = {}) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("PARTY LINK 2: " + label + " " + JSON.stringify(details))
		print("  FAIL " + label + " " + JSON.stringify(details))


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_prepare_live_cards()
	_test_data_contract()
	await _test_napoleon()
	await _test_cleopatra()
	await _test_yi()
	await _test_joan()
	await _test_genghis()
	await _test_massacre_growth()
	await _test_musashi()
	_test_policy()
	print("PARTY LINK 2: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func _prepare_live_cards() -> void:
	OS.set_environment("STSL_LEGACY_COMBAT", "1")
	var gm := GM.new()
	for source in Catalog.get_all_cards():
		var pair: Dictionary = Profile.candidate_pair(source, gm)
		cards[source.card_name] = {
			"base": pair.base,
			"upgraded": pair.upgraded,
			"legacy": source.duplicate(true),
			"unsupported": pair.unsupported_fields,
		}
	gm.free()
	OS.set_environment("STSL_LEGACY_COMBAT", "0")


func _card(name: String, upgraded: bool = false) -> Resource:
	return cards[name]["upgraded" if upgraded else "base"].duplicate(true)


func _battle(ids: Array, enemy_count: int = 1) -> Dictionary:
	var fixture := Fixture.new()
	var bm: Variant = fixture._battle(ids, enemy_count)
	bm.combat_unit_divisor = 10
	bm.turn_interval = 0.0
	for hero in bm.team_mgr.heroes:
		hero.max_hp = 100
		bm.team_mgr._hero_hp[hero.hero_id] = 100
		bm._hero_status[hero.hero_id] = {}
	for i in range(enemy_count):
		bm._enemies[i].max_hp = 500
		bm._enemy_hp[i] = 500
	bm._current_actor_id = "hero:" + str(ids[0])
	return {"fixture": fixture, "bm": bm}


func _free(ctx: Dictionary) -> void:
	ctx.fixture._free(ctx.bm)


func _apply(bm, card: Resource, target: int = 0, ally: String = "") -> void:
	await bm._apply_card_effects(card, target, ally)


# 그 영웅의 차례가 시작된 것처럼: 에너지·예약을 초기화하고 차례 시작 권능을 돌린다.
func _start_turn(bm, hero_id: String) -> void:
	bm._current_actor_id = "hero:" + hero_id
	bm._turn_effect_uses[hero_id] = {}
	bm.deck_mgr.start_hero_turn(hero_id)
	bm._trigger_active_powers("player_turn_start", {"hero_id": hero_id})


func _plain(owner: String, attack: bool, damage: int = 0) -> Resource:
	var card := Card.new()
	card.card_name = "test.plain"
	card.owner_id = owner
	card.cost = 0
	card.card_type = Card.CardType.ATTACK if attack else Card.CardType.SKILL
	var effect := Effect.new()
	effect.effect_type = Effect.EffectType.DAMAGE if attack else Effect.EffectType.BLOCK
	effect.value = damage
	effect.target = "SINGLE" if attack else "SELF"
	if attack:
		effect.damage_type = "slash"
	card.effects = [effect]
	card.combat_unit_version = 2
	return card


func _reset_enemies(bm, hp: int = 500) -> void:
	for i in range(bm._enemies.size()):
		bm._enemy_hp[i] = hp
		bm._enemy_alive[i] = true
		bm._enemy_status[i] = {}


func _lost(bm) -> int:
	var total := 0
	for i in range(bm._enemies.size()):
		total += 500 - bm._enemy_hp[i]
	return total


func _test_data_contract() -> void:
	var revised: Array = []
	var first_batch := 0
	for name in cards:
		if cards[name].base.has_meta("party_link_revision_2"):
			revised.append(name)
		if cards[name].base.has_meta("party_link_revision"):
			first_batch += 1
	revised.sort()
	var expected: Array = REVISED.duplicate()
	expected.sort()
	_check(
			revised == expected,
			"exactly the 15 planned cards are revised",
			{"actual": revised.size()}
	)
	_check(first_batch == 19, "the first batch still has its 19 cards", {"actual": first_batch})
	_check(Catalog.get_all_cards().size() == 216, "catalog remains 216 cards (no new card)")
	for name in REVISED:
		var entry: Dictionary = cards[name]
		_check(
				not entry.base.has_meta("party_link_revision"),
				"no card is revised by both batches " + name
		)
		_check(
				entry.base.has_explicit_upgrade
						and Profile.is_upgrade_meaningful(entry.base, entry.upgraded),
				"meaningful upgrade " + name
		)
		_check(
				(entry.unsupported as Array).is_empty(),
				"numeric parameters are known " + name,
				{"unsupported": entry.unsupported}
		)
		_check(
				entry.base.rarity == entry.legacy.rarity
						and entry.base.card_type == entry.legacy.card_type
						and entry.base.archetype == entry.legacy.archetype,
				"rarity, type and archetype kept " + name
		)
		for locale in ["ko", "en"]:
			TranslationServer.set_locale(locale)
			for grade in ["base", "upgraded"]:
				for effect in entry[grade].effects:
					var text: String = effect.display_text()
					_check(
							text != ""
									and not text.contains("{")
									and not text.contains("effect.v3.")
									and not text.contains("power."),
							"description resolves %s %s %s" % [name, grade, locale],
							{"text": text}
					)
	TranslationServer.set_locale("ko")
	var costs := {
		BORODINO: 2,
		GLORY: 1,
		VOLLEY: 1,
		BLOOM: 2,
		PLAGUE: 2,
		FORMATION: 2,
		BREAKTHROUGH: 2,
		DECISIVE: 1,
		WAVE: 1,
		FLAME: 2,
		MOBILITY: 1,
		MASSACRE: 2,
		INSTINCT: 0,
		STEEL: 1,
		WHIRLWIND: 1,
	}
	for name in costs:
		_check(
				cards[name].base.cost == costs[name] and cards[name].upgraded.cost == costs[name],
				"printed cost kept " + name
		)
	_check(
			cards[FLAME].base.is_exhaust and cards[INSTINCT].base.is_exhaust,
			"saint's flame and plunderer's instinct still exhaust"
	)
	for name in [
		BORODINO,
		VOLLEY,
		BLOOM,
		PLAGUE,
		BREAKTHROUGH,
		DECISIVE,
		WAVE,
		FLAME,
		MASSACRE,
		STEEL,
		WHIRLWIND,
	]:
		var kept := false
		for effect in cards[name].base.effects:
			kept = kept or effect.damage_type != ""
		_check(kept, "damage look is kept " + name)


func _test_napoleon() -> void:
	# 보로디노 포격: 사기를 모두(최대 6) 쓰고 피해 8 + 1당 8 (1강 10 + 1당 9).
	var ctx := _battle(["napoleon"], 2)
	var bm: Variant = ctx.bm
	bm._hero_status.napoleon = {"morale": 3}
	var borodino := _card(BORODINO)
	_check(
			bm.estimate_effect_damage(borodino.effects[0], "napoleon", 0, borodino) == 32,
			"borodino preview counts held morale",
			{"preview": bm.estimate_effect_damage(borodino.effects[0], "napoleon", 0, borodino)}
	)
	await _apply(bm, borodino)
	_check(
			bm._enemy_hp[0] == 468
					and bm._enemy_hp[1] == 500
					and bm._hero_status.napoleon.morale == 0,
			"three morale: 8 + 3x8 to the target, morale emptied",
			{"hp": bm._enemy_hp, "morale": bm._hero_status.napoleon.morale}
	)
	_reset_enemies(bm)
	await _apply(bm, _card(BORODINO))
	_check(bm._enemy_hp[0] == 492, "no morale: base 8 only", {"hp": bm._enemy_hp[0]})
	_reset_enemies(bm)
	bm._hero_status.napoleon.morale = 9
	await _apply(bm, _card(BORODINO))
	_check(
			bm._enemy_hp[0] == 444 and bm._hero_status.napoleon.morale == 3,
			"at most 6 morale is spent: 8 + 6x8, 3 left",
			{"hp": bm._enemy_hp[0], "morale": bm._hero_status.napoleon.morale}
	)
	_reset_enemies(bm)
	bm._hero_status.napoleon.morale = 2
	await _apply(bm, _card(BORODINO, true))
	_check(bm._enemy_hp[0] == 472, "upgraded: 10 + 2x9", {"hp": bm._enemy_hp[0]})
	# 황제의 의지(1차)와 맞물림: 사기를 쓰면 카드를 뽑는다.
	bm._register_power("power.morale_spend_draw", "napoleon", 2)
	_start_turn(bm, "napoleon")
	bm.deck_mgr._heroes.napoleon.hand.clear()
	bm.deck_mgr._heroes.napoleon.draw.append_array(
			[_plain("napoleon", false), _plain("napoleon", false)]
	)
	bm._hero_status.napoleon.morale = 4
	await _apply(bm, _card(BORODINO))
	_check(
			bm.deck_mgr.get_hand("napoleon").size() == 1,
			"spending morale through borodino triggers the emperor's will draw once",
			{"hand": bm.deck_mgr.get_hand("napoleon").size()}
	)
	_free(ctx)

	# 제국의 영광: 병사 2(1강 3) 소환 + 이번 전투 병사 상한 8.
	ctx = _battle(["napoleon", "genghis_khan"], 1)
	bm = ctx.bm
	bm._hero_status.napoleon = {"tokens": 5}
	bm._hero_status.genghis_khan = {"tokens": 6}
	_check(bm.get_token_cap("napoleon") == 6, "soldier limit starts at 6")
	await _apply(bm, _card(GLORY))
	_check(
			bm.get_token_cap("napoleon") == 8 and bm._hero_status.napoleon.tokens == 7,
			"glory raises the limit to 8 before it summons 2",
			{"cap": bm.get_token_cap("napoleon"), "tokens": bm._hero_status.napoleon.tokens}
	)
	_check(bm.get_token_cap("genghis_khan") == 6, "another hero's limit is unchanged")
	await _apply(bm, _card(GLORY, true))
	_check(
			bm._hero_status.napoleon.tokens == 8,
			"upgraded glory summons 3 but stops at 8",
			{"tokens": bm._hero_status.napoleon.tokens}
	)
	bm._hero_status.napoleon.tokens = 0
	bm.debug_add_dummy_token("genghis_khan")
	_check(bm._hero_status.genghis_khan.tokens == 6, "a hero without glory still stops at 6")
	bm.setup_battle(bm._enemies)
	_check(bm.get_token_cap("napoleon") == 6, "the raised limit ends with the battle")
	_free(ctx)

	# 포병 일제사격: 모든 적 피해 4 + 병사 1명당 1 (1강 5 + 1당 1).
	ctx = _battle(["napoleon"], 2)
	bm = ctx.bm
	await _apply(bm, _card(VOLLEY))
	_check(
			bm._enemy_hp[0] == 496 and bm._enemy_hp[1] == 496,
			"no soldiers: 4 to all",
			{"hp": bm._enemy_hp}
	)
	_reset_enemies(bm)
	bm._hero_status.napoleon = {"tokens": 5}
	var volley := _card(VOLLEY)
	_check(
			bm.estimate_effect_damage(volley.effects[0], "napoleon", 0, volley) == 9,
			"volley preview counts soldiers"
	)
	await _apply(bm, volley)
	_check(
			bm._enemy_hp[0] == 491
					and bm._enemy_hp[1] == 491
					and bm._hero_status.napoleon.tokens == 5,
			"five soldiers: 9 to all, soldiers stay",
			{"hp": bm._enemy_hp}
	)
	_reset_enemies(bm)
	bm._hero_status.napoleon.tokens = 8
	await _apply(bm, _card(VOLLEY, true))
	_check(
			bm._enemy_hp[0] == 487 and bm._enemy_hp[1] == 487,
			"upgraded with eight soldiers: 5 + 8",
			{"hp": bm._enemy_hp}
	)
	_free(ctx)


func _test_cleopatra() -> void:
	# 독꽃의 만개: 모든 적 피해 4(1강 5). 약화·취약 적은 독 3(1강 4), 나머지는 독 1.
	var ctx := _battle(["cleopatra"], 3)
	var bm: Variant = ctx.bm
	bm._enemy_status[0]["weak"] = 1
	bm._enemy_status[2]["vulnerable"] = 1
	await _apply(bm, _card(BLOOM))
	_check(
			bm._enemy_hp[0] == 496 and bm._enemy_hp[1] == 496,
			"bloom deals 4 to all",
			{"hp": bm._enemy_hp}
	)
	_check(
			bm._enemy_status[0].poison_dmg == 3
					and bm._enemy_status[1].poison_dmg == 1
					and bm._enemy_status[2].poison_dmg == 3,
			"weak or vulnerable enemies take 3 poison, the rest 1",
			{"poison": [
				bm._enemy_status[0].poison_dmg,
				bm._enemy_status[1].poison_dmg,
				bm._enemy_status[2].poison_dmg,
			]}
	)
	_reset_enemies(bm)
	bm._enemy_status[0]["weak"] = 1
	await _apply(bm, _card(BLOOM, true))
	_check(
			bm._enemy_hp[1] == 495
					and bm._enemy_status[0].poison_dmg == 4
					and bm._enemy_status[1].poison_dmg == 1,
			"upgraded bloom: 5 damage, 4 or 1 poison",
			{
				"hp": bm._enemy_hp,
				"poison": [bm._enemy_status[0].poison_dmg, bm._enemy_status[1].poison_dmg],
			}
	)

	# 파라오의 역병: 독을 터뜨리고, 이 피해로 죽은 적의 독은 남은 적 모두에게 옮겨 간다.
	_reset_enemies(bm)
	bm._enemy_hp[0] = 5
	bm._enemy_status[0]["poison_dmg"] = 10
	bm._enemy_status[0]["poison_dur"] = 2
	bm._enemy_status[1]["poison_dmg"] = 4
	bm._enemy_status[1]["poison_dur"] = 1
	await _apply(bm, _card(PLAGUE))
	_check(not bm._enemy_alive[0], "plague kills the enemy whose poison exceeds its health")
	_check(
			bm._enemy_hp[1] == 496 and bm._enemy_hp[2] == 500,
			"plague deals each enemy its own poison",
			{"hp": bm._enemy_hp}
	)
	_check(
			bm._enemy_status[1].poison_dmg == 10
					and bm._enemy_status[1].poison_dur == 3
					and bm._enemy_status[2].poison_dmg == 10,
			"the dead enemy's poison moves to every survivor",
			{"poison": [bm._enemy_status[1].poison_dmg, bm._enemy_status[2].poison_dmg]}
	)
	_reset_enemies(bm)
	bm._enemy_status[0]["poison_dmg"] = 20
	bm._enemy_status[0]["poison_dur"] = 3
	await _apply(bm, _card(PLAGUE, true))
	_check(
			bm._enemy_hp[0] == 477
					and bm._enemy_status[0].poison_dmg == 0
					and bm._enemy_status[1].get("poison_dmg", 0) == 0,
			"upgraded plague: 115% and nothing spreads without a kill",
			{"hp": bm._enemy_hp[0]}
	)
	_free(ctx)


func _test_yi() -> void:
	# 진형의 힘: 내 차례 시작에 체력 비율이 가장 낮은 아군에게 방어 8 (1강 10).
	var ctx := _battle(["yi_sun_sin", "joan_of_arc", "napoleon"], 1)
	var bm: Variant = ctx.bm
	bm.team_mgr._hero_hp["joan_of_arc"] = 40
	await _apply(bm, _card(FORMATION))
	_check(
			bm._active_powers.has("power.guard_weakest:yi_sun_sin")
					and bm.get_hero_block("joan_of_arc") == 0,
			"formation is a power: nothing happens when played"
	)
	_start_turn(bm, "yi_sun_sin")
	_check(
			bm.get_hero_block("joan_of_arc") == 8
					and bm.get_hero_block("yi_sun_sin") == 0
					and bm.get_hero_block("napoleon") == 0,
			"turn start: the weakest ally gets 8 block",
			{"joan": bm.get_hero_block("joan_of_arc"), "yi": bm.get_hero_block("yi_sun_sin")}
	)
	_start_turn(bm, "joan_of_arc")
	_check(bm.get_hero_block("joan_of_arc") == 8, "another hero's turn does not trigger it")
	bm.team_mgr._hero_hp["yi_sun_sin"] = 10
	_start_turn(bm, "yi_sun_sin")
	_check(bm.get_hero_block("yi_sun_sin") == 8, "yi protects himself when he is the weakest")
	_free(ctx)
	ctx = _battle(["yi_sun_sin", "joan_of_arc"], 1)
	bm = ctx.bm
	bm.team_mgr._hero_hp["joan_of_arc"] = 40
	await _apply(bm, _card(FORMATION, true))
	_start_turn(bm, "yi_sun_sin")
	_check(
			bm.get_hero_block("joan_of_arc") == 10,
			"upgraded formation gives 10",
			{"block": bm.get_hero_block("joan_of_arc")}
	)

	# 위기 돌파: 피해 20 (1강 24). 잃은 체력 25%마다 비용 -1.
	var breakthrough := _card(BREAKTHROUGH)
	_start_turn(bm, "yi_sun_sin")
	var expected := {100: 2, 76: 2, 75: 1, 51: 1, 50: 0, 10: 0}
	for hp in expected:
		bm.team_mgr._hero_hp["yi_sun_sin"] = hp
		_check(
				bm.deck_mgr.get_effective_cost("yi_sun_sin", breakthrough) == expected[hp],
				"breakthrough cost at %d%% health" % hp,
				{"cost": bm.deck_mgr.get_effective_cost("yi_sun_sin", breakthrough)}
		)
	_check(breakthrough.cost == 2, "the printed cost itself never changes")
	bm.team_mgr._hero_hp["yi_sun_sin"] = 75
	bm.deck_mgr._heroes.yi_sun_sin.hand.append(breakthrough)
	bm.deck_mgr._heroes.yi_sun_sin.energy = 1
	_check(
			bm.deck_mgr.can_play_hero("yi_sun_sin", breakthrough),
			"at 75% health one energy is enough"
	)
	bm.deck_mgr._heroes.yi_sun_sin.attack_cost_reduction = 1
	_check(
			bm.deck_mgr.get_effective_cost("yi_sun_sin", breakthrough) == 0,
			"other discounts stack on top"
	)
	bm.deck_mgr._heroes.yi_sun_sin.attack_cost_reduction = 0
	bm.team_mgr.heroes[0].max_hp = 90
	bm.team_mgr._hero_hp["yi_sun_sin"] = 45
	_check(
			bm.deck_mgr.get_effective_cost("yi_sun_sin", breakthrough) == 0,
			"half of an uneven maximum still counts as two steps"
	)
	bm.team_mgr.heroes[0].max_hp = 100
	await _apply(bm, breakthrough)
	_check(bm._enemy_hp[0] == 480, "breakthrough deals 20", {"hp": bm._enemy_hp[0]})
	_reset_enemies(bm)
	await _apply(bm, _card(BREAKTHROUGH, true))
	_check(bm._enemy_hp[0] == 476, "upgraded breakthrough deals 24", {"hp": bm._enemy_hp[0]})

	# 사지결단: 피해 9 (1강 11). 체력 50% 이하면 비용 0.
	var decisive := _card(DECISIVE)
	bm.team_mgr._hero_hp["yi_sun_sin"] = 51
	_check(
			bm.deck_mgr.get_effective_cost("yi_sun_sin", decisive) == 1,
			"decisive strike costs 1 above half health"
	)
	bm.team_mgr._hero_hp["yi_sun_sin"] = 50
	_check(
			bm.deck_mgr.get_effective_cost("yi_sun_sin", decisive) == 0,
			"decisive strike is free at half health"
	)
	_check(
			bm.deck_mgr.get_effective_cost("joan_of_arc", _plain("joan_of_arc", true)) == 0
					and bm.deck_mgr.get_effective_cost("yi_sun_sin", _card(WAVE)) == 1,
			"ordinary cards keep their cost"
	)
	_reset_enemies(bm)
	await _apply(bm, decisive)
	await _apply(bm, _card(DECISIVE, true))
	_check(bm._enemy_hp[0] == 480, "decisive strike deals 9, upgraded 11", {"hp": bm._enemy_hp[0]})
	_free(ctx)


func _test_joan() -> void:
	# 신성의 물결: 모든 적 피해 5 (1강 6). 이번 차례에 아군 체력이 회복됐다면 한 번 더.
	var ctx := _battle(["joan_of_arc", "napoleon"], 2)
	var bm: Variant = ctx.bm
	_start_turn(bm, "joan_of_arc")
	await _apply(bm, _card(WAVE))
	_check(
			bm._enemy_hp[0] == 495 and bm._enemy_hp[1] == 495,
			"no healing this turn: one wave of 5",
			{"hp": bm._enemy_hp}
	)
	_reset_enemies(bm)
	bm._heal_hero_safe("napoleon", 10)
	await _apply(bm, _card(WAVE))
	_check(
			bm._enemy_hp[0] == 495,
			"healing an ally at full health does not count",
			{"hp": bm._enemy_hp[0]}
	)
	_reset_enemies(bm)
	bm.team_mgr._hero_hp["napoleon"] = 80
	bm._heal_hero_safe("napoleon", 10)
	await _apply(bm, _card(WAVE))
	_check(
			bm._enemy_hp[0] == 490 and bm._enemy_hp[1] == 490,
			"after a real heal the wave hits twice",
			{"hp": bm._enemy_hp}
	)
	_reset_enemies(bm)
	await _apply(bm, _card(WAVE, true))
	_check(bm._enemy_hp[0] == 488, "upgraded wave: 6 twice", {"hp": bm._enemy_hp[0]})
	_reset_enemies(bm)
	await bm._phase_hero_pre("joan_of_arc")  # 실제 차례 시작 처리: 이번 차례 회복량을 비운다
	_start_turn(bm, "joan_of_arc")
	await _apply(bm, _card(WAVE))
	_check(
			bm._enemy_hp[0] == 495,
			"the next turn starts without the bonus",
			{"hp": bm._enemy_hp[0]}
	)
	_free(ctx)

	# 성녀의 화염: 체력 8을 잃고, 모든 적 피해 14(1강 17) + 이번 전투에서 바친 체력의 절반 (최대 +20).
	ctx = _battle(["joan_of_arc"], 2)
	bm = ctx.bm
	var flame := _card(FLAME)
	_check(
			bm.estimate_effect_damage(flame.effects[1], "joan_of_arc", 0, flame) == 18,
			"flame preview includes its own sacrifice",
			{"preview": bm.estimate_effect_damage(flame.effects[1], "joan_of_arc", 0, flame)}
	)
	await _apply(bm, flame)
	_check(
			bm.team_mgr.get_current_hp("joan_of_arc") == 92
					and bm._enemy_hp[0] == 482
					and bm._enemy_hp[1] == 482,
			"first flame: lose 8, deal 14 + 4",
			{"hp": bm._enemy_hp, "joan": bm.team_mgr.get_current_hp("joan_of_arc")}
	)
	_check(
			int(bm._hero_status.joan_of_arc.get("sacrifice_bank", 0)) == 8
					and int(bm._sacrificed_battle.get("joan_of_arc", 0)) == 8,
			"the sacrifice still fills the spendable bank and the battle total"
	)
	_reset_enemies(bm)
	bm._hero_status.joan_of_arc["sacrifice_bank"] = 0
	await _apply(bm, _card(FLAME))
	_check(
			bm._enemy_hp[0] == 478,
			"spending the bank does not lower the battle total: 14 + 16/2",
			{"hp": bm._enemy_hp[0]}
	)
	_reset_enemies(bm)
	bm._sacrificed_battle["joan_of_arc"] = 100
	await _apply(bm, _card(FLAME))
	_check(bm._enemy_hp[0] == 466, "the bonus stops at +20", {"hp": bm._enemy_hp[0]})
	_reset_enemies(bm)
	bm._sacrificed_battle["joan_of_arc"] = 12
	await _apply(bm, _card(FLAME, true))
	_check(bm._enemy_hp[0] == 473, "upgraded flame: 17 + 20/2", {"hp": bm._enemy_hp[0]})
	bm.setup_battle(bm._enemies)
	_check(bm._sacrificed_battle.is_empty(), "the sacrificed total ends with the battle")
	_free(ctx)


func _test_genghis() -> void:
	# 기동의 권능: 카드를 낼 때마다 무작위 적에게 피해 1 (1강 2), 차례당 8회.
	var ctx := _battle(["genghis_khan"], 2)
	var bm: Variant = ctx.bm
	_start_turn(bm, "genghis_khan")
	await _apply(bm, _card(MOBILITY))
	_check(
			bm._active_powers.has("power.card_play_ping:genghis_khan") and _lost(bm) == 0,
			"the power card itself does not shoot"
	)
	for _i in range(3):
		await _apply(bm, _plain("genghis_khan", false))
	_check(_lost(bm) == 3, "three cards played: three arrows of 1", {"lost": _lost(bm)})
	for _i in range(9):
		await _apply(bm, _plain("genghis_khan", false))
	_check(
			_lost(bm) == bm.CARD_PING_LIMIT and bm.CARD_PING_LIMIT == 8,
			"at most 8 arrows a turn",
			{"lost": _lost(bm)}
	)
	_start_turn(bm, "genghis_khan")
	await _apply(bm, _plain("genghis_khan", false))
	_check(_lost(bm) == 9, "the count resets on the next turn", {"lost": _lost(bm)})
	_free(ctx)
	ctx = _battle(["genghis_khan", "napoleon"], 1)
	bm = ctx.bm
	_start_turn(bm, "genghis_khan")
	await _apply(bm, _card(MOBILITY, true))
	await _apply(bm, _plain("genghis_khan", false))
	_check(_lost(bm) == 2, "upgraded: 2 per card", {"lost": _lost(bm)})
	_start_turn(bm, "napoleon")
	await _apply(bm, _plain("napoleon", false))
	_check(_lost(bm) == 2, "an ally's cards do not shoot", {"lost": _lost(bm)})
	_free(ctx)

	# 약탈자의 본능: 병사 전원이 즉시 공격. 마킹된 적이 있으면 그 적을 친다. 병사와 마킹은 남는다.
	ctx = _battle(["genghis_khan"], 2)
	bm = ctx.bm
	var soldier: int = bm.combat_literal(bm.TOKEN_DMG_PER_STACK)
	bm._hero_status.genghis_khan = {"tokens": 4}
	bm._enemy_status[1]["marked_by"] = ["genghis_khan"]
	await _apply(bm, _card(INSTINCT))
	_check(
			bm._enemy_hp[0] == 500 and bm._enemy_hp[1] == 500 - 4 * soldier,
			"four soldiers all strike the marked enemy",
			{"hp": bm._enemy_hp, "soldier": soldier}
	)
	_check(
			bm._hero_status.genghis_khan.tokens == 4
					and bm._enemy_status[1].marked_by == ["genghis_khan"],
			"soldiers and the mark both stay"
	)
	_reset_enemies(bm)
	await _apply(bm, _card(INSTINCT))
	_check(
			_lost(bm) == 4 * soldier,
			"without a mark the soldiers pick enemies at random",
			{"lost": _lost(bm)}
	)
	_reset_enemies(bm)
	bm._enemy_status[0]["marked_by"] = ["genghis_khan"]
	await _apply(bm, _card(INSTINCT, true))
	_check(
			bm._enemy_hp[0] == 500 - 4 * (soldier + 1),
			"upgraded: each soldier hits 1 harder",
			{"hp": bm._enemy_hp[0]}
	)
	_reset_enemies(bm)
	bm._hero_status.genghis_khan.tokens = 0
	await _apply(bm, _card(INSTINCT))
	_check(_lost(bm) == 0, "no soldiers: nothing happens")
	_free(ctx)


func _test_massacre_growth() -> void:
	# 학살의 칸: 피해 16 (1강 18). 이 카드로 처치하면 이번 런 동안 피해 +2 (최대 +20).
	var ctx := _battle(["genghis_khan"], 2)
	var bm: Variant = ctx.bm
	var khan := _card(MASSACRE)
	var grew: Array = []
	bm.card_grew.connect(
			func(grown_card: Resource, amount: int) -> void: grew.append([grown_card, amount])
	)
	await _apply(bm, khan)
	_check(
			bm._enemy_hp[0] == 484 and khan.run_bonus == 0 and grew.is_empty(),
			"no kill: 16, no growth and no growth notice",
			{"hp": bm._enemy_hp[0], "grew": grew.size()}
	)
	bm._enemy_hp[0] = 10
	await _apply(bm, khan)
	_check(
			not bm._enemy_alive[0]
					and khan.run_bonus == 2
					and khan.effects[0].value == 18
					and khan.effects[0].upgrade_value == 20,
			"a kill grows the card by 2, upgrade value included",
			{
				"bonus": khan.run_bonus,
				"value": khan.effects[0].value,
				"upgrade": khan.effects[0].upgrade_value,
			}
	)
	_check(
			grew.size() == 1 and grew[0][0] == khan and grew[0][1] == 2,
			"the kill announces the card and the amount it grew",
			{"grew": grew.size()}
	)
	TranslationServer.set_locale("ko")
	_check(
			khan.effects[0].display_text().contains("18"),
			"the card text shows the grown damage",
			{"text": khan.effects[0].display_text()}
	)
	await _apply(bm, khan, 1)
	_check(bm._enemy_hp[1] == 482, "the grown card deals 18", {"hp": bm._enemy_hp[1]})
	khan.run_bonus = 19
	bm._enemy_hp[1] = 1
	await _apply(bm, khan, 1)
	_check(
			khan.run_bonus == 20 and khan.effects[0].value == 19,
			"growth stops at +20",
			{"bonus": khan.run_bonus, "value": khan.effects[0].value}
	)
	_check(
			grew.size() == 2 and grew[1][1] == 1,
			"the last step announces only what was actually added",
			{"grew": grew.size()}
	)
	_free(ctx)

	# 강화와 저장: 자란 양은 강화해도, 저장했다 불러와도 남는다.
	var gm := GM.new()
	var grown := _card(MASSACRE)
	grown.grow_run_bonus(grown.effects[0], 2, 20)
	grown.grow_run_bonus(grown.effects[0], 2, 20)
	gm.upgrade_card(grown)
	_check(
			grown.upgrade_level == 1 and grown.effects[0].value == 22 and grown.run_bonus == 4,
			"upgrading a grown card keeps the growth: 18 + 4",
			{"value": grown.effects[0].value}
	)
	var deck := DM.new()
	var live := {}
	for definition in Catalog.get_all_cards():
		live[definition.card_name] = definition
	var saved_base: Resource = live[MASSACRE].duplicate(true)
	saved_base.grow_run_bonus(saved_base.effects[0], 2, 20)
	var saved_up: Resource = live[MASSACRE].duplicate(true)
	gm.upgrade_card(saved_up)
	saved_up.grow_run_bonus(saved_up.effects[0], 2, 20)
	saved_up.grow_run_bonus(saved_up.effects[0], 2, 20)
	deck.add_card_to_deck(saved_base)
	deck.add_card_to_deck(saved_up)
	deck.add_card_to_deck(live[STEEL].duplicate(true))
	var data: Dictionary = JSON.parse_string(JSON.stringify(deck.to_dict()))
	var loaded := DM.new()
	loaded.from_dict(data)
	var restored: Array = loaded.get_meta_deck()
	_check(
			restored.size() == 3
					and restored[0].run_bonus == 2
					and restored[0].effects[0].value == 18
					and restored[0].effects[0].upgrade_value == 20,
			"a saved run restores the growth",
			{"bonus": restored[0].run_bonus, "value": restored[0].effects[0].value}
	)
	_check(
			restored[1].upgrade_level == 1
					and restored[1].run_bonus == 4
					and restored[1].effects[0].value == 22,
			"a saved upgraded card restores the growth too",
			{"bonus": restored[1].run_bonus, "value": restored[1].effects[0].value}
	)
	_check(
			restored[2].run_bonus == 0
					and restored[2].effects[0].value == live[STEEL].effects[0].value,
			"other cards are untouched"
	)
	data.full_deck[0].erase("run_bonus")
	var old_save := DM.new()
	old_save.from_dict(data)
	_check(
			old_save.get_meta_deck()[0].run_bonus == 0
					and old_save.get_meta_deck()[0].effects[0].value == 16,
			"a save from before this change loads with no growth"
	)
	deck.free()
	loaded.free()
	old_save.free()
	gm.free()


func _test_musashi() -> void:
	# 강철 일격: 피해 8 (1강 10). 대상이 공격을 준비 중이면 14 (1강 17) + 약화 1.
	var ctx := _battle(["musashi"], 2)
	var bm: Variant = ctx.bm
	var steel := _card(STEEL)
	_check(
			bm._enemy_intends_attack(0)
					and bm.estimate_effect_damage(steel.effects[0], "musashi", 0, steel) == 14,
			"preview shows 14 against an attacking enemy"
	)
	await _apply(bm, steel)
	_check(
			bm._enemy_hp[0] == 486 and int(bm._enemy_status[0].get("weak", 0)) == 1,
			"attacking enemy: 14 and weak 1",
			{"hp": bm._enemy_hp[0], "weak": bm._enemy_status[0].get("weak", 0)}
	)
	_check(
			bm.get_intent_display_damage(
					0, bm.get_enemy_current_intents(0)[0]
			) < bm.get_enemy_current_intents(0)[0].value,
			"the weakened attack is smaller"
	)
	var buff := Intent.new()
	buff.action_type = Intent.ActionType.BUFF
	bm._enemies[1].intent_pattern = [buff]
	await _apply(bm, _card(STEEL), 1)
	_check(
			bm._enemy_hp[1] == 492 and int(bm._enemy_status[1].get("weak", 0)) == 0,
			"enemy not attacking: 8 and no weak",
			{"hp": bm._enemy_hp[1]}
	)
	_reset_enemies(bm)
	await _apply(bm, _card(STEEL, true))
	await _apply(bm, _card(STEEL, true), 1)
	_check(
			bm._enemy_hp[0] == 483 and bm._enemy_hp[1] == 490,
			"upgraded: 17 or 10",
			{"hp": bm._enemy_hp}
	)
	_free(ctx)

	# 선풍참: 피해 3을 2회 (1강 4). 이번 차례에 먼저 낸 공격 카드 1장당 1회 더, 최대 4회.
	ctx = _battle(["musashi"], 1)
	bm = ctx.bm
	_start_turn(bm, "musashi")
	await _apply(bm, _card(WHIRLWIND))
	_check(bm._enemy_hp[0] == 494, "first attack of the turn: 2 hits of 3", {"hp": bm._enemy_hp[0]})
	await _apply(bm, _card(WHIRLWIND))
	_check(
			bm._enemy_hp[0] == 485,
			"the first whirlwind counts for the second: 3 hits",
			{"hp": bm._enemy_hp[0]}
	)
	await _apply(bm, _plain("musashi", false))
	await _apply(bm, _card(WHIRLWIND))
	_check(
			bm._enemy_hp[0] == 473,
			"a skill does not count; two attacks before: 4 hits",
			{"hp": bm._enemy_hp[0]}
	)
	await _apply(bm, _card(WHIRLWIND))
	_check(bm._enemy_hp[0] == 461, "never more than 4 hits", {"hp": bm._enemy_hp[0]})
	_start_turn(bm, "musashi")
	_reset_enemies(bm)
	await _apply(bm, _plain("musashi", true, 0))
	await _apply(bm, _card(WHIRLWIND, true))
	_check(
			bm._enemy_hp[0] == 488,
			"upgraded after one attack: 3 hits of 4",
			{"hp": bm._enemy_hp[0]}
	)
	_free(ctx)


func _test_policy() -> void:
	# 봇이 쓸모없는 순간에 내지 않는지만 본다.
	var ctx := _battle(["cleopatra", "genghis_khan"], 2)
	var bm: Variant = ctx.bm
	_start_turn(bm, "cleopatra")
	var plague := _card(PLAGUE)
	plague.owner_id = "cleopatra"
	_check(
			Policy.evaluate(bm, plague, 0, "").score < 0.0,
			"bot does not burst when no enemy is poisoned"
	)
	bm._enemy_status[0]["poison_dmg"] = 12
	bm._enemy_status[0]["poison_dur"] = 3
	_check(Policy.evaluate(bm, plague, 0, "").score > 0.0, "bot bursts when there is poison")
	_start_turn(bm, "genghis_khan")
	var instinct := _card(INSTINCT)
	instinct.owner_id = "genghis_khan"
	_check(
			Policy.evaluate(bm, instinct, 0, "").score < 0.0,
			"bot keeps plunderer's instinct without soldiers"
	)
	bm._hero_status.genghis_khan = {"tokens": 3}
	_check(Policy.evaluate(bm, instinct, 0, "").score > 0.0, "bot plays it with soldiers")
	_free(ctx)
