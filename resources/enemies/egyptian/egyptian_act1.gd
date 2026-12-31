  # resources/enemies/egyptian/egyptian_act1.gd
# 이집트 신화 — Act1 초반 사막 엘리트 3종 + 보스(세크메트)
const EnemyRes = preload("res://resources/enemy_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const Counters = preload("res://resources/enemies/elite_counters.gd")

# ──── 엘리트 3종 ────

static func jackal_warrior(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.egyptian.jackal_warrior"
	e.max_hp = 1700
	e.character_scene = scene
	e.mythology = "egyptian"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 130
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "claw_attack"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 130
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "claw_attack"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.BUFF
	i3.value = 4
	i3.status_type = "strength"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 170
	i4.target = IntentRes.TargetType.LOWEST_HP
	i4.damage_type = "claw_attack"
	e.intent_pattern = [i1, i2, i3, i4]
	# 상성: 결투 견제 — 무리를 불러 일대일을 깬다
	Counters.insert(e, Counters.summon("sand_rat", 1), 2)
	Counters.harden(e, 1)
	return e


static func scarab_queen(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.egyptian.scarab_queen"
	e.max_hp = 1600
	e.character_scene = scene
	e.mythology = "egyptian"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.DEBUFF
	i1.value = 40
	i1.status_type = "poison"
	i1.target = IntentRes.TargetType.ALL
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 100
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "bite_attack"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.BUFF
	i3.value = 40
	i3.status_type = "block"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 140
	i4.target = IntentRes.TargetType.RANDOM
	i4.damage_type = "bite_attack"
	e.intent_pattern = [i1, i2, i3, i4]
	# 상성: 독살 견제 — 독에 익숙한 여왕이 자기 독을 씻는다
	Counters.insert(e, Counters.cleanse("cleanse_poison"), 2)
	Counters.harden(e, 1)
	return e


static func obelisk_guardian(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.egyptian.obelisk_guardian"
	e.max_hp = 2000
	e.character_scene = scene
	e.mythology = "egyptian"
	e.phase_thresholds = [0.5]
	var p0i1 := IntentRes.new()
	p0i1.action_type = IntentRes.ActionType.BUFF
	p0i1.value = 60
	p0i1.status_type = "block"
	var p0i2 := IntentRes.new()
	p0i2.action_type = IntentRes.ActionType.ATTACK
	p0i2.value = 150
	p0i2.target = IntentRes.TargetType.RANDOM
	p0i2.damage_type = "holy_strike"
	var p1i1 := IntentRes.new()
	p1i1.action_type = IntentRes.ActionType.ATTACK
	p1i1.value = 180
	p1i1.target = IntentRes.TargetType.ALL
	p1i1.damage_type = "holy_fire"
	var p1i2 := IntentRes.new()
	p1i2.action_type = IntentRes.ActionType.ATTACK
	p1i2.value = 220
	p1i2.target = IntentRes.TargetType.RANDOM
	p1i2.damage_type = "holy_strike"
	e.phase_patterns = [[p0i1, p0i2], [p1i1, p1i2]]
	e.intent_pattern = e.phase_patterns[0]
	# 상성: 몽골 기병 견제 — 빛줄기가 영웅마다 병사 2명을 쓸어 낸다
	Counters.insert(e, Counters.dispel("tokens", 2), 1)
	Counters.harden(e, 1)
	return e


# ──── 보스 ────

static func sekhmet(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.enemy_name = "enemy.egyptian.sekhmet"
	e.max_hp = 4500
	e.character_scene = scene
	e.mythology = "egyptian"
	e.grade = EnemyRes.Grade.BOSS
	e.phase_thresholds = [0.66, 0.33]
	# 페이즈0
	var p0i1 := IntentRes.new()
	p0i1.action_type = IntentRes.ActionType.ATTACK
	p0i1.value = 160
	p0i1.target = IntentRes.TargetType.RANDOM
	p0i1.damage_type = "blunt"
	var p0i2 := IntentRes.new()
	p0i2.action_type = IntentRes.ActionType.ATTACK
	p0i2.value = 160
	p0i2.target = IntentRes.TargetType.RANDOM
	p0i2.damage_type = "blunt"
	var p0i3 := IntentRes.new()
	p0i3.action_type = IntentRes.ActionType.ATTACK
	p0i3.value = 120
	p0i3.target = IntentRes.TargetType.ALL
	p0i3.damage_type = "blunt"
	# 페이즈1 (66% HP 전환)
	var p1i1 := IntentRes.new()
	p1i1.action_type = IntentRes.ActionType.ATTACK
	p1i1.value = 180
	p1i1.target = IntentRes.TargetType.RANDOM
	p1i1.damage_type = "blunt"
	var p1i2 := IntentRes.new()
	p1i2.action_type = IntentRes.ActionType.DEBUFF
	p1i2.value = 2
	p1i2.status_type = "weak"
	p1i2.target = IntentRes.TargetType.ALL
	var p1i3 := IntentRes.new()
	p1i3.action_type = IntentRes.ActionType.ATTACK
	p1i3.value = 200
	p1i3.target = IntentRes.TargetType.ALL
	p1i3.damage_type = "blunt"
	# 페이즈2 (33% HP 전환)
	var p2i1 := IntentRes.new()
	p2i1.action_type = IntentRes.ActionType.BUFF
	p2i1.value = 10
	p2i1.status_type = "strength"
	var p2i2 := IntentRes.new()
	p2i2.action_type = IntentRes.ActionType.ATTACK
	p2i2.value = 220
	p2i2.target = IntentRes.TargetType.ALL
	p2i2.damage_type = "blunt"
	var p2i3 := IntentRes.new()
	p2i3.action_type = IntentRes.ActionType.ATTACK
	p2i3.value = 260
	p2i3.target = IntentRes.TargetType.LOWEST_HP
	p2i3.damage_type = "blunt"
	# 페이즈 2 — 사자의 분노 차지업 (counter 가능): 2턴 후 220 ALL blunt 폭격
	var p2_charge_atk := IntentRes.new()
	p2_charge_atk.action_type = IntentRes.ActionType.ATTACK
	p2_charge_atk.value = 220
	p2_charge_atk.target = IntentRes.TargetType.ALL
	p2_charge_atk.damage_type = "blunt"
	var p2_charge := IntentRes.new()
	p2_charge.action_type = IntentRes.ActionType.CHARGE_UP
	p2_charge.charge_turns = 2
	p2_charge.payoff_intents = [p2_charge_atk]
	e.counter_window_intent = {"enabled": true}
	# 사자 여신의 화염: 페이즈 1 에서 화염 약점을 걸고, 다음 공격을 화염으로 바꿔 친다.
	var p1i_weak := IntentRes.new()
	p1i_weak.action_type = IntentRes.ActionType.SPECIAL
	p1i_weak.value = 3
	p1i_weak.status_type = "mech:hero_weakness:inflict:fire"
	p1i_weak.target = IntentRes.TargetType.ALL
	p1i_weak.play_animation = "debuff"
	var p1i_shift := IntentRes.new()
	p1i_shift.action_type = IntentRes.ActionType.SPECIAL
	p1i_shift.value = 1
	p1i_shift.status_type = "mech:hero_weakness:shift:fire"
	p1i_shift.play_animation = "buff"
	e.mechanics.append({"id": "hero_weakness"})
	e.phase_patterns = [
		[p0i1, p0i2, p0i3],
		[p1i_weak, p1i_shift, p1i3, p1i2, p1i1],
		[p2i1, p2_charge, p2i2, p2i3]
	]
	e.intent_pattern = e.phase_patterns[0]
	e.charm_resistance = 20
	return e

# ──── API ────

static func elites() -> Array:
	return ["jackal_warrior", "scarab_queen", "obelisk_guardian"]


static func boss() -> String:
	return "sekhmet"


# 호위. 형식은 resources/enemies/escort_packs.gd
static func escorts() -> Dictionary:
	return {"scarab_queen": {"pack": ["scarab", "scarab"], "escort_scale": 0.9}}
