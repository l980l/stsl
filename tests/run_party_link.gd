extends SceneTree

# 파티 연결 개편 1차 19장(resources/cards/party_link_revision.gd)의 실제 전투 규칙 검사.
# 규칙을 테스트에서 다시 계산하지 않고 BattleManager 를 그대로 돌려 0강·1강 결과를 본다.

const Catalog = preload("res://resources/card_catalog.gd")
const Profile = preload("res://resources/balance/small_number_profile.gd")
const GM = preload("res://autoload/game_manager.gd")
const Fixture = preload("res://tests/test_card_revision_runtime.gd")
const Card = preload("res://resources/card_resource.gd")
const Effect = preload("res://resources/effect_resource.gd")
const Intent = preload("res://resources/intent_resource.gd")
const DM = preload("res://autoload/deck_manager.gd")

const REVISED := [
	"card.napoleon.charge_bugle.name", "card.napoleon.emperors_encirclement.name",
	"card.napoleon.emperors_command.name",
	"card.napoleon.emperors_will.name", "card.napoleon.emperors_legion.name",
	"card.napoleon.conquest_decree.name",
	"card.yi_sun_sin.turtle_power.name", "card.yi_sun_sin.cannon_rhythm.name",
	"card.yi_sun_sin.phoenix.name",
	"card.joan_of_arc.guardian_angel.name", "card.joan_of_arc.crusaders_faith.name",
	"card.genghis_khan.genghis_fury.name", "card.genghis_khan.signal_horn.name",
	"card.genghis_khan.khans_treasury.name", "card.genghis_khan.red_horizon.name",
	"card.musashi.fate_duel.name", "card.musashi.swordsmans_resolve.name",
	"card.musashi.mushin_blade.name",
	"card.cleopatra.poison_purge.name",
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
		push_error("PARTY LINK: " + label + " " + JSON.stringify(details))
		print("  FAIL " + label + " " + JSON.stringify(details))


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_prepare_live_cards()
	_test_data_contract()
	await _test_napoleon_command()
	await _test_napoleon_morale()
	await _test_yi()
	await _test_joan()
	await _test_genghis()
	await _test_musashi()
	await _test_cleopatra()
	print("PARTY LINK: %d passed, %d failed" % [passed, failed])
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


func _plain(owner: String, cost: int, attack: bool, damage: int = 0) -> Resource:
	var card := Card.new()
	card.card_name = "test.plain"
	card.owner_id = owner
	card.cost = cost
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


func _attack_intent(value: int, hits: int = 1) -> Resource:
	var intent := Intent.new()
	intent.action_type = Intent.ActionType.ATTACK
	intent.value = value
	intent.target = Intent.TargetType.ALL
	if hits > 1:
		intent.hit_count = hits
	return intent


func _test_data_contract() -> void:
	var revised: Array = []
	for name in cards:
		if cards[name].base.has_meta("party_link_revision"):
			revised.append(name)
	revised.sort()
	var expected: Array = REVISED.duplicate()
	expected.sort()
	_check(
			revised == expected,
			"exactly the 19 planned cards are revised",
			{"actual": revised.size()}
	)
	_check(Catalog.get_all_cards().size() == 216, "catalog remains 216 cards (no new card)")
	for name in REVISED:
		var entry: Dictionary = cards[name]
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
		for locale in ["ko", "en"]:
			TranslationServer.set_locale(locale)
			for grade in ["base", "upgraded"]:
				for effect in entry[grade].effects:
					var text: String = effect.display_text()
					var hidden: bool = (
							effect.effect_type == Effect.EffectType.BLOCK
							and effect.value == 0
					)
					_check(
							hidden or (text != "" and not text.contains("{") and not text.contains(
									"effect.v3."
							) and not text.contains("power.")),
							"description resolves %s %s %s" % [name, grade, locale],
							{"text": text}
					)
	TranslationServer.set_locale("ko")
	# 이름·그림·희귀도는 그대로: 비용과 종류가 바뀌지 않았는지만 고정한다 (정복 칙령 1강만 비용 0).
	var costs := {
		"card.napoleon.charge_bugle.name": 1,
		"card.napoleon.emperors_encirclement.name": 1,
		"card.napoleon.emperors_command.name": 2,
		"card.napoleon.emperors_will.name": 2,
		"card.napoleon.emperors_legion.name": 1,
		"card.napoleon.conquest_decree.name": 1,
		"card.yi_sun_sin.turtle_power.name": 1,
		"card.yi_sun_sin.cannon_rhythm.name": 2,
		"card.yi_sun_sin.phoenix.name": 2,
		"card.joan_of_arc.guardian_angel.name": 1,
		"card.joan_of_arc.crusaders_faith.name": 1,
		"card.genghis_khan.genghis_fury.name": 1,
		"card.genghis_khan.signal_horn.name": 2,
		"card.genghis_khan.khans_treasury.name": 1,
		"card.genghis_khan.red_horizon.name": 1,
		"card.musashi.fate_duel.name": 2,
		"card.musashi.swordsmans_resolve.name": 1,
		"card.musashi.mushin_blade.name": 0,
		"card.cleopatra.poison_purge.name": 2,
	}
	for name in costs:
		_check(
				cards[name].base.cost == costs[name]
						and cards[name].base.rarity == cards[name].legacy.rarity,
				"cost and rarity kept " + name
		)
	_check(
			cards["card.napoleon.conquest_decree.name"].upgraded.cost == 0,
			"conquest decree upgrade costs 0"
	)
	_check(
			cards["card.napoleon.emperors_command.name"].base.is_innate,
			"emperor's command stays innate"
	)
	_check(cards["card.musashi.mushin_blade.name"].base.is_ethereal, "mushin blade stays ethereal")
	_check(
			cards["card.yi_sun_sin.phoenix.name"].base.is_retain
					and cards["card.yi_sun_sin.phoenix.name"].base.is_exhaust,
			"phoenix is retained and exhausts"
	)
	_check(
			cards["card.genghis_khan.genghis_fury.name"].base.is_exhaust
					and cards["card.genghis_khan.red_horizon.name"].base.is_exhaust,
			"genghis exhaust cards still exhaust"
	)


func _test_napoleon_command() -> void:
	# 진격 나팔: 사기 1을 써서 고른 아군의 다음 공격 비용 -1 (그 아군의 다음 차례에 적용).
	var ctx := _battle(["napoleon", "musashi", "yi_sun_sin"])
	var bm: Variant = ctx.bm
	bm._current_actor_id = "hero:napoleon"
	bm._hero_status.napoleon = {"morale": 1}
	await _apply(bm, _card("card.napoleon.charge_bugle.name"), 0, "musashi")
	_check(
			bm._hero_status.napoleon.morale == 1,
			"bugle spends 1 morale then gains 1",
			{"morale": bm._hero_status.napoleon.morale}
	)
	_check(
			int(
					bm._active_powers.get(
							"power.queued_attack_discount:musashi", {}
					).get("value", 0)
			) == 1,
			"bugle queues the discount on the chosen ally"
	)
	_check(
			bm.deck_mgr._heroes.napoleon.attack_cost_reduction == 0,
			"bugle gives nothing to napoleon when an ally is chosen"
	)
	_start_turn(bm, "musashi")
	var attack := _plain("musashi", 2, true, 5)
	var skill := _plain("musashi", 2, false, 5)
	bm.deck_mgr._heroes.musashi.hand.append_array([attack, skill])
	_check(
			bm.deck_mgr.get_effective_cost("musashi", attack) == 1
					and bm.deck_mgr.get_effective_cost("musashi", skill) == 2,
			"ally's next attack costs 1 less, skills do not"
	)
	_check(
			not bm._active_powers.has("power.queued_attack_discount:musashi"),
			"queued discount is consumed at the ally's turn start"
	)
	bm._current_actor_id = "hero:napoleon"
	bm._hero_status.napoleon = {"morale": 0}
	await _apply(bm, _card("card.napoleon.charge_bugle.name", true), 0, "yi_sun_sin")
	_check(
			not bm._active_powers.has("power.queued_attack_discount:yi_sun_sin")
					and bm._hero_status.napoleon.morale == 2,
			"no morale: no discount, upgraded bugle still gains 2"
	)
	bm._hero_status.napoleon = {"morale": 1}
	await _apply(bm, _card("card.napoleon.charge_bugle.name"), 0, "napoleon")
	_check(
			bm.deck_mgr._heroes.napoleon.attack_cost_reduction == 1
					and not bm._active_powers.has("power.queued_attack_discount:napoleon"),
			"choosing yourself discounts your next attack this turn"
	)
	_free(ctx)

	# 황제의 포위령: 고른 아군의 다음 카드 비용 0.
	ctx = _battle(["napoleon", "musashi"])
	bm = ctx.bm
	bm._current_actor_id = "hero:napoleon"
	await _apply(bm, _card("card.napoleon.emperors_encirclement.name"), 0, "musashi")
	_check(
			bm.get_hero_block("napoleon") == 5
					and bm._active_powers.has("power.queued_card_free:musashi"),
			"encirclement blocks 5 and queues a free card"
	)
	_start_turn(bm, "musashi")
	var first := _plain("musashi", 3, false, 5)
	var second := _plain("musashi", 2, false, 5)
	bm.deck_mgr._heroes.musashi.hand.append_array([first, second])
	_check(bm.deck_mgr.get_effective_cost("musashi", first) == 0, "ally's first card costs 0")
	bm.deck_mgr.play_card(first)
	_check(
			bm.deck_mgr.get_energy("musashi") == DM.MAX_ENERGY
					and bm.deck_mgr.get_effective_cost("musashi", second) == 2,
			"only one card is free"
	)
	bm._hero_block.napoleon = 0
	bm._current_actor_id = "hero:napoleon"
	await _apply(bm, _card("card.napoleon.emperors_encirclement.name", true), 0, "napoleon")
	_check(
			bm.get_hero_block("napoleon") == 7 and bm.deck_mgr.get_effective_cost(
					"napoleon", _plain("napoleon", 3, false)
			) == 0,
			"upgraded encirclement blocks 7; self target frees the next card now"
	)
	_free(ctx)

	# 황제의 명령: 모든 적 피해 + 다른 아군의 다음 차례 에너지 +1 (겹치면 더해진다).
	ctx = _battle(["napoleon", "musashi", "yi_sun_sin"], 2)
	bm = ctx.bm
	bm._current_actor_id = "hero:napoleon"
	await _apply(bm, _card("card.napoleon.emperors_command.name"))
	_check(
			bm._enemy_hp[0] == 492 and bm._enemy_hp[1] == 492,
			"command deals 8 to all",
			{"hp": bm._enemy_hp}
	)
	_check(
			int(bm._active_powers.get("power.queued_energy:musashi", {}).get("value", 0)) == 1
					and int(
							bm._active_powers.get(
									"power.queued_energy:yi_sun_sin", {}
							).get("value", 0)
					) == 1
					and not bm._active_powers.has("power.queued_energy:napoleon"),
			"command queues energy for the other allies only"
	)
	_check(not bm._hero_status.napoleon.has("morale"), "command no longer gives morale")
	await _apply(bm, _card("card.napoleon.emperors_command.name", true))
	_check(bm._enemy_hp[0] == 482, "upgraded command deals 10", {"hp": bm._enemy_hp[0]})
	_start_turn(bm, "musashi")
	_check(
			bm.deck_mgr.get_energy("musashi") == DM.MAX_ENERGY + 2
					and not bm._active_powers.has("power.queued_energy:musashi"),
			"queued energy stacks and is spent at turn start",
			{"energy": bm.deck_mgr.get_energy("musashi")}
	)
	_start_turn(bm, "musashi")
	_check(bm.deck_mgr.get_energy("musashi") == DM.MAX_ENERGY, "the bonus lasts one turn only")
	_free(ctx)


func _test_napoleon_morale() -> void:
	# 황제의 의지: 내 차례에 사기를 소비할 때마다 카드 1장 (차례당 2회, 1강 3회).
	for upgraded in [false, true]:
		var ctx := _battle(["napoleon", "musashi"])
		var bm: Variant = ctx.bm
		bm._current_actor_id = "hero:napoleon"
		bm._turn_effect_uses.napoleon = {}
		for i in range(6):
			bm.deck_mgr._heroes.napoleon.draw.append(_plain("napoleon", 1, false, 5))
		await _apply(bm, _card("card.napoleon.emperors_will.name", upgraded))
		_check(
				bm.deck_mgr.get_hand("napoleon").is_empty(),
				"emperor's will draws nothing when played"
		)
		bm._hero_status.napoleon = {"morale": 6}
		for i in range(4):
			bm._spend_hero_resource("napoleon", "morale", 1)
		_check(
				bm.deck_mgr.get_hand("napoleon").size() == (3 if upgraded else 2),
				"will draws once per spend up to the turn limit",
				{"hand": bm.deck_mgr.get_hand("napoleon").size(), "upgraded": upgraded}
		)
		bm._spend_hero_resource("napoleon", "morale", 0)
		bm._turn_effect_uses.napoleon = {}
		bm._current_actor_id = "hero:musashi"
		bm._spend_hero_resource("napoleon", "morale", 1)
		_check(
				bm.deck_mgr.get_hand("napoleon").size() == (3 if upgraded else 2),
				"will does not draw outside napoleon's turn"
		)
		_free(ctx)

	# 황제의 군단: 차례 시작 때 병사 3명 이상이면 사기 1 (1강 2).
	var ctx2 := _battle(["napoleon", "musashi"])
	var bm2: Variant = ctx2.bm
	bm2._current_actor_id = "hero:napoleon"
	await _apply(bm2, _card("card.napoleon.emperors_legion.name"))
	_check(
			team_hp(bm2, "napoleon") == 100 and not bm2._hero_status.napoleon.has("morale"),
			"legion no longer costs HP or gives morale on play"
	)
	bm2._hero_status.napoleon = {"tokens": 2}
	_start_turn(bm2, "napoleon")
	_check(int(bm2._hero_status.napoleon.get("morale", 0)) == 0, "two soldiers: no morale")
	bm2._hero_status.napoleon["tokens"] = 3
	_start_turn(bm2, "napoleon")
	_check(int(bm2._hero_status.napoleon.get("morale", 0)) == 1, "three soldiers: morale 1")
	await _apply(bm2, _card("card.napoleon.emperors_legion.name", true))
	_start_turn(bm2, "napoleon")
	_check(
			int(bm2._hero_status.napoleon.get("morale", 0)) == 3,
			"upgraded legion gives 2",
			{"morale": bm2._hero_status.napoleon.get("morale", 0)}
	)
	_start_turn(bm2, "musashi")
	_check(
			int(bm2._hero_status.napoleon.get("morale", 0)) == 3,
			"legion only triggers on napoleon's turn"
	)
	_free(ctx2)

	# 정복 칙령: 차례를 끝낼 때 남은 사기 1당 방어 2 (사기 5까지).
	var ctx3 := _battle(["napoleon", "musashi"])
	var bm3: Variant = ctx3.bm
	bm3._current_actor_id = "hero:napoleon"
	await _apply(bm3, _card("card.napoleon.conquest_decree.name"))
	_check(bm3.get_hero_block("napoleon") == 0, "decree gives no block on play")
	bm3._hero_status.napoleon = {"morale": 3}
	bm3._trigger_active_powers("player_turn_end", {"hero_id": "napoleon"})
	_check(
			bm3.get_hero_block("napoleon") == 6,
			"three morale: block 6",
			{"block": bm3.get_hero_block("napoleon")}
	)
	bm3._hero_block.napoleon = 0
	bm3._hero_status.napoleon = {"morale": 9}
	bm3._trigger_active_powers("player_turn_end", {"hero_id": "napoleon"})
	_check(
			bm3.get_hero_block("napoleon") == 10 and bm3._hero_status.napoleon.morale == 9,
			"counts at most five morale and does not spend it",
			{"block": bm3.get_hero_block("napoleon")}
	)
	bm3._hero_block.napoleon = 0
	bm3._trigger_active_powers("player_turn_end", {"hero_id": "musashi"})
	bm3._trigger_active_powers("player_turn_start", {"hero_id": "napoleon"})
	_check(
			bm3.get_hero_block("napoleon") == 0,
			"decree triggers only at the end of napoleon's own turn"
	)
	_free(ctx3)


func team_hp(bm, hero_id: String) -> int:
	return bm.team_mgr.get_current_hp(hero_id)


func _test_yi() -> void:
	# 거북의 권능: 적 공격 뒤 남은 방어의 절반이 남는다.
	var ctx := _battle(["yi_sun_sin"])
	var bm: Variant = ctx.bm
	bm._hero_block.yi_sun_sin = 10
	await bm._execute_intent(0, _attack_intent(4))
	_check(
			bm.get_hero_block("yi_sun_sin") == 0 and team_hp(bm, "yi_sun_sin") == 100,
			"without the power leftover block is lost"
	)
	bm._current_actor_id = "hero:yi_sun_sin"
	await _apply(bm, _card("card.yi_sun_sin.turtle_power.name"))
	_check(bm.get_hero_block("yi_sun_sin") == 0, "base turtle power gives no block on play")
	bm._hero_block.yi_sun_sin = 10
	await bm._execute_intent(0, _attack_intent(4))
	_check(
			bm.get_hero_block("yi_sun_sin") == 3,
			"half of the leftover 6 remains",
			{"block": bm.get_hero_block("yi_sun_sin")}
	)
	await bm._execute_intent(0, _attack_intent(1))
	_check(
			bm.get_hero_block("yi_sun_sin") == 1,
			"kept block halves again after the next attack",
			{"block": bm.get_hero_block("yi_sun_sin")}
	)
	bm._hero_block.yi_sun_sin = 0
	await _apply(bm, _card("card.yi_sun_sin.turtle_power.name", true))
	_check(bm.get_hero_block("yi_sun_sin") == 6, "upgraded turtle power also blocks 6 on play")
	_free(ctx)

	# 거북의 권능은 이순신 방어에만 적용된다.
	ctx = _battle(["yi_sun_sin", "napoleon"])
	bm = ctx.bm
	bm._current_actor_id = "hero:yi_sun_sin"
	await _apply(bm, _card("card.yi_sun_sin.turtle_power.name"))
	bm._hero_block.yi_sun_sin = 8
	bm._hero_block.napoleon = 8
	await bm._execute_intent(0, _attack_intent(2))
	_check(
			bm.get_hero_block("yi_sun_sin") == 3 and bm.get_hero_block("napoleon") == 0,
			"only yi keeps block",
			{"yi": bm.get_hero_block("yi_sun_sin"), "napoleon": bm.get_hero_block("napoleon")}
	)

	# 포격 리듬: 아군이 공격을 방어로 전부 막으면 그 적에게 피해 6 (적 행동당 1회).
	await _apply(bm, _card("card.yi_sun_sin.cannon_rhythm.name"))
	bm._hero_block.yi_sun_sin = 10
	bm._hero_block.napoleon = 10
	var before: int = bm._enemy_hp[0]
	await bm._execute_intent(0, _attack_intent(4))
	_check(
			before - bm._enemy_hp[0] == 6,
			"full block counters for 6 once even when two allies block",
			{"dealt": before - bm._enemy_hp[0]}
	)
	bm._hero_block.yi_sun_sin = 2
	bm._hero_block.napoleon = 2
	before = bm._enemy_hp[0]
	await bm._execute_intent(0, _attack_intent(9))
	_check(before == bm._enemy_hp[0], "a partly blocked attack does not counter")
	bm._hero_block.yi_sun_sin = 0
	bm._hero_block.napoleon = 0
	before = bm._enemy_hp[0]
	await bm._execute_intent(0, _attack_intent(3))
	_check(before == bm._enemy_hp[0], "an unblocked attack does not counter")
	await _apply(bm, _card("card.yi_sun_sin.cannon_rhythm.name", true))
	bm._hero_block.yi_sun_sin = 10
	bm._hero_block.napoleon = 10
	before = bm._enemy_hp[0]
	await bm._execute_intent(0, _attack_intent(4))
	_check(
			before - bm._enemy_hp[0] == 8,
			"upgraded rhythm counters for 8",
			{"dealt": before - bm._enemy_hp[0]}
	)
	_free(ctx)

	# 불사조: 손에 든 채 쓰러질 피해를 받으면 체력 40%로 버틴다. 한 번뿐.
	for upgraded in [false, true]:
		ctx = _battle(["yi_sun_sin", "napoleon"])
		bm = ctx.bm
		var phoenix := _card("card.yi_sun_sin.phoenix.name", upgraded)
		bm.deck_mgr._heroes.yi_sun_sin.hand.append(phoenix)
		bm.deck_mgr.end_hero_turn("yi_sun_sin")
		_check(
				bm.deck_mgr.get_hand("yi_sun_sin").has(phoenix),
				"phoenix stays in hand after the turn ends"
		)
		bm._deal_damage_to_hero("yi_sun_sin", 300.0, "", false, 0)
		_check(
				bm.team_mgr.is_alive("yi_sun_sin")
						and team_hp(bm, "yi_sun_sin") == (50 if upgraded else 40),
				"phoenix in hand prevents the defeat",
				{"hp": team_hp(bm, "yi_sun_sin")}
		)
		_check(
				not bm.deck_mgr.get_hand("yi_sun_sin").has(phoenix)
						and bm.deck_mgr._heroes.yi_sun_sin.exhaust.has(phoenix),
				"phoenix is exhausted when it triggers"
		)
		_check(bm.is_battle_active, "battle goes on")
		bm._deal_damage_to_hero("yi_sun_sin", 300.0, "", false, 0)
		_check(not bm.team_mgr.is_alive("yi_sun_sin"), "the second lethal hit defeats yi")
		_free(ctx)
	ctx = _battle(["yi_sun_sin", "napoleon"])
	bm = ctx.bm
	var held := _card("card.yi_sun_sin.phoenix.name")
	bm.deck_mgr._heroes.yi_sun_sin.hand.append(held)
	bm._deal_damage_to_hero("napoleon", 300.0, "", false, 0)
	_check(
			not bm.team_mgr.is_alive("napoleon") and bm.deck_mgr.get_hand("yi_sun_sin").has(held),
			"phoenix protects only the hero holding it"
	)
	bm.deck_mgr._heroes.yi_sun_sin.hand.clear()
	bm.team_mgr._hero_hp.yi_sun_sin = 30
	bm._current_actor_id = "hero:yi_sun_sin"
	await _apply(bm, _card("card.yi_sun_sin.phoenix.name"))
	_check(
			team_hp(bm, "yi_sun_sin") == 42,
			"playing phoenix heals 12",
			{"hp": team_hp(bm, "yi_sun_sin")}
	)
	bm.team_mgr._hero_hp.yi_sun_sin = 30
	await _apply(bm, _card("card.yi_sun_sin.phoenix.name", true))
	_check(
			team_hp(bm, "yi_sun_sin") == 44,
			"upgraded phoenix heals 14",
			{"hp": team_hp(bm, "yi_sun_sin")}
	)
	_free(ctx)


func _test_joan() -> void:
	# 수호 천사: 넘친 회복량만큼 그 아군에게 방어 (차례당 최대 6, 1강 8).
	for upgraded in [false, true]:
		var ctx := _battle(["joan_of_arc", "napoleon"])
		var bm: Variant = ctx.bm
		bm._current_actor_id = "hero:joan_of_arc"
		await _apply(bm, _card("card.joan_of_arc.guardian_angel.name", upgraded))
		bm.team_mgr._hero_hp.napoleon = 99
		bm._heal_hero_safe("napoleon", 4)
		_check(
				team_hp(bm, "napoleon") == 100 and bm.get_hero_block("napoleon") == 3,
				"overflow of 3 becomes block",
				{"block": bm.get_hero_block("napoleon")}
		)
		bm._heal_hero_safe("joan_of_arc", 9)
		var cap: int = 8 if upgraded else 6
		_check(
				bm.get_hero_block("joan_of_arc") == cap - 3,
				"the turn cap is shared",
				{"block": bm.get_hero_block("joan_of_arc"), "cap": cap}
		)
		bm._heal_hero_safe("napoleon", 5)
		_check(bm.get_hero_block("napoleon") == 3, "nothing beyond the cap")
		bm._overheal_block_turn = 0
		bm.team_mgr._hero_hp.napoleon = 50
		bm._heal_hero_safe("napoleon", 5)
		_check(
				team_hp(bm, "napoleon") == 55 and bm.get_hero_block("napoleon") == 3,
				"a heal that fits gives no block"
		)
		_free(ctx)

	# 십자군의 신앙: 아군이 취약한 적을 칠 때마다 체력이 가장 낮은 아군 회복 2 (차례당 3회).
	var ctx2 := _battle(["joan_of_arc", "napoleon", "musashi"])
	var bm2: Variant = ctx2.bm
	bm2._current_actor_id = "hero:joan_of_arc"
	await _apply(bm2, _card("card.joan_of_arc.crusaders_faith.name"))
	_check(
			bm2._hero_strength("joan_of_arc") == 0 and team_hp(bm2, "joan_of_arc") == 100,
			"faith no longer adds strength"
	)
	bm2.team_mgr._hero_hp.musashi = 40
	bm2.team_mgr._hero_hp.napoleon = 70
	bm2._current_actor_id = "hero:napoleon"
	await _apply(bm2, _plain("napoleon", 1, true, 5))
	_check(team_hp(bm2, "musashi") == 40, "hitting a non-vulnerable enemy heals nobody")
	bm2._enemy_status[0]["vulnerable"] = 9
	for i in range(5):
		await _apply(bm2, _plain("napoleon", 1, true, 5))
	_check(
			team_hp(bm2, "musashi") == 46 and team_hp(bm2, "napoleon") == 70,
			"heals the lowest ally 2, three times a turn",
			{"musashi": team_hp(bm2, "musashi")}
	)
	bm2._vulnerable_heal_hits = 0
	await _apply(bm2, _card("card.joan_of_arc.crusaders_faith.name", true))
	await _apply(bm2, _plain("napoleon", 1, true, 5))
	_check(
			team_hp(bm2, "musashi") == 49,
			"upgraded faith heals 3",
			{"musashi": team_hp(bm2, "musashi")}
	)
	_free(ctx2)


func _test_genghis() -> void:
	# 징기스의 분노: 이번 차례 낸 카드 1장당 모든 적 피해 3 (1강 4).
	var ctx := _battle(["genghis_khan", "napoleon"], 2)
	var bm: Variant = ctx.bm
	bm._current_actor_id = "hero:genghis_khan"
	bm.deck_mgr._heroes.genghis_khan.cards_played_this_turn = 4
	var fury := _card("card.genghis_khan.genghis_fury.name")
	_check(
			bm.estimate_effect_damage(fury.effects[0], "genghis_khan", 0, fury) == 15,
			"hand preview counts this card too",
			{"preview": bm.estimate_effect_damage(fury.effects[0], "genghis_khan", 0, fury)}
	)
	await _apply(bm, fury)
	_check(
			bm._enemy_hp[0] == 488 and bm._enemy_hp[1] == 488,
			"four cards played: 12 to all",
			{"hp": bm._enemy_hp}
	)
	bm.deck_mgr._heroes.genghis_khan.cards_played_this_turn = 1
	await _apply(bm, _card("card.genghis_khan.genghis_fury.name", true))
	_check(bm._enemy_hp[0] == 484, "upgraded fury alone: 4", {"hp": bm._enemy_hp[0]})

	# 신호 나팔: 카드 2장 + 임시 급습 1장.
	for i in range(5):
		bm.deck_mgr._heroes.genghis_khan.draw.append(_plain("genghis_khan", 1, false, 5))
	var deck_before: int = bm.deck_mgr.get_full_deck().size()
	await _apply(bm, _card("card.genghis_khan.signal_horn.name"))
	var hand: Array = bm.deck_mgr.get_hand("genghis_khan")
	var raids: Array = hand.filter(
			func(card: Resource) -> bool:
				return card.card_name == "card.genghis_khan.swift_raid.name"
	)
	_check(
			hand.size() == 3 and raids.size() == 1,
			"horn draws 2 and adds one swift raid",
			{"hand": hand.size(), "raids": raids.size()}
	)
	_check(
			raids.size() == 1
					and raids[0].is_exhaust
					and raids[0].is_ethereal
					and raids[0].cost == 0
					and DM.is_temp_card(raids[0]),
			"the created raid is free, exhausts and is ethereal"
	)
	_check(
			bm.deck_mgr.get_full_deck().size() == deck_before,
			"the created card is not part of the deck"
	)
	_check(not bm._hero_status.genghis_khan.has("morale"), "horn no longer gives morale")
	if raids.size() == 1:
		await _apply(bm, raids[0], 0)
		_check(
				bm._enemy_hp[0] == 482,
				"the created raid deals its 2 damage",
				{"hp": bm._enemy_hp[0]}
		)
	# 시뮬레이션은 도감을 옛 단위(×10)로 읽으면서 작은 수 전투를 돌린다: 만든 카드도 전투와 같은 단위여야 한다.
	OS.set_environment("STSL_LEGACY_COMBAT", "1")
	bm.deck_mgr._heroes.genghis_khan.hand.clear()
	bm._add_generated_card("genghis_khan", "card.genghis_khan.swift_raid.name", 1)
	OS.set_environment("STSL_LEGACY_COMBAT", "0")
	var harness_raid: Resource = bm.deck_mgr.get_hand("genghis_khan")[0]
	# 0번 적은 앞의 급습으로 취약해졌으므로 1번 적에게 쓴다.
	var raid_before: int = bm._enemy_hp[1]
	await _apply(bm, harness_raid, 1)
	_check(
			raid_before - bm._enemy_hp[1] == 2,
			"a raid created under the simulation harness uses battle units",
			{"dealt": raid_before - bm._enemy_hp[1]}
	)
	# 만든 카드는 버려져도 버린 더미로 가지 않는다 (다시 섞여 돌아오면 안 된다).
	bm._add_generated_card("genghis_khan", "card.genghis_khan.swift_raid.name", 1)
	var thrown: Resource = bm.deck_mgr.get_hand("genghis_khan").back()
	bm.deck_mgr.discard_card(thrown)
	_check(
			not bm.deck_mgr._heroes.genghis_khan.discard.has(thrown)
					and bm.deck_mgr._heroes.genghis_khan.exhaust.has(thrown),
			"a discarded created card leaves the battle"
	)
	bm.deck_mgr.end_hero_turn("genghis_khan")
	bm.deck_mgr.consolidate_for_battle()
	var leaked: Array = bm.deck_mgr._heroes.genghis_khan.draw.filter(
			func(card: Resource) -> bool: return DM.is_temp_card(card)
	)
	_check(leaked.is_empty(), "created cards are gone after the battle")
	for i in range(5):
		bm.deck_mgr._heroes.genghis_khan.draw.append(_plain("genghis_khan", 1, false, 5))
	bm.deck_mgr._heroes.genghis_khan.hand.clear()
	await _apply(bm, _card("card.genghis_khan.signal_horn.name", true))
	_check(
			bm.deck_mgr.get_hand("genghis_khan").size() == 4,
			"upgraded horn draws 3 and adds one raid",
			{"hand": bm.deck_mgr.get_hand("genghis_khan").size()}
	)

	# 칸의 보고: 방어 3 + 다음 내 차례 에너지 +1.
	await _apply(bm, _card("card.genghis_khan.khans_treasury.name"))
	_check(
			bm.get_hero_block("genghis_khan") == 3
					and int(
							bm._active_powers.get(
									"power.queued_energy:genghis_khan", {}
							).get("value", 0)
					) == 1
					and not bm._hero_status.genghis_khan.has("morale"),
			"treasury blocks 3 and queues 1 energy instead of morale"
	)
	_start_turn(bm, "genghis_khan")
	_check(
			bm.deck_mgr.get_energy("genghis_khan") == DM.MAX_ENERGY + 1,
			"next turn starts with 4 energy"
	)
	bm._hero_block.genghis_khan = 0
	await _apply(bm, _card("card.genghis_khan.khans_treasury.name", true))
	_check(bm.get_hero_block("genghis_khan") == 5, "upgraded treasury blocks 5")
	_free(ctx)

	# 붉은 지평선: 피해 뒤 대상 체력이 절반 이하(처치 포함)면 드로우.
	ctx = _battle(["genghis_khan", "napoleon"], 2)
	bm = ctx.bm
	bm._current_actor_id = "hero:genghis_khan"
	for i in range(9):
		bm.deck_mgr._heroes.genghis_khan.draw.append(_plain("genghis_khan", 1, false, 5))
	await _apply(bm, _card("card.genghis_khan.red_horizon.name"), 0)
	_check(
			bm._enemy_hp[0] == 489 and bm.deck_mgr.get_hand("genghis_khan").is_empty(),
			"healthy target: 11 damage, no draw"
	)
	bm._enemy_hp[0] = 261
	await _apply(bm, _card("card.genghis_khan.red_horizon.name"), 0)
	_check(
			bm._enemy_hp[0] == 250 and bm.deck_mgr.get_hand("genghis_khan").size() == 2,
			"the hit itself can bring the target to half: draw 2",
			{"hp": bm._enemy_hp[0], "hand": bm.deck_mgr.get_hand("genghis_khan").size()}
	)
	bm._enemy_hp[1] = 5
	await _apply(bm, _card("card.genghis_khan.red_horizon.name", true), 1)
	_check(
			not bm._enemy_alive[1] and bm.deck_mgr.get_hand("genghis_khan").size() == 5,
			"a kill also counts; upgraded draws 3",
			{"hand": bm.deck_mgr.get_hand("genghis_khan").size()}
	)
	_free(ctx)


func _test_musashi() -> void:
	# 운명의 결투: 결투 중에는 '적이 1명' 조건을 채운 것으로 본다 (그 영웅에게만).
	var ctx := _battle(["musashi", "napoleon"], 2)
	var bm: Variant = ctx.bm
	bm._current_actor_id = "hero:musashi"
	var probe := _plain("musashi", 1, true, 5)
	var other := _plain("napoleon", 1, true, 5)
	_check(
			not bm._evaluate_condition("enemy_count_1", probe)
					and bm._evaluate_condition("not_enemy_count_1", probe),
			"two enemies: the solo condition is not met"
	)
	await _apply(bm, _card("card.musashi.fate_duel.name"), 0)
	_check(int(bm._enemy_status[0].get("duel_lock", 0)) == 3, "duel still locks for 3 enemy turns")
	_check(
			bm._evaluate_condition("enemy_count_1", probe)
					and not bm._evaluate_condition("not_enemy_count_1", probe),
			"while dueling the solo condition counts as met"
	)
	_check(
			not bm._evaluate_condition("enemy_count_1", other),
			"an ally who is not dueling gets nothing"
	)
	var solo := Card.new()
	solo.owner_id = "musashi"
	solo.card_type = Card.CardType.ATTACK
	solo.combat_unit_version = 2
	var solo_effect := Effect.new()
	solo_effect.effect_type = Effect.EffectType.CONDITIONAL_DMG
	solo_effect.value = 4
	solo_effect.bonus_value = 10
	solo_effect.target = "SINGLE"
	solo_effect.status_type = "enemy_count_1"
	solo_effect.damage_type = "slash"
	solo.effects = [solo_effect]
	await _apply(bm, solo, 1)
	_check(
			bm._enemy_hp[1] == 490,
			"a solo-condition card hits for its bonus on a non-duel enemy too",
			{"hp": bm._enemy_hp[1]}
	)
	bm._enemy_status[0]["duel_lock"] = 0
	await _apply(bm, solo, 1)
	_check(
			bm._enemy_hp[1] == 486,
			"once the duel ends the condition needs one enemy again",
			{"hp": bm._enemy_hp[1]}
	)
	await _apply(bm, _card("card.musashi.fate_duel.name", true), 0)
	_check(int(bm._enemy_status[0].get("duel_lock", 0)) == 4, "upgraded duel lasts 4")
	_free(ctx)

	# 검사의 결의: 매 차례 첫 공격 카드 피해 +50% (1강 +75%).
	for upgraded in [false, true]:
		ctx = _battle(["musashi", "napoleon"])
		bm = ctx.bm
		_start_turn(bm, "musashi")
		await _apply(bm, _card("card.musashi.swordsmans_resolve.name", upgraded))
		_check(bm._hero_strength("musashi") == 0, "resolve no longer adds strength")
		var first := _plain("musashi", 1, true, 20)
		var boosted: int = 35 if upgraded else 30
		_check(
				bm.estimate_effect_damage(first.effects[0], "musashi", 0, first) == boosted,
				"hand preview shows the first-attack bonus",
				{"preview": bm.estimate_effect_damage(first.effects[0], "musashi", 0, first)}
		)
		_check(
				bm.estimate_effect_damage(first.effects[0], "musashi", 0) == 20,
				"without the card the estimate stays plain"
		)
		await _apply(bm, first)
		_check(
				500 - bm._enemy_hp[0] == boosted,
				"first attack card is boosted",
				{"dealt": 500 - bm._enemy_hp[0]}
		)
		var second := _plain("musashi", 1, true, 20)
		_check(
				bm.estimate_effect_damage(second.effects[0], "musashi", 0, second) == 20,
				"preview drops once an attack was played"
		)
		await _apply(bm, second)
		await _apply(bm, first)
		_check(
				500 - bm._enemy_hp[0] == boosted + 40,
				"later attacks, and the same card again, are not boosted",
				{"dealt": 500 - bm._enemy_hp[0]}
		)
		bm._enemy_hp[0] = 500
		_start_turn(bm, "musashi")
		var skill := _plain("musashi", 1, false, 5)
		await _apply(bm, skill)
		await _apply(bm, _plain("musashi", 1, true, 20))
		_check(
				500 - bm._enemy_hp[0] == boosted,
				"next turn's first attack is boosted again, skills do not use it up",
				{"dealt": 500 - bm._enemy_hp[0]}
		)
		_free(ctx)

	# 검사의 결의는 무사시의 모든 공격 카드에 닿아야 한다 (옛 효과 종류로 만든 카드 포함).
	for name in cards:
		var source: Resource = cards[name].base
		if source.owner_id != "musashi" or source.card_type != Card.CardType.ATTACK:
			continue
		var dealt: Array = []
		for with_power in [false, true]:
			ctx = _battle(["musashi", "napoleon"])
			bm = ctx.bm
			_start_turn(bm, "musashi")
			bm._hero_block.musashi = 20
			for i in range(4):
				bm.deck_mgr._heroes.musashi.hand.append(_plain("musashi", 1, false, 5))
			if with_power:
				bm._register_power("power.first_attack_bonus", "musashi", 50, {})
			await _apply(bm, _card(name), 0)
			await process_frame
			dealt.append(500 - bm._enemy_hp[0])
			_free(ctx)
		_check(
				dealt[0] > 0 and dealt[1] > dealt[0],
				"first-attack bonus reaches " + name,
				{"plain": dealt[0], "boosted": dealt[1]}
		)

	# 무심검: 카드 효과로 손에서 버려지면 비용 없이 발동.
	ctx = _battle(["musashi", "napoleon"], 2)
	bm = ctx.bm
	_start_turn(bm, "musashi")
	bm.deck_mgr._heroes.musashi.hand.clear()
	bm._enemy_hp[1] = 300
	var blade := _card("card.musashi.mushin_blade.name")
	var filler := _plain("musashi", 1, false, 5)
	bm.deck_mgr._heroes.musashi.hand.append_array([blade, filler])
	bm._trigger_discard_pick(0, 0, "musashi", true)
	bm.resolve_pending_discard_pick(blade)
	await process_frame
	_check(
			bm._enemy_hp[1] == 297 and bm._enemy_hp[0] == 500,
			"discarded with cards left: 3 damage to the lowest-HP enemy",
			{"hp": bm._enemy_hp}
	)
	_check(
			bm.deck_mgr._heroes.musashi.discard.has(blade)
					and not bm.deck_mgr.get_hand("musashi").has(blade),
			"the blade is in the discard pile"
	)
	_check(
			bm.deck_mgr.get_energy("musashi") == DM.MAX_ENERGY
					and bm.deck_mgr.get_cards_played_this_turn("musashi") == 0,
			"it costs nothing and is not a played card"
	)
	bm.deck_mgr._heroes.musashi.discard.clear()
	bm.deck_mgr._heroes.musashi.hand.clear()
	var blade_up := _card("card.musashi.mushin_blade.name", true)
	bm.deck_mgr._heroes.musashi.hand.append(blade_up)
	bm._trigger_discard_pick(0, 0, "musashi", true)
	bm.resolve_pending_discard_pick(blade_up)
	await process_frame
	_check(
			bm._enemy_hp[1] == 285,
			"discarded as the last card: the empty-hand 12 of the upgrade",
			{"hp": bm._enemy_hp[1]}
	)
	bm.deck_mgr._heroes.musashi.hand.append(filler)
	bm._trigger_discard_pick(0, 0, "musashi", true)
	bm.resolve_pending_discard_pick(filler)
	await process_frame
	_check(
			bm._enemy_hp[1] == 285 and bm._enemy_hp[0] == 500,
			"ordinary cards do nothing when discarded"
	)
	var blade_end := _card("card.musashi.mushin_blade.name")
	bm.deck_mgr._heroes.musashi.hand.append(blade_end)
	bm.deck_mgr.end_hero_turn("musashi")
	await process_frame
	_check(
			bm._enemy_hp[1] == 285 and bm.deck_mgr._heroes.musashi.exhaust.has(blade_end),
			"the end of turn is not a discard: the blade just fades (ethereal)"
	)
	_free(ctx)


func _test_cleopatra() -> void:
	# 독의 정화: 모든 아군 디버프 제거, 제거한 수치 1당 모든 적 독 1 (최소 2, 최대 6 / 1강 3~8).
	var ctx := _battle(["cleopatra", "napoleon", "musashi"], 2)
	var bm: Variant = ctx.bm
	bm._current_actor_id = "hero:cleopatra"
	await _apply(bm, _card("card.cleopatra.poison_purge.name"))
	_check(
			int(bm._enemy_status[0].get("poison_dmg", 0)) == 2
					and int(bm._enemy_status[1].get("poison_dmg", 0)) == 2,
			"no debuffs: the minimum poison 2 on all",
			{"poison": bm._enemy_status[0].get("poison_dmg", 0)}
	)
	for i in range(2):
		bm._enemy_status[i]["poison_dmg"] = 0
		bm._enemy_status[i]["poison_dur"] = 0
	bm._hero_status.napoleon = {"weak": 2, "vulnerable": 1, "tokens": 3}
	bm._hero_status.musashi = {"poison_dmg": 2, "poison_dur": 3}
	await _apply(bm, _card("card.cleopatra.poison_purge.name"))
	_check(
			int(bm._enemy_status[0].get("poison_dmg", 0)) == 5,
			"weak 2 + vulnerable 1 + poison 2 removed: poison 5",
			{"poison": bm._enemy_status[0].get("poison_dmg", 0)}
	)
	_check(
			not bm._hero_status.napoleon.has("weak")
					and not bm._hero_status.napoleon.has("vulnerable")
					and not bm._hero_status.musashi.has("poison_dmg")
					and int(bm._hero_status.napoleon.get("tokens", 0)) == 3,
			"debuffs are removed from every ally, other statuses stay"
	)
	for i in range(2):
		bm._enemy_status[i]["poison_dmg"] = 0
		bm._enemy_status[i]["poison_dur"] = 0
	bm._hero_status.napoleon["weak"] = 9
	bm._hero_status.musashi["vulnerable"] = 9
	await _apply(bm, _card("card.cleopatra.poison_purge.name"))
	_check(
			int(bm._enemy_status[1].get("poison_dmg", 0)) == 6,
			"capped at 6",
			{"poison": bm._enemy_status[1].get("poison_dmg", 0)}
	)
	for i in range(2):
		bm._enemy_status[i]["poison_dmg"] = 0
		bm._enemy_status[i]["poison_dur"] = 0
	await _apply(bm, _card("card.cleopatra.poison_purge.name", true))
	_check(
			int(bm._enemy_status[0].get("poison_dmg", 0)) == 3,
			"upgraded minimum is 3",
			{"poison": bm._enemy_status[0].get("poison_dmg", 0)}
	)
	for i in range(2):
		bm._enemy_status[i]["poison_dmg"] = 0
		bm._enemy_status[i]["poison_dur"] = 0
	bm._hero_status.napoleon["weak"] = 9
	bm._hero_status.musashi["vulnerable"] = 9
	await _apply(bm, _card("card.cleopatra.poison_purge.name", true))
	_check(
			int(bm._enemy_status[0].get("poison_dmg", 0)) == 8,
			"upgraded cap is 8",
			{"poison": bm._enemy_status[0].get("poison_dmg", 0)}
	)
	_free(ctx)
