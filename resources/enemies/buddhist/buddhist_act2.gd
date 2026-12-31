# resources/enemies/buddhist/buddhist_act2.gd
const EnemyRes = preload("res://resources/enemy_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const Counters = preload("res://resources/enemies/elite_counters.gd")


static func asura_king(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.buddhist.asura_king"
	e.max_hp = 1800
	e.character_scene = scene
	e.mythology = "buddhist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 2
	i1.status_type = "strength"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.BUFF
	i2.value = 30
	i2.status_type = "block"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 170
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "blunt"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 150
	i4.target = IntentRes.TargetType.ALL
	i4.damage_type = "blunt"
	e.intent_pattern = [i1, i2, i3, i4]
	e.charm_resistance = 20
	# 상성: 순교 견제 — 쓰러지는 영웅을 마킹하고 그쪽을 친다
	Counters.insert(e, Counters.execute_mark(), 2)
	e.intent_pattern[3].target = IntentRes.TargetType.LOWEST_HP
	Counters.harden(e, 2)
	return e


static func naga_king(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.buddhist.naga_king"
	e.max_hp = 1900
	e.character_scene = scene
	e.mythology = "buddhist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 2
	i1.status_type = "strength"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 160
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "holy_strike"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 140
	i3.target = IntentRes.TargetType.ALL
	i3.damage_type = "holy_fire"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.BUFF
	i4.value = 1
	i4.status_type = "strength"
	e.intent_pattern = [i1, i2, i3, i4]
	e.charm_resistance = 20
	# 상성: 약탈 견제 — 허물을 벗어 자기 몸의 마킹을 없앤다
	Counters.insert(e, Counters.cleanse("cleanse_marks"), 3)
	Counters.harden(e, 2)
	return e


static func agni_buddha(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.buddhist.agni_buddha"
	e.max_hp = 1900
	e.character_scene = scene
	e.mythology = "buddhist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 90
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "holy_strike"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 90
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "holy_strike"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.BUFF
	i3.value = 2
	i3.status_type = "strength"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 150
	i4.target = IntentRes.TargetType.ALL
	i4.damage_type = "holy_fire"
	var i5 := IntentRes.new()
	i5.action_type = IntentRes.ActionType.DEBUFF
	i5.value = 2
	i5.status_type = "vulnerable"
	i5.target = IntentRes.TargetType.RANDOM
	e.intent_pattern = [i1, i2, i3, i4, i5]
	e.charm_resistance = 20
	# 상성: 무심 견제 — 불의 응보: 받은 피해 40%를 모아 되갚는다
	Counters.insert(e, Counters.counter_prepare(40), 2)
	# 되갚기가 공격을 키우므로 공격 배율을 낮춘다(시뮬레이션: 3.5배·되갚기 60% 손실 66%, 2.5배 57%).
	Counters.harden(e, 2, 2.0)
	return e


static func guanyin(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.enemy_name = "enemy.buddhist.guanyin"
	e.max_hp = 4800
	e.character_scene = scene
	e.mythology = "buddhist"
	e.grade = EnemyRes.Grade.BOSS
	e.phase_thresholds = [0.66, 0.33]
	var p0i1 := IntentRes.new()
	p0i1.action_type = IntentRes.ActionType.DEBUFF
	p0i1.value = 2
	p0i1.status_type = "weak"
	p0i1.target = IntentRes.TargetType.ALL
	var p0i2 := IntentRes.new()
	p0i2.action_type = IntentRes.ActionType.ATTACK
	p0i2.value = 140
	p0i2.target = IntentRes.TargetType.LOWEST_HP
	p0i2.damage_type = "holy_arrow"
	var p0i3 := IntentRes.new()
	p0i3.action_type = IntentRes.ActionType.BUFF
	p0i3.value = 40
	p0i3.status_type = "block"
	var p0i4 := IntentRes.new()
	p0i4.action_type = IntentRes.ActionType.DEBUFF
	p0i4.value = 30
	p0i4.status_type = "poison"
	p0i4.target = IntentRes.TargetType.ALL
	var p1i1 := IntentRes.new()
	p1i1.action_type = IntentRes.ActionType.DEBUFF
	p1i1.value = 2
	p1i1.status_type = "vulnerable"
	p1i1.target = IntentRes.TargetType.ALL
	var p1i2 := IntentRes.new()
	p1i2.action_type = IntentRes.ActionType.ATTACK
	p1i2.value = 180
	p1i2.target = IntentRes.TargetType.ALL
	p1i2.damage_type = "holy_fire"
	var p1i3 := IntentRes.new()
	p1i3.action_type = IntentRes.ActionType.DEBUFF
	p1i3.value = 40
	p1i3.status_type = "poison"
	p1i3.target = IntentRes.TargetType.ALL
	var p1i4 := IntentRes.new()
	p1i4.action_type = IntentRes.ActionType.ATTACK
	p1i4.value = 160
	p1i4.target = IntentRes.TargetType.RANDOM
	p1i4.damage_type = "holy_strike"
	var p1i5 := IntentRes.new()
	p1i5.action_type = IntentRes.ActionType.BUFF
	p1i5.value = 1
	p1i5.status_type = "strength"
	var p2i1 := IntentRes.new()
	p2i1.action_type = IntentRes.ActionType.DEBUFF
	p2i1.value = 3
	p2i1.status_type = "vulnerable"
	p2i1.target = IntentRes.TargetType.ALL
	var p2i2 := IntentRes.new()
	p2i2.action_type = IntentRes.ActionType.DEBUFF
	p2i2.value = 3
	p2i2.status_type = "weak"
	p2i2.target = IntentRes.TargetType.ALL
	var p2i3 := IntentRes.new()
	p2i3.action_type = IntentRes.ActionType.ATTACK
	p2i3.value = 230
	p2i3.target = IntentRes.TargetType.LOWEST_HP
	p2i3.damage_type = "holy_arrow"
	var p2i4 := IntentRes.new()
	p2i4.action_type = IntentRes.ActionType.DEBUFF
	p2i4.value = 50
	p2i4.status_type = "poison"
	p2i4.target = IntentRes.TargetType.RANDOM
	var p2i5 := IntentRes.new()
	p2i5.action_type = IntentRes.ActionType.ATTACK
	p2i5.value = 200
	p2i5.target = IntentRes.TargetType.ALL
	p2i5.damage_type = "holy_fire"
	var p2i6 := IntentRes.new()
	p2i6.action_type = IntentRes.ActionType.BUFF
	p2i6.value = 2
	p2i6.status_type = "strength"
	# 페이즈 2 — 자비의 화살 차지업 (counter 가능): 1턴 후 180 LOWEST_HP holy_arrow 정밀 사격
	var p2_charge_atk := IntentRes.new()
	p2_charge_atk.action_type = IntentRes.ActionType.ATTACK
	p2_charge_atk.value = 180
	p2_charge_atk.target = IntentRes.TargetType.LOWEST_HP
	p2_charge_atk.damage_type = "holy_arrow"
	var p2_charge := IntentRes.new()
	p2_charge.action_type = IntentRes.ActionType.CHARGE_UP
	p2_charge.charge_turns = 1
	p2_charge.payoff_intents = [p2_charge_atk]
	e.counter_window_intent = {"enabled": true}
	# 화신의 손: 페이즈 1·2 에서 신성 격타 약점을 걸고, 다음 공격을 신성 격타로 바꿔 친다.
	var p1i_weak := IntentRes.new()
	p1i_weak.action_type = IntentRes.ActionType.SPECIAL
	p1i_weak.value = 3
	p1i_weak.status_type = "mech:hero_weakness:inflict:holy_strike"
	p1i_weak.target = IntentRes.TargetType.ALL
	p1i_weak.play_animation = "debuff"
	var p1i_shift := IntentRes.new()
	p1i_shift.action_type = IntentRes.ActionType.SPECIAL
	p1i_shift.value = 1
	p1i_shift.status_type = "mech:hero_weakness:shift:holy_strike"
	p1i_shift.play_animation = "buff"
	var p2i_weak := IntentRes.new()
	p2i_weak.action_type = IntentRes.ActionType.SPECIAL
	p2i_weak.value = 3
	p2i_weak.status_type = "mech:hero_weakness:inflict:holy_strike"
	p2i_weak.target = IntentRes.TargetType.ALL
	p2i_weak.play_animation = "debuff"
	var p2i_shift := IntentRes.new()
	p2i_shift.action_type = IntentRes.ActionType.SPECIAL
	p2i_shift.value = 1
	p2i_shift.status_type = "mech:hero_weakness:shift:holy_strike"
	p2i_shift.play_animation = "buff"
	e.mechanics.append({"id": "hero_weakness"})
	e.phase_patterns = [
		[p0i1, p0i2, p0i3, p0i4],
		[p1i_weak, p1i_shift, p1i2, p1i1, p1i4, p1i3, p1i5],
		[p2i_weak, p2i_shift, p2i3, p2i1, p2_charge, p2i2, p2i4, p2i5, p2i6]
	]
	e.intent_pattern = e.phase_patterns[0]
	e.charm_resistance = 20
	Counters.boss_attacks(e, 1.0, 2.5)
	return e


static func elites() -> Array:
	return ["asura_king", "naga_king", "agni_buddha"]


static func boss() -> String:
	return "guanyin"
