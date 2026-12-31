  # resources/enemies/egyptian/egyptian_act3.gd
# 이집트 신화 — Act3 엘리트 3종 + 보스(라-호라크티)
const EnemyRes = preload("res://resources/enemy_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const Counters = preload("res://resources/enemies/elite_counters.gd")

# ──── 엘리트 3종 ────

static func apophis_serpent(scene: PackedScene) -> Resource:
	# 저주의 뱀 — 영웅 1명에 heal_block 2턴 (회복 효과 차단)
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.egyptian.apophis_serpent"
	e.max_hp = 2000
	e.character_scene = scene
	e.mythology = "egyptian"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.DEBUFF
	i1.status_type = "poison"
	i1.value = 50
	i1.target = IntentRes.TargetType.ALL
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 140
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "bite_attack"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.DEBUFF
	i3.status_type = "heal_block"
	i3.value = 2
	i3.target = IntentRes.TargetType.RANDOM
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 140
	i4.target = IntentRes.TargetType.RANDOM
	i4.damage_type = "bite_attack"
	e.intent_pattern = [i1, i2, i3, i4]
	# 상성: 신성 견제 — 이미 영웅 한 명에게 회복 차단을 건다
	Counters.harden(e, 3)
	return e


static func set_tempest(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.egyptian.set_tempest"
	e.max_hp = 2100
	e.character_scene = scene
	e.mythology = "egyptian"
	# 4턴 순환: ATK RANDOM / ATK RANDOM / BUFF strength / ATK ALL
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 190
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "lightning"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 190
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "lightning"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.BUFF
	i3.status_type = "strength"
	i3.value = 6
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 160
	i4.target = IntentRes.TargetType.ALL
	i4.damage_type = "lightning"
	e.intent_pattern = [i1, i2, i3, i4]
	# 상성: 몽골 기병 견제 — 폭풍이 영웅마다 병사 4명을 쓸어 낸다
	Counters.insert(e, Counters.dispel("tokens", 4), 2)
	Counters.harden(e, 3, 2.8)
	return e


static func isis_phantom(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.egyptian.isis_phantom"
	e.max_hp = 1950
	e.character_scene = scene
	e.mythology = "egyptian"
	e.phase_thresholds = [0.5]
	# 페이즈0: DEBUFF weak ALL / DEBUFF vulnerable ALL / ATK RANDOM
	var p0i1 := IntentRes.new()
	p0i1.action_type = IntentRes.ActionType.DEBUFF
	p0i1.status_type = "weak"
	p0i1.value = 2
	p0i1.target = IntentRes.TargetType.ALL
	var p0i2 := IntentRes.new()
	p0i2.action_type = IntentRes.ActionType.DEBUFF
	p0i2.status_type = "vulnerable"
	p0i2.value = 2
	p0i2.target = IntentRes.TargetType.ALL
	var p0i3 := IntentRes.new()
	p0i3.action_type = IntentRes.ActionType.ATTACK
	p0i3.value = 150
	p0i3.target = IntentRes.TargetType.RANDOM
	p0i3.damage_type = "holy_strike"
	# 페이즈1: ATK ALL / DEBUFF vulnerable ALL / ATK LOWEST_HP
	var p1i1 := IntentRes.new()
	p1i1.action_type = IntentRes.ActionType.ATTACK
	p1i1.value = 130
	p1i1.target = IntentRes.TargetType.ALL
	p1i1.damage_type = "holy_fire"
	var p1i2 := IntentRes.new()
	p1i2.action_type = IntentRes.ActionType.DEBUFF
	p1i2.status_type = "vulnerable"
	p1i2.value = 3
	p1i2.target = IntentRes.TargetType.ALL
	var p1i3 := IntentRes.new()
	p1i3.action_type = IntentRes.ActionType.ATTACK
	p1i3.value = 170
	p1i3.target = IntentRes.TargetType.LOWEST_HP
	p1i3.damage_type = "holy_arrow"
	e.phase_patterns = [[p0i1, p0i2, p0i3], [p1i1, p1i2, p1i3]]
	e.intent_pattern = e.phase_patterns[0]
	# 상성: 조종 견제 — 마법의 여신은 홀리지 않는다
	e.charm_resistance = 60
	Counters.harden(e, 3)
	return e


# ──── 보스 ────

static func ra_horakhty(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.enemy_name = "enemy.egyptian.ra_horakhty"
	e.max_hp = 5000
	e.character_scene = scene
	e.mythology = "egyptian"
	e.grade = EnemyRes.Grade.BOSS
	e.phase_thresholds = [0.65, 0.3]
	e.charm_resistance = 20
	# 페이즈0: ATK RANDOM / DEBUFF weak ALL / ATK RANDOM / ATK ALL
	var p0i1 := IntentRes.new()
	p0i1.action_type = IntentRes.ActionType.ATTACK
	p0i1.value = 150
	p0i1.target = IntentRes.TargetType.RANDOM
	p0i1.damage_type = "holy_strike"
	var p0i2 := IntentRes.new()
	p0i2.action_type = IntentRes.ActionType.DEBUFF
	p0i2.status_type = "weak"
	p0i2.value = 2
	p0i2.target = IntentRes.TargetType.ALL
	var p0i3 := IntentRes.new()
	p0i3.action_type = IntentRes.ActionType.ATTACK
	p0i3.value = 150
	p0i3.target = IntentRes.TargetType.RANDOM
	p0i3.damage_type = "holy_strike"
	var p0i4 := IntentRes.new()
	p0i4.action_type = IntentRes.ActionType.ATTACK
	p0i4.value = 130
	p0i4.target = IntentRes.TargetType.ALL
	p0i4.damage_type = "fire"
	# 페이즈1 (65% HP 전환): ATK RANDOM / DEBUFF poison ALL / ATK ALL / ATK LOWEST_HP
	var p1i1 := IntentRes.new()
	p1i1.action_type = IntentRes.ActionType.ATTACK
	p1i1.value = 180
	p1i1.target = IntentRes.TargetType.RANDOM
	p1i1.damage_type = "holy_strike"
	var p1i2 := IntentRes.new()
	p1i2.action_type = IntentRes.ActionType.DEBUFF
	p1i2.status_type = "poison"
	p1i2.value = 60
	p1i2.target = IntentRes.TargetType.ALL
	var p1i3 := IntentRes.new()
	p1i3.action_type = IntentRes.ActionType.ATTACK
	p1i3.value = 200
	p1i3.target = IntentRes.TargetType.ALL
	p1i3.damage_type = "fire"
	var p1i4 := IntentRes.new()
	p1i4.action_type = IntentRes.ActionType.ATTACK
	p1i4.value = 220
	p1i4.target = IntentRes.TargetType.LOWEST_HP
	p1i4.damage_type = "holy_arrow"
	# 페이즈2 (30% HP 전환): BUFF strength / ATK ALL / DEBUFF vulnerable ALL / ATK LOWEST_HP
	var p2i1 := IntentRes.new()
	p2i1.action_type = IntentRes.ActionType.BUFF
	p2i1.status_type = "strength"
	p2i1.value = 15
	var p2i2 := IntentRes.new()
	p2i2.action_type = IntentRes.ActionType.ATTACK
	p2i2.value = 260
	p2i2.target = IntentRes.TargetType.ALL
	p2i2.damage_type = "fire"
	var p2i3 := IntentRes.new()
	p2i3.action_type = IntentRes.ActionType.DEBUFF
	p2i3.status_type = "vulnerable"
	p2i3.value = 3
	p2i3.target = IntentRes.TargetType.ALL
	var p2i4 := IntentRes.new()
	p2i4.action_type = IntentRes.ActionType.ATTACK
	p2i4.value = 300
	p2i4.target = IntentRes.TargetType.LOWEST_HP
	p2i4.damage_type = "holy_arrow"
	# 페이즈 2 — 태양신의 심판 차지업 (counter 가능): 2턴 후 260 ALL fire + vulnerable 3 ALL
	var p2_charge_atk := IntentRes.new()
	p2_charge_atk.action_type = IntentRes.ActionType.ATTACK
	p2_charge_atk.value = 260
	p2_charge_atk.target = IntentRes.TargetType.ALL
	p2_charge_atk.damage_type = "fire"
	var p2_charge_dbf := IntentRes.new()
	p2_charge_dbf.action_type = IntentRes.ActionType.DEBUFF
	p2_charge_dbf.value = 3
	p2_charge_dbf.status_type = "vulnerable"
	p2_charge_dbf.target = IntentRes.TargetType.ALL
	var p2_charge := IntentRes.new()
	p2_charge.action_type = IntentRes.ActionType.CHARGE_UP
	p2_charge.charge_turns = 2
	p2_charge.payoff_intents = [p2_charge_atk, p2_charge_dbf]
	e.counter_window_intent = {"enabled": true}
	# 태양의 불: 페이즈 1·2 에서 신성 화염 약점을 걸고, 다음 공격을 신성 화염으로 바꿔 친다.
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
		[p0i1, p0i2, p0i3, p0i4],
		[p1i_weak, p1i_shift, p1i4, p1i1, p1i2, p1i3],
		[p2i_weak, p2i_shift, p2i4, p2i3, p2i1, p2_charge, p2i2]
	]
	e.intent_pattern = e.phase_patterns[0]
	Counters.boss_attacks(e, 1.25, 1.5, 1.5)
	return e


# ──── API ────
static func elites() -> Array:
	return ["apophis_serpent", "set_tempest", "isis_phantom"]


static func boss() -> String:
	return "ra_horakhty"
