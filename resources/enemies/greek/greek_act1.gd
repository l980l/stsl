  # resources/enemies/greek/greek_act1.gd
# 그리스 신화 — Act1 엘리트 4종 + 보스(히드라)
const EnemyRes = preload("res://resources/enemy_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const Counters = preload("res://resources/enemies/elite_counters.gd")

# ──── 엘리트 4종 ────

static func minotaur(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.greek.minotaur"
	e.max_hp = 2000
	e.character_scene = scene
	e.mythology = "greek"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 150
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "blunt"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 150
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "blunt"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 260
	i3.target = IntentRes.TargetType.ALL
	i3.damage_type = "claw_attack"
	e.intent_pattern = [i1, i2, i3]
	e.charm_resistance = 20
	# 상성: 군단 견제 — 날뛰며 영웅마다 병사 2명을 쓸어 낸다
	Counters.insert(e, Counters.dispel("tokens", 2), 2)
	Counters.harden(e, 1, 2.8)
	return e


static func medusa(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.greek.medusa"
	e.max_hp = 1700
	e.character_scene = scene
	e.mythology = "greek"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 130
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "curse"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.DEBUFF
	i2.value = 2
	i2.status_type = "weak"
	i2.target = IntentRes.TargetType.ALL
	# 석화의 시선 — 한 턴에 시선 광선(curse 60) + 석화 stun 1 동시 발동 (hannya 와 동일 구조)
	var gaze_atk := IntentRes.new()
	gaze_atk.action_type = IntentRes.ActionType.ATTACK
	gaze_atk.value = 60
	gaze_atk.target = IntentRes.TargetType.LAST_ATTACKER
	gaze_atk.damage_type = "curse"
	var gaze_stun := IntentRes.new()
	gaze_stun.action_type = IntentRes.ActionType.DEBUFF
	gaze_stun.value = 1
	gaze_stun.status_type = "stun"
	gaze_stun.target = IntentRes.TargetType.LAST_ATTACKER
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.CHARGE_UP
	i3.charge_turns = 1
	i3.payoff_intents = [gaze_atk, gaze_stun]
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 180
	i4.target = IntentRes.TargetType.RANDOM
	i4.damage_type = "curse"
	e.intent_pattern = [i1, i2, i3, i4]
	e.charm_resistance = 20
	# 상성: 조종 견제 — 그녀의 눈빛은 홀리지 않는다
	e.charm_resistance = 60
	Counters.harden(e, 1)
	e.mechanics.append(
			{
				"id": "petrify_gaze",
				"n_stacks": 3,
				"n_self_stacks": 3,
				"n_self_step": 2,
				"n_mirror_per_turn": 1,
			}
	)
	return e


static func gorgon(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.greek.gorgon"
	e.max_hp = 1800
	e.character_scene = scene
	e.mythology = "greek"
	e.phase_thresholds = [0.5]
	var p0i1 := IntentRes.new()
	p0i1.action_type = IntentRes.ActionType.ATTACK
	p0i1.value = 140
	p0i1.target = IntentRes.TargetType.RANDOM
	p0i1.damage_type = "claw_attack"
	var p0i2 := IntentRes.new()
	p0i2.action_type = IntentRes.ActionType.DEBUFF
	p0i2.value = 1
	p0i2.status_type = "vulnerable"
	p0i2.target = IntentRes.TargetType.RANDOM
	var p0i3 := IntentRes.new()
	p0i3.action_type = IntentRes.ActionType.BUFF
	p0i3.value = 1
	p0i3.status_type = "strength"
	var p0i4 := IntentRes.new()
	p0i4.action_type = IntentRes.ActionType.DEBUFF
	p0i4.value = 1
	p0i4.status_type = "vulnerable"
	p0i4.target = IntentRes.TargetType.RANDOM
	var p0i5 := IntentRes.new()
	p0i5.action_type = IntentRes.ActionType.ATTACK
	p0i5.value = 140
	p0i5.target = IntentRes.TargetType.RANDOM
	p0i5.damage_type = "claw_attack"
	var p0i6 := IntentRes.new()
	p0i6.action_type = IntentRes.ActionType.DEBUFF
	p0i6.value = 1
	p0i6.status_type = "vulnerable"
	p0i6.target = IntentRes.TargetType.ALL
	var p1i1 := IntentRes.new()
	p1i1.action_type = IntentRes.ActionType.ATTACK
	p1i1.value = 160
	p1i1.target = IntentRes.TargetType.RANDOM
	p1i1.damage_type = "claw_attack"
	var p1i2 := IntentRes.new()
	p1i2.action_type = IntentRes.ActionType.DEBUFF
	p1i2.value = 2
	p1i2.status_type = "vulnerable"
	p1i2.target = IntentRes.TargetType.RANDOM
	var p1i3 := IntentRes.new()
	p1i3.action_type = IntentRes.ActionType.ATTACK
	p1i3.value = 160
	p1i3.target = IntentRes.TargetType.ALL
	p1i3.damage_type = "curse"
	e.phase_patterns = [[p0i1, p0i2, p0i3, p0i4, p0i5, p0i6], [p1i1, p1i2, p1i3]]
	e.intent_pattern = e.phase_patterns[0]
	e.charm_resistance = 20
	# 상성: 이도류 견제 — 청동 비늘 가시
	Counters.insert(e, Counters.thorns(20), 0)
	Counters.harden(e, 1)
	return e


static func scylla(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.grade = EnemyRes.Grade.ELITE
	e.enemy_name = "enemy.greek.scylla"
	e.max_hp = 1900
	e.character_scene = scene
	e.mythology = "greek"
	e.phase_thresholds = [0.5]
	var p0i1 := IntentRes.new()
	p0i1.action_type = IntentRes.ActionType.ATTACK
	p0i1.value = 100
	p0i1.target = IntentRes.TargetType.RANDOM
	p0i1.damage_type = "slash"
	var p0i2 := IntentRes.new()
	p0i2.action_type = IntentRes.ActionType.ATTACK
	p0i2.value = 100
	p0i2.target = IntentRes.TargetType.RANDOM
	p0i2.damage_type = "slash"
	var p0i3 := IntentRes.new()
	p0i3.action_type = IntentRes.ActionType.DEBUFF
	p0i3.value = 30
	p0i3.status_type = "poison"
	p0i3.target = IntentRes.TargetType.RANDOM
	var p0i4 := IntentRes.new()
	p0i4.action_type = IntentRes.ActionType.ATTACK
	p0i4.value = 80
	p0i4.target = IntentRes.TargetType.RANDOM
	p0i4.damage_type = "slash"
	var p0i5 := IntentRes.new()
	p0i5.action_type = IntentRes.ActionType.ATTACK
	p0i5.value = 100
	p0i5.target = IntentRes.TargetType.RANDOM
	p0i5.damage_type = "slash"
	var p0i6 := IntentRes.new()
	p0i6.action_type = IntentRes.ActionType.ATTACK
	p0i6.value = 100
	p0i6.target = IntentRes.TargetType.RANDOM
	p0i6.damage_type = "slash"
	var p0i7 := IntentRes.new()
	p0i7.action_type = IntentRes.ActionType.ATTACK
	p0i7.value = 120
	p0i7.target = IntentRes.TargetType.ALL
	p0i7.damage_type = "slash"
	var p1i1 := IntentRes.new()
	p1i1.action_type = IntentRes.ActionType.ATTACK
	p1i1.value = 160
	p1i1.target = IntentRes.TargetType.RANDOM
	p1i1.damage_type = "slash"
	var p1i2 := IntentRes.new()
	p1i2.action_type = IntentRes.ActionType.DEBUFF
	p1i2.value = 50
	p1i2.status_type = "poison"
	p1i2.target = IntentRes.TargetType.ALL
	var p1i3 := IntentRes.new()
	p1i3.action_type = IntentRes.ActionType.ATTACK
	p1i3.value = 160
	p1i3.target = IntentRes.TargetType.RANDOM
	p1i3.damage_type = "slash"
	e.phase_patterns = [[p0i1, p0i2, p0i3, p0i4, p0i5, p0i6, p0i7], [p1i1, p1i2, p1i3]]
	e.intent_pattern = e.phase_patterns[0]
	e.charm_resistance = 20
	# 상성: 학익진 견제 — 여섯 머리가 영웅마다 병사 2명을 낚아챈다
	Counters.insert(e, Counters.dispel("tokens", 2), 2)
	Counters.harden(e, 1)
	return e


# ──── 보스 ────

static func hydra(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.enemy_name = "enemy.greek.hydra"
	e.max_hp = 4500
	e.character_scene = scene
	e.mythology = "greek"
	e.grade = EnemyRes.Grade.BOSS
	e.phase_thresholds = [0.66, 0.33]
	var p0i1 := IntentRes.new()
	p0i1.action_type = IntentRes.ActionType.ATTACK
	p0i1.value = 180
	p0i1.target = IntentRes.TargetType.RANDOM
	p0i1.damage_type = "acid_spray"
	var p0i2 := IntentRes.new()
	p0i2.action_type = IntentRes.ActionType.ATTACK
	p0i2.value = 180
	p0i2.target = IntentRes.TargetType.RANDOM
	p0i2.damage_type = "acid_spray"
	var p0i3 := IntentRes.new()
	p0i3.action_type = IntentRes.ActionType.ATTACK
	p0i3.value = 140
	p0i3.target = IntentRes.TargetType.ALL
	p0i3.damage_type = "acid_spray"
	var p1i1 := IntentRes.new()
	p1i1.action_type = IntentRes.ActionType.ATTACK
	p1i1.value = 200
	p1i1.target = IntentRes.TargetType.RANDOM
	p1i1.damage_type = "acid_spray"
	var p1i2 := IntentRes.new()
	p1i2.action_type = IntentRes.ActionType.ATTACK
	p1i2.value = 200
	p1i2.target = IntentRes.TargetType.RANDOM
	p1i2.damage_type = "acid_spray"
	var p1i3 := IntentRes.new()
	p1i3.action_type = IntentRes.ActionType.ATTACK
	p1i3.value = 160
	p1i3.target = IntentRes.TargetType.ALL
	p1i3.damage_type = "acid_spray"
	var p1i4 := IntentRes.new()
	p1i4.action_type = IntentRes.ActionType.ATTACK
	p1i4.value = 220
	p1i4.target = IntentRes.TargetType.LOWEST_HP
	p1i4.damage_type = "acid_spray"
	var p2i1 := IntentRes.new()
	p2i1.action_type = IntentRes.ActionType.ATTACK
	p2i1.value = 240
	p2i1.target = IntentRes.TargetType.RANDOM
	p2i1.damage_type = "acid_spray"
	var p2i2 := IntentRes.new()
	p2i2.action_type = IntentRes.ActionType.ATTACK
	p2i2.value = 240
	p2i2.target = IntentRes.TargetType.RANDOM
	p2i2.damage_type = "acid_spray"
	var p2i3 := IntentRes.new()
	p2i3.action_type = IntentRes.ActionType.ATTACK
	p2i3.value = 200
	p2i3.target = IntentRes.TargetType.ALL
	p2i3.damage_type = "acid_spray"
	var p2i4 := IntentRes.new()
	p2i4.action_type = IntentRes.ActionType.ATTACK
	p2i4.value = 260
	p2i4.target = IntentRes.TargetType.LOWEST_HP
	p2i4.damage_type = "acid_spray"
	var p2i5 := IntentRes.new()
	p2i5.action_type = IntentRes.ActionType.DEBUFF
	p2i5.value = 2
	p2i5.status_type = "vulnerable"
	p2i5.target = IntentRes.TargetType.ALL
	# p2i6 — 광폭화 단계 다머리 가속 (보스 self speed_bonus 4 / 3턴)
	var p2i6 := IntentRes.new()
	p2i6.action_type = IntentRes.ActionType.BUFF
	p2i6.value = 4
	p2i6.status_type = "speed_bonus"
	p2i6.duration = 3
	# 페이즈 2 — 9개 머리 일제 독숨 차지업 (counter 가능): 2턴 숨고르기 후 260 LOWEST_HP poison + poison 4 ALL
	var p2_charge_atk := IntentRes.new()
	p2_charge_atk.action_type = IntentRes.ActionType.ATTACK
	p2_charge_atk.value = 260
	p2_charge_atk.target = IntentRes.TargetType.LOWEST_HP
	p2_charge_atk.damage_type = "acid_spray"
	var p2_charge_dbf := IntentRes.new()
	p2_charge_dbf.action_type = IntentRes.ActionType.DEBUFF
	p2_charge_dbf.value = 40
	p2_charge_dbf.status_type = "poison"
	p2_charge_dbf.target = IntentRes.TargetType.ALL
	var p2_charge := IntentRes.new()
	p2_charge.action_type = IntentRes.ActionType.CHARGE_UP
	p2_charge.charge_turns = 2
	p2_charge.payoff_intents = [p2_charge_atk, p2_charge_dbf]
	e.counter_window_intent = {"enabled": true}
	# 독니: 페이즈 1 에서 독 약점을 걸고, 다음 공격을 독으로 바꿔 친다.
	var p1i_weak := IntentRes.new()
	p1i_weak.action_type = IntentRes.ActionType.SPECIAL
	p1i_weak.value = 3
	p1i_weak.status_type = "mech:hero_weakness:inflict:poison"
	p1i_weak.target = IntentRes.TargetType.ALL
	p1i_weak.play_animation = "debuff"
	var p1i_shift := IntentRes.new()
	p1i_shift.action_type = IntentRes.ActionType.SPECIAL
	p1i_shift.value = 1
	p1i_shift.status_type = "mech:hero_weakness:shift:poison"
	p1i_shift.play_animation = "buff"
	e.mechanics.append({"id": "hero_weakness"})
	# 라운드 피해가 최대 체력의 10% 에 못 미치면 회복하고, 페이즈가 바뀔 때마다 머리를 하나 부른다.
	e.mechanics.append(
			{"id": "hydra_regrow", "pct_threshold": 10, "pct_heal": 4, "n_max": 6, "n_heads": 1}
	)
	e.phase_patterns = [
		[p0i1, p0i2, p0i3],
		[p1i1, p1i_weak, p1i_shift, p1i4, p1i3, p1i2],
		[p2i1, p2i2, p2_charge, p2i3, p2i4, p2i5, p2i6]
	]
	e.intent_pattern = e.phase_patterns[0]
	e.charm_resistance = 20
	Counters.boss_attacks(e, 1.0, 2.5)
	return e

# ──── API ────

static func elites() -> Array:
	return ["minotaur", "scylla", "gorgon", "medusa"]


static func boss() -> String:
	return "hydra"


# 호위. 형식은 resources/enemies/escort_packs.gd
static func escorts() -> Dictionary:
	return {"medusa": {"pack": ["snake", "snake"], "escort_scale": 0.6, "main_atk": 0.9}}
