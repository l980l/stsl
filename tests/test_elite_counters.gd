extends RefCounted

# 엘리트 상성 기반(docs/game_design/elite_counter_design.md):
# 영웅 상태 지우기(방어 포함, 일부만 줄이기), 적 자기 정화(독·약화/취약·마킹), 가시.
# 같은 이름의 일반·엘리트 몬스터가 카탈로그에 둘 다 들어간다.
# 기존 단위(×10) 수치로 검사한다.

const BM = preload("res://autoload/battle_manager.gd")
const TM = preload("res://autoload/team_manager.gd")
const DM = preload("res://autoload/deck_manager.gd")
const Hero = preload("res://resources/hero_resource.gd")
const Enemy = preload("res://resources/enemy_resource.gd")
const Intent = preload("res://resources/intent_resource.gd")
const CardRes = preload("res://resources/card_resource.gd")
const EffectRes = preload("res://resources/effect_resource.gd")
const Monsters = preload("res://resources/monster_catalog.gd")
var passed := 0
var failed := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: elite counters " + label)


func _party(ids: Array) -> Variant:
	var bm: Variant = BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for hid in ids:
		var hero: Variant = Hero.new()
		hero.hero_id = hid
		hero.max_hp = 1000
		bm.team_mgr.add_hero(hero)
	var enemy: Variant = Enemy.new()
	enemy.max_hp = 5000
	enemy.signatures_enabled = false
	var intent: Variant = Intent.new()
	intent.action_type = Intent.ActionType.ATTACK
	intent.value = 100
	enemy.intent_pattern = [intent]
	bm.setup_battle([enemy])
	return bm


func _free(bm) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _intent(
		action: int, status_type: String = "", value: int = 0, target: int = Intent.TargetType.ALL
) -> Resource:
	var intent: Variant = Intent.new()
	intent.action_type = action
	intent.status_type = status_type
	intent.value = value
	intent.target = target
	return intent


func _card(owner: String, card_type: int, hits: int = 1) -> Resource:
	var card: Variant = CardRes.new()
	card.card_name = "test_card"
	card.owner_id = owner
	card.card_type = card_type
	var eff: Variant = EffectRes.new()
	eff.effect_type = EffectRes.EffectType.DAMAGE
	eff.value = 30
	eff.base_value = 30
	eff.hit_count = hits
	eff.target = "SINGLE"
	card.effects = [eff]
	return card


func run_all() -> Dictionary:
	_run_dispel()
	_run_cleanse()
	_run_thorns()
	_run_catalog()
	_run_karma()
	_run_karma_scaled()
	_run_party_fit()
	_run_summon_fit()
	return {"passed": passed, "failed": failed}


func _run_dispel() -> void:
	# 방어 지우기는 영웅 방어(_hero_block)를 실제로 지운다. 하데스·대일여래가 쓰는 기본 지우기(힘+방어)도 같다.
	var bm: Variant = _party(["yi_sun_sin", "napoleon"])
	bm._hero_block["yi_sun_sin"] = 120
	bm._hero_block["napoleon"] = 40
	bm._execute_intent_effects(0, _intent(Intent.ActionType.DISPEL, "block"), {})
	_check(
			bm._hero_block.get("yi_sun_sin", 0) == 0 and bm._hero_block.get("napoleon", 0) == 0,
			"dispel block clears every hero's block"
	)
	bm._hero_block["yi_sun_sin"] = 120
	bm._apply_status_to_hero("yi_sun_sin", "strength", 3)
	bm._execute_intent_effects(0, _intent(Intent.ActionType.DISPEL), {})
	_check(
			bm._hero_block.get("yi_sun_sin", 0) == 0
					and bm._hero_status["yi_sun_sin"].get("strength", 0) == 0,
			"default dispel clears strength and block"
	)
	# 병사 지우기는 value 만큼만 줄인다. value 0 이면 전부 지운다.
	bm._apply_status_to_hero("napoleon", "tokens", 5)
	bm._execute_intent_effects(0, _intent(Intent.ActionType.DISPEL, "tokens", 2), {})
	_check(
			bm._hero_status["napoleon"].get("tokens", 0) == 3,
			"dispel tokens with value removes only that many soldiers"
	)
	bm._execute_intent_effects(0, _intent(Intent.ActionType.DISPEL, "tokens"), {})
	_check(
			bm._hero_status["napoleon"].get("tokens", 0) == 0,
			"dispel tokens without value removes all soldiers"
	)
	bm._apply_status_to_hero("napoleon", "morale", 4)
	bm._execute_intent_effects(0, _intent(Intent.ActionType.DISPEL, "morale"), {})
	_check(
			bm._hero_status["napoleon"].get("morale", 0) == 0,
			"dispel morale clears Napoleon's morale"
	)
	_free(bm)


func _run_cleanse() -> void:
	var bm: Variant = _party(["cleopatra", "genghis_khan"])
	bm._apply_status_to_enemy(0, "poison", 50)
	bm._apply_status_to_enemy(0, "weak", 2)
	bm._apply_status_to_enemy(0, "vulnerable", 2)
	bm._enemy_status[0]["marked_by"] = ["genghis_khan"]
	bm._execute_intent_effects(0, _intent(Intent.ActionType.SPECIAL, "cleanse_poison"), {})
	var st: Dictionary = bm._enemy_status[0]
	_check(
			st.get("poison_dmg", 0) == 0 and st.get("poison_dur", 0) == 0,
			"cleanse poison removes the enemy's poison"
	)
	_check(
			st.get("weak", 0) == 2
					and st.get("vulnerable", 0) == 2
					and st.get("marked_by", []).size() == 1,
			"cleanse poison leaves other statuses"
	)
	bm._execute_intent_effects(0, _intent(Intent.ActionType.SPECIAL, "cleanse_debuff"), {})
	_check(
			st.get("weak", 0) == 0 and st.get("vulnerable", 0) == 0,
			"cleanse debuff removes weak and vulnerable"
	)
	_check(st.get("marked_by", []).size() == 1, "cleanse debuff leaves marks")
	bm._execute_intent_effects(0, _intent(Intent.ActionType.SPECIAL, "cleanse_marks"), {})
	_check(st.get("marked_by", ["x"]).is_empty(), "cleanse marks removes every mark on the enemy")
	_free(bm)


func _run_thorns() -> void:
	# 가시 20: 공격 카드의 타격마다 카드 주인이 20 피해. 방어가 먼저 막는다.
	var bm: Variant = _party(["musashi", "napoleon"])
	bm._enemy_status[0]["thorns"] = 20
	bm._start_card_effects(_card("musashi", CardRes.CardType.ATTACK, 3), 0, "")
	_check(
			bm.team_mgr.get_current_hp("musashi") == 940,
			"thorns hit the attacker once per hit (3 hits x 20)"
	)
	_check(bm._thorns_attacker == "", "thorns attacker resets after the card resolves")
	bm._hero_block["musashi"] = 30
	bm._start_card_effects(_card("musashi", CardRes.CardType.ATTACK, 2), 0, "")
	_check(
			bm.team_mgr.get_current_hp("musashi") == 930 and bm._hero_block.get("musashi", 0) == 0,
			"block absorbs thorns first"
	)
	# 스킬 카드의 피해와 병사 공격에는 가시가 없다.
	bm._start_card_effects(_card("musashi", CardRes.CardType.SKILL), 0, "")
	_check(
			bm.team_mgr.get_current_hp("musashi") == 930,
			"skill card damage does not trigger thorns"
	)
	bm._apply_status_to_hero("napoleon", "tokens", 2)
	bm._fire_token("napoleon", 0)
	bm._fire_token("napoleon", 1)
	_check(bm.team_mgr.get_current_hp("napoleon") == 1000, "soldier attacks do not trigger thorns")
	_free(bm)


func _run_catalog() -> void:
	# 일반 케르베로스와 2막 엘리트 케르베로스는 이름이 같아도 둘 다 카탈로그에 있다.
	var grades: Array = []
	for enemy in Monsters.get_all_monsters():
		if enemy.enemy_name == "enemy.greek.cerberus":
			grades.append(int(enemy.grade))
	grades.sort()
	_check(
			grades == [Enemy.Grade.NORMAL, Enemy.Grade.ELITE],
			"catalog keeps normal and elite Cerberus"
	)


# 시그니처 장치는 전투 준비 때 붙으므로 불교 적으로 바꿔 전투를 다시 준비한다.
func _karma_party(ids: Array, hp: int, hp_mul: float = 1.0) -> Variant:
	var bm: Variant = _party(ids)
	var enemy: Resource = bm._enemies[0]
	enemy.max_hp = hp
	enemy.mythology = "buddhist"
	enemy.signatures_enabled = true
	enemy.set_meta("hp_mul", hp_mul)
	bm.setup_battle([enemy])
	return bm


func _run_karma() -> void:
	# 인과응보는 영웅마다 자기가 준 피해 25%를 돌려주지만 체력을 1 아래로 내리지 않는다(이긴 전투를 뒤집지 않음).
	var bm: Variant = _karma_party(["joan_of_arc", "napoleon"], 5000)
	bm.team_mgr._hero_hp["joan_of_arc"] = 300
	bm._hero_block["napoleon"] = 200
	bm._deal_damage_to_enemy(0, 2500, "", false, "joan_of_arc")
	bm._deal_damage_to_enemy(0, 2500, "", false, "napoleon")
	_check(bm.team_mgr.get_current_hp("joan_of_arc") == 1, "karma leaves a wounded hero at 1 HP")
	_check(
			bm.team_mgr.get_current_hp("napoleon") == 575,
			"karma still deals damage past block when survivable (625 - 200)"
	)
	_free(bm)


func _run_karma_scaled() -> void:
	# 난이도 배율(체력 ×2)로 단단해진 불교 엘리트는 인과응보 반사도 원래 체력 기준(÷2)이다.
	var bm: Variant = _karma_party(["joan_of_arc"], 2000, 2.0)
	bm._deal_damage_to_enemy(0, 2000, "", false, "joan_of_arc")
	_check(
			bm.team_mgr.get_current_hp("joan_of_arc") == 750,
			"karma on a hardened elite reflects 2000 x 25% / 2 = 250"
	)
	_free(bm)
	# 실제 엘리트 팩토리가 남긴 배율이 수치 변환·전투 복사 후에도 남는다.
	var yama: Variant = load("res://resources/enemies/buddhist/buddhist_act3.gd").yama(null)
	var converted: Variant = preload("res://resources/balance/enemy_small_numbers.gd").convert(yama)
	_check(
			float(converted.get_meta("hp_mul", 0.0)) == 2.0,
			"hp_mul survives small-number conversion"
	)


func _attack_values(e: Resource) -> Array:
	var values: Array = []
	for it in e.intent_pattern:
		if it.action_type == Intent.ActionType.ATTACK:
			values.append(it.value)
	return values


func _run_party_fit() -> void:
	# 엘리트 배율은 3인 기준이다. 살아 있는 영웅이 1·2명이면 체력·공격을 인원에 비례해 줄인다(사용자 결정 2026-12-14).
	# 우시오니: 체력 1600 → 3200, 공격 150·130 → 525·455 (1막 2배·3.5배).
	var Counters := preload("res://resources/enemies/elite_counters.gd")
	var Act1 := preload("res://resources/enemies/japanese/japanese_act1.gd")
	var trio: Variant = Act1.ushi_oni(null)
	Counters.fit_party(trio, 3)
	_check(
			trio.max_hp == 3200
					and _attack_values(trio) == [525, 455]
					and trio.get_meta("hp_mul") == 2.0,
			"three heroes keep the act multipliers"
	)
	var unknown: Variant = Act1.ushi_oni(null)
	Counters.fit_party(unknown, 0)
	_check(
			unknown.max_hp == 3200 and _attack_values(unknown) == [525, 455],
			"unknown party size (0) changes nothing"
	)
	var solo: Variant = Act1.ushi_oni(null)
	Counters.fit_party(solo, 1)
	_check(
			solo.max_hp == 1067 and _attack_values(solo) == [175, 152],
			"a solo hero faces one third of the HP and attack"
	)
	_check(
			is_equal_approx(float(solo.get_meta("hp_mul")), 2.0 / 3.0),
			"solo hp_mul records the real HP multiplier for karma"
	)
	var duo: Variant = Act1.ushi_oni(null)
	Counters.fit_party(duo, 2)
	_check(duo.max_hp == 2133 and _attack_values(duo) == [350, 303], "two heroes face two thirds")
	var normal: Variant = Enemy.new()
	normal.max_hp = 500
	Counters.fit_party(normal, 1)
	_check(normal.max_hp == 500, "enemies without elite hardening are untouched")
	# GameManager 가 엘리트를 만들 때 살아 있는 영웅 수를 쓴다(쓰러진 영웅은 빼고).
	var gm := GameManagerClass.new()
	gm.current_act = 1
	gm.act_mythologies = ["japanese"]
	var tm: Variant = TM.new()
	gm._test_tm_override = tm
	for hid in ["napoleon", "cleopatra", "musashi"]:
		var hero: Variant = Hero.new()
		hero.hero_id = hid
		hero.max_hp = 1000
		tm.add_hero(hero)
		var expected: float = 2.0 * tm.heroes.size() / 3.0
		_check(
				is_equal_approx(float(gm._make_elite_enemies()[0].get_meta("hp_mul")), expected),
				"elite room uses %d living heroes" % tm.heroes.size()
		)
	tm._hero_alive["musashi"] = false
	_check(
			is_equal_approx(float(gm._make_elite_enemies()[0].get_meta("hp_mul")), 4.0 / 3.0),
			"a fallen hero does not count"
	)
	tm.free()
	gm.free()


func _run_summon_fit() -> void:
	# 인원 보정을 받은 엘리트가 전투 중에 불러낸 부하도 같은 비율로 줄인다(사용자 결정 2026-12-14).
	# 자칼 전사(1막) → 사막 들쥐: 체력 280, 공격 50·100.
	var Counters := preload("res://resources/enemies/elite_counters.gd")
	var Act1 := preload("res://resources/enemies/egyptian/egyptian_act1.gd")
	var Normals := preload("res://resources/enemies/egyptian/egyptian_normals.gd")
	var Small := preload("res://resources/balance/enemy_small_numbers.gd")
	var expected := {1: [93, [17, 33]], 2: [187, [33, 67]], 3: [280, [50, 100]]}
	for n in [1, 2, 3]:
		var jackal: Variant = Act1.jackal_warrior(null)
		Counters.fit_party(jackal, n)
		var rat: Variant = Normals.sand_rat(null)
		Counters.fit_summon(jackal, rat)
		_check(
				rat.max_hp == expected[n][0] and _attack_values(rat) == expected[n][1],
				"a sand rat summoned against %d heroes follows its jackal warrior's scale" % n
		)
	var untouched: Variant = Normals.sand_rat(null)
	Counters.fit_summon(Enemy.new(), untouched)
	_check(
			untouched.max_hp == 280 and _attack_values(untouched) == [50, 100],
			"summons from enemies without party fitting (normals, bosses) stay as authored"
	)
	# 실제 전투의 소환 경로: 보정받은 소환자가 소환 의도를 쓰면 부하가 같은 비율로 줄어 들어온다.
	for n in [1, 2, 3]:
		var bm: Variant = BM.new()
		bm.team_mgr = TM.new()
		bm.deck_mgr = DM.new()
		bm._test_disable_crit = true
		for hid in ["napoleon", "cleopatra", "musashi"].slice(0, n):
			var hero: Variant = Hero.new()
			hero.hero_id = hid
			hero.max_hp = 1000
			bm.team_mgr.add_hero(hero)
		var caller: Variant = Enemy.new()
		caller.max_hp = 600
		caller.mythology = "egyptian"
		caller.signatures_enabled = false
		caller.intent_pattern = [Counters.summon("sand_rat", 2)]
		caller.set_meta("hp_mul", 2.0)
		Counters.fit_party(caller, n)
		bm.setup_battle([caller])
		bm._execute_intent(0, bm._enemies[0].intent_pattern[0])
		var want: Variant = Normals.sand_rat(null)
		Counters.fit_summon(caller, want)
		if Small.is_converted(bm._enemies[0]):
			want = Small.convert(want)
		var ok: bool = bm._enemies.size() == 3
		for i in [1, 2]:
			ok = (
					ok
					and bm._enemies[i].max_hp == want.max_hp
					and bm._enemy_hp[i] == want.max_hp
					and _attack_values(bm._enemies[i]) == _attack_values(want)
			)
		_check(
				ok,
				"both rats summoned in battle against %d heroes arrive scaled (HP %d)" % [
					n,
					want.max_hp,
				]
		)
		var authored: Variant = Normals.sand_rat(null)
		if Small.is_converted(bm._enemies[0]):
			authored = Small.convert(authored)
		if n < 3:
			_check(
					want.max_hp < authored.max_hp,
					"a %d-hero battle rat is smaller than the authored one" % n
			)
		else:
			_check(want.max_hp == authored.max_hp, "a full party meets the authored rat")
		_free(bm)
