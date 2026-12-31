# resources/enemies/buddhist/buddhist_act3.gd
const EnemyRes = preload("res://resources/enemy_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const Counters = preload("res://resources/enemies/elite_counters.gd")


static func yama(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.buddhist.yama"
	e.max_hp = 1900
	e.character_scene = scene
	e.mythology = "buddhist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.DEBUFF
	i1.value = 2
	i1.status_type = "vulnerable"
	i1.target = IntentRes.TargetType.ALL
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 140
	i2.target = IntentRes.TargetType.LOWEST_HP
	i2.damage_type = "curse"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 180
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "curse"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 160
	i4.target = IntentRes.TargetType.ALL
	i4.damage_type = "curse"
	var i5 := IntentRes.new()
	i5.action_type = IntentRes.ActionType.DEBUFF
	i5.value = 2
	i5.status_type = "weak"
	i5.target = IntentRes.TargetType.ALL
	e.intent_pattern = [i1, i2, i3, i4, i5]
	e.charm_resistance = 20
	var _trigger := IntentRes.new()
	_trigger.action_type = IntentRes.ActionType.ATTACK
	_trigger.value = 50
	_trigger.target = IntentRes.TargetType.LOWEST_HP
	_trigger.damage_type = "curse"
	_trigger.play_animation = "attack"
	e.card_count_trigger = {
		"card_type": CardResource.CardType.ATTACK,
		"threshold": 4,
		"intent": _trigger,
		"repeat": true,
		"tooltip_key": "enemy.buddhist.yama.counter",
	}
	# 상성: 지휘 견제 — 염라의 심판: 공격 카드 4장 대신 스킬 카드 3장마다 반격
	e.card_count_trigger["card_type"] = CardResource.CardType.SKILL
	e.card_count_trigger["threshold"] = 3
	# 원래부터 가장 강한 엘리트라 공격 배율을 낮춘다(시뮬레이션: 3.5배 손실 81%·승률 89%, 2배 60%).
	Counters.harden(e, 3, 1.5)
	return e


static func ksitigarbha(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.buddhist.ksitigarbha"
	e.max_hp = 2000
	e.character_scene = scene
	e.mythology = "buddhist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 2
	i1.status_type = "strength"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.BUFF
	i2.value = 40
	i2.status_type = "block"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 180
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "curse"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 200
	i4.target = IntentRes.TargetType.LOWEST_HP
	i4.damage_type = "curse"
	e.intent_pattern = [i1, i2, i3, i4]
	e.charm_resistance = 20
	# 상성: 회복 견제 — 영웅 전체 회복을 막는다
	Counters.insert(e, Counters.heal_block(2, IntentRes.TargetType.ALL), 0)
	Counters.harden(e, 3)
	return e


static func virupaksha(scene: PackedScene) -> Resource:
	# 광목천왕 — 사천왕의 하나. 모든 악을 보는 눈으로 약화·취약 부여 (구 vairocana 리스킨, 메커니즘 동일)
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.buddhist.virupaksha"
	e.max_hp = 1800
	e.character_scene = scene
	e.mythology = "buddhist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 50
	i1.status_type = "block"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.DEBUFF
	i2.value = 2
	i2.status_type = "weak"
	i2.target = IntentRes.TargetType.RANDOM
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.DEBUFF
	i3.value = 2
	i3.status_type = "vulnerable"
	i3.target = IntentRes.TargetType.RANDOM
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 170
	i4.target = IntentRes.TargetType.RANDOM
	i4.damage_type = "holy_strike"
	var i5 := IntentRes.new()
	i5.action_type = IntentRes.ActionType.ATTACK
	i5.value = 190
	i5.target = IntentRes.TargetType.LOWEST_HP
	i5.damage_type = "holy_arrow"
	e.intent_pattern = [i1, i2, i3, i4, i5]
	e.charm_resistance = 20
	# 상성: 결투 견제 — 나가 둘을 불러 일대일을 깬다
	Counters.insert(e, Counters.summon("naga_spawn", 2), 3)
	Counters.harden(e, 3)
	return e


static func acalanatha(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.enemy_name = "enemy.buddhist.acalanatha"
	e.max_hp = 4800
	e.character_scene = scene
	e.mythology = "buddhist"
	e.grade = EnemyRes.Grade.BOSS
	e.phase_thresholds = [0.66, 0.33]
	var p0i1 := IntentRes.new()
	p0i1.action_type = IntentRes.ActionType.ATTACK
	p0i1.value = 180
	p0i1.target = IntentRes.TargetType.LOWEST_HP
	p0i1.damage_type = "holy_arrow"
	var p0i2 := IntentRes.new()
	p0i2.action_type = IntentRes.ActionType.DEBUFF
	p0i2.value = 2
	p0i2.status_type = "vulnerable"
	p0i2.target = IntentRes.TargetType.ALL
	var p0i3 := IntentRes.new()
	p0i3.action_type = IntentRes.ActionType.DEBUFF
	p0i3.value = 3
	p0i3.status_type = "weak"
	p0i3.target = IntentRes.TargetType.ALL
	var p0i4 := IntentRes.new()
	p0i4.action_type = IntentRes.ActionType.ATTACK
	p0i4.value = 160
	p0i4.target = IntentRes.TargetType.ALL
	p0i4.damage_type = "holy_fire"
	var p0i5 := IntentRes.new()
	p0i5.action_type = IntentRes.ActionType.BUFF
	p0i5.value = 2
	p0i5.status_type = "strength"
	var p0i6 := IntentRes.new()
	p0i6.action_type = IntentRes.ActionType.BUFF
	p0i6.value = 50
	p0i6.status_type = "block"
	var p1i1 := IntentRes.new()
	p1i1.action_type = IntentRes.ActionType.DEBUFF
	p1i1.value = 3
	p1i1.status_type = "vulnerable"
	p1i1.target = IntentRes.TargetType.ALL
	var p1i2 := IntentRes.new()
	p1i2.action_type = IntentRes.ActionType.ATTACK
	p1i2.value = 220
	p1i2.target = IntentRes.TargetType.LOWEST_HP
	p1i2.damage_type = "holy_arrow"
	var p1i3 := IntentRes.new()
	p1i3.action_type = IntentRes.ActionType.DEBUFF
	p1i3.value = 2
	p1i3.status_type = "weak"
	p1i3.target = IntentRes.TargetType.RANDOM
	var p1i4 := IntentRes.new()
	p1i4.action_type = IntentRes.ActionType.ATTACK
	p1i4.value = 190
	p1i4.target = IntentRes.TargetType.ALL
	p1i4.damage_type = "holy_fire"
	var p1i5 := IntentRes.new()
	p1i5.action_type = IntentRes.ActionType.BUFF
	p1i5.value = 3
	p1i5.status_type = "strength"
	var p2i1 := IntentRes.new()
	p2i1.action_type = IntentRes.ActionType.ATTACK
	p2i1.value = 260
	p2i1.target = IntentRes.TargetType.LOWEST_HP
	p2i1.damage_type = "holy_arrow"
	var p2i2 := IntentRes.new()
	p2i2.action_type = IntentRes.ActionType.DEBUFF
	p2i2.value = 3
	p2i2.status_type = "vulnerable"
	p2i2.target = IntentRes.TargetType.ALL
	var p2i3 := IntentRes.new()
	p2i3.action_type = IntentRes.ActionType.ATTACK
	p2i3.value = 210
	p2i3.target = IntentRes.TargetType.ALL
	p2i3.damage_type = "holy_fire"
	var p2i4 := IntentRes.new()
	p2i4.action_type = IntentRes.ActionType.DEBUFF
	p2i4.value = 3
	p2i4.status_type = "weak"
	p2i4.target = IntentRes.TargetType.ALL
	var p2i5 := IntentRes.new()
	p2i5.action_type = IntentRes.ActionType.ATTACK
	p2i5.value = 190
	p2i5.target = IntentRes.TargetType.ALL
	p2i5.damage_type = "holy_fire"
	var p2i6 := IntentRes.new()
	p2i6.action_type = IntentRes.ActionType.DEBUFF
	p2i6.value = 50
	p2i6.status_type = "poison"
	p2i6.target = IntentRes.TargetType.RANDOM
	# 진노의 불: 페이즈 1·2 에서 신성 화염 약점을 걸고, 다음 공격을 신성 화염으로 바꿔 친다.
	var p1i_weak := IntentRes.new()
	p1i_weak.action_type = IntentRes.ActionType.SPECIAL
	p1i_weak.value = 3
	p1i_weak.status_type = "mech:hero_weakness:inflict:holy_fire"
	p1i_weak.target = IntentRes.TargetType.ALL
	p1i_weak.play_animation = "debuff"
	var p1i_shift := IntentRes.new()
	p1i_shift.action_type = IntentRes.ActionType.SPECIAL
	p1i_shift.value = 1
	p1i_shift.status_type = "mech:hero_weakness:shift:holy_fire"
	p1i_shift.play_animation = "buff"
	var p2i_weak := IntentRes.new()
	p2i_weak.action_type = IntentRes.ActionType.SPECIAL
	p2i_weak.value = 3
	p2i_weak.status_type = "mech:hero_weakness:inflict:holy_fire"
	p2i_weak.target = IntentRes.TargetType.ALL
	p2i_weak.play_animation = "debuff"
	var p2i_shift := IntentRes.new()
	p2i_shift.action_type = IntentRes.ActionType.SPECIAL
	p2i_shift.value = 1
	p2i_shift.status_type = "mech:hero_weakness:shift:holy_fire"
	p2i_shift.play_animation = "buff"
	e.mechanics.append({"id": "hero_weakness"})
	e.phase_patterns = [
		[p0i1, p0i2, p0i3, p0i4, p0i5, p0i6],
		[p1i_weak, p1i_shift, p1i2, p1i1, p1i4, p1i3, p1i5],
		[p2i_weak, p2i_shift, p2i1, p2i2, p2i3, p2i4, p2i5, p2i6]
	]
	e.intent_pattern = e.phase_patterns[0]
	e.charm_resistance = 20
	return e


static func elites() -> Array:
	return ["yama", "ksitigarbha", "virupaksha"]


static func boss() -> String:
	return "acalanatha"
