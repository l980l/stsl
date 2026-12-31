# resources/enemies/daoist/daoist_normals.gd
# 도교 신화 — 일반 적 20종 + 인카운터 10개 (난이도 오름차순)
const EnemyRes = preload("res://resources/enemy_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")

# ──── 기존 6종 (재배치) ────

static func child_immortal(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.child_immortal"
	e.max_hp = 280
	e.character_scene = scene
	e.mythology = "daoist"
	e.signatures_enabled = false  # 인카운터 #1
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 50
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "slash"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 50
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "slash"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.BUFF
	i3.value = 1
	i3.status_type = "strength"
	e.intent_pattern = [i1, i2, i3]
	return e


static func dao_disciple(scene: PackedScene) -> Resource:
	# 도교 부적 봉인 — 영웅 1명에 silence 1턴 (카드 사용 불가)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.dao_disciple"
	e.max_hp = 300
	e.character_scene = scene
	e.mythology = "daoist"
	e.signatures_enabled = false  # 인카운터 #2
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.DEBUFF
	i1.value = 1
	i1.status_type = "silence"
	i1.target = IntentRes.TargetType.RANDOM
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.BUFF
	i2.value = 1
	i2.status_type = "strength"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.BUFF
	i3.value = 2
	i3.status_type = "strength"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 120
	i4.target = IntentRes.TargetType.RANDOM
	i4.damage_type = "holy_slash"
	e.intent_pattern = [i1, i2, i3, i4]
	return e


static func hermit_ghost(scene: PackedScene) -> Resource:
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.hermit_ghost"
	e.max_hp = 340
	e.character_scene = scene
	e.mythology = "daoist"
	e.signatures_enabled = false  # 인카운터 #3
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 70
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "slash"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.BUFF
	i2.value = 1
	i2.status_type = "strength"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 90
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "slash"
	e.intent_pattern = [i1, i2, i3]
	e.mechanics.append({"id": "husk", "pct_revive": 50})
	return e


static func mountain_spirit(scene: PackedScene) -> Resource:
	# T1-BERSERK: HP 50% 미만 strength +2 (산신령의 분노)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.mountain_spirit"
	e.max_hp = 380
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.DEBUFF
	i1.value = 2
	i1.status_type = "vulnerable"
	i1.target = IntentRes.TargetType.RANDOM
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 80
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "slash"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 60
	i3.target = IntentRes.TargetType.ALL
	i3.damage_type = "slash"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.DEBUFF
	i4.value = 1
	i4.status_type = "vulnerable"
	i4.target = IntentRes.TargetType.ALL
	e.intent_pattern = [i1, i2, i3, i4]
	e.phase_thresholds = [0.5]
	e.phase_buffs = [[{"status": "strength", "value": 2}]]
	return e


static func celestial_soldier(scene: PackedScene) -> Resource:
	# T1-BERSERK: HP 50% 미만 strength +3 (천병 분노)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.celestial_soldier"
	e.max_hp = 450
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 50
	i1.status_type = "block"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 110
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "slash"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 90
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "slash"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.BUFF
	i4.value = 30
	i4.status_type = "block"
	e.intent_pattern = [i1, i2, i3, i4]
	e.phase_thresholds = [0.5]
	e.phase_buffs = [[{"status": "strength", "value": 3}]]
	return e


static func azure_guardian(scene: PackedScene) -> Resource:
	# T2-GUARD: 동료에게 block 부여 (청룡 수호자)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.azure_guardian"
	e.max_hp = 520
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 1
	i1.status_type = "strength"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.BUFF_ALLY
	i2.value = 25
	i2.status_type = "block"
	i2.target = IntentRes.TargetType.LOWEST_HP
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 100
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "slash"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 120
	i4.target = IntentRes.TargetType.RANDOM
	i4.damage_type = "slash"
	e.intent_pattern = [i1, i2, i3, i4]
	return e


# ──── 신규 14종 ────

static func thunder_messenger(scene: PackedScene) -> Resource:
	# T1-BERSERK: HP 50% 미만 strength +2 (벼락 사자 분노)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.thunder_messenger"
	e.max_hp = 320
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 75
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "holy_slash"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.DEBUFF
	i2.value = 1
	i2.status_type = "vulnerable"
	i2.target = IntentRes.TargetType.RANDOM
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 75
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "holy_slash"
	e.intent_pattern = [i1, i2, i3]
	e.phase_thresholds = [0.5]
	e.phase_buffs = [[{"status": "strength", "value": 2}]]
	return e


static func immortal_sprite(scene: PackedScene) -> Resource:
	# T1-DESPERATE: HP 30% 미만 strength +2 (소선 마지막 광기)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.immortal_sprite"
	e.max_hp = 260
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 55
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "holy_slash"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 55
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "holy_slash"
	e.intent_pattern = [i1, i2]
	e.phase_thresholds = [0.3]
	e.phase_buffs = [[{"status": "strength", "value": 2}]]
	return e


static func cloud_beast(scene: PackedScene) -> Resource:
	# T1-BERSERK: HP 50% 미만 strength +3 (구름 짐승의 광기)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.cloud_beast"
	e.max_hp = 310
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 1
	i1.status_type = "strength"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 75
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "blunt"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 75
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "blunt"
	e.intent_pattern = [i1, i2, i3]
	e.phase_thresholds = [0.5]
	e.phase_buffs = [[{"status": "strength", "value": 3}]]
	return e


static func jade_puppet(scene: PackedScene) -> Resource:
	# DEATH-RATTLE: 죽을 때 ALL weak +1 (옥인형 파편)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.jade_puppet"
	e.max_hp = 290
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.DEBUFF
	i1.value = 2
	i1.status_type = "weak"
	i1.target = IntentRes.TargetType.RANDOM
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 65
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "blunt"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 65
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "blunt"
	e.intent_pattern = [i1, i2, i3]
	var dt := IntentRes.new()
	dt.action_type = IntentRes.ActionType.DEBUFF
	dt.value = 1
	dt.status_type = "weak"
	dt.target = IntentRes.TargetType.ALL
	e.death_trigger = dt
	return e


static func river_spirit(scene: PackedScene) -> Resource:
	# T2-HEALER: LOWEST_HP 동료 HP +20 (강의 정령 치유)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.river_spirit"
	e.max_hp = 300
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.HEAL_ALLY
	i1.value = 20
	i1.target = IntentRes.TargetType.LOWEST_HP
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.DEBUFF
	i2.value = 1
	i2.status_type = "vulnerable"
	i2.target = IntentRes.TargetType.RANDOM
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 70
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "poison"
	e.intent_pattern = [i1, i2, i3]
	return e


static func elder_hermit(scene: PackedScene) -> Resource:
	# T2-HEALER: 매 사이클 LOWEST_HP 동료 HP +25 회복 (도사 장로)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.elder_hermit"
	e.max_hp = 390
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.HEAL_ALLY
	i1.value = 25
	i1.target = IntentRes.TargetType.LOWEST_HP
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 80
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "holy_slash"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 80
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "holy_slash"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.BUFF
	i4.value = 1
	i4.status_type = "strength"
	e.intent_pattern = [i1, i2, i3, i4]
	return e


static func fire_salamander(scene: PackedScene) -> Resource:
	# T1-DESPERATE: HP 30% 미만 strength +3 (불도룡뇽 마지막 폭주)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.fire_salamander"
	e.max_hp = 330
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 80
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "fire"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 80
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "fire"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.BUFF
	i3.value = 1
	i3.status_type = "strength"
	e.intent_pattern = [i1, i2, i3]
	e.phase_thresholds = [0.3]
	e.phase_buffs = [[{"status": "strength", "value": 3}]]
	return e


static func iron_guard(scene: PackedScene) -> Resource:
	# T2-GUARD: 매 사이클 동료에게 block 부여 + 자기 block (철위 수호)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.iron_guard"
	e.max_hp = 350
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 30
	i1.status_type = "block"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.BUFF_ALLY
	i2.value = 20
	i2.status_type = "block"
	i2.target = IntentRes.TargetType.LOWEST_HP
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 90
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "blunt"
	e.intent_pattern = [i1, i2, i3]
	return e


static func wind_sprite(scene: PackedScene) -> Resource:
	# T1-BERSERK: HP 50% 미만 strength +2 (바람 정령 회오리)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.wind_sprite"
	e.max_hp = 270
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.ATTACK
	i1.value = 60
	i1.target = IntentRes.TargetType.RANDOM
	i1.damage_type = "slash"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 60
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "slash"
	var i3 := IntentRes.new()
	# 바람의 가속 — 본인 speed_bonus 3 (3턴 일정 효과, 컨셉 빠른 정령)
	i3.action_type = IntentRes.ActionType.BUFF
	i3.value = 3
	i3.status_type = "speed_bonus"
	i3.duration = 3
	e.intent_pattern = [i1, i2, i3]
	e.phase_thresholds = [0.5]
	e.phase_buffs = [[{"status": "strength", "value": 2}]]
	return e


static func earth_dragon(scene: PackedScene) -> Resource:
	# DEATH-RATTLE: 죽을 때 동료 strength +2 (토룡 원혼)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.earth_dragon"
	e.max_hp = 310
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 1
	i1.status_type = "strength"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 75
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "blunt"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 75
	i3.target = IntentRes.TargetType.RANDOM
	i3.damage_type = "bite_attack"
	e.intent_pattern = [i1, i2, i3]
	var dt := IntentRes.new()
	dt.action_type = IntentRes.ActionType.BUFF_ALLY
	dt.value = 2
	dt.status_type = "strength"
	e.death_trigger = dt
	return e


static func celestial_lion(scene: PackedScene) -> Resource:
	# T1-BERSERK: HP 50% 미만 strength +3 (천견 분노)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.celestial_lion"
	e.max_hp = 480
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 1
	i1.status_type = "strength"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 110
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "holy_slash"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 110
	i3.target = IntentRes.TargetType.LOWEST_HP
	i3.damage_type = "holy_arrow"
	e.intent_pattern = [i1, i2, i3]
	e.phase_thresholds = [0.5]
	e.phase_buffs = [[{"status": "strength", "value": 3}]]
	return e


static func nine_tailed_spirit(scene: PackedScene) -> Resource:
	# T2-DEATH-RATTLE: 죽을 때 구미호의 원한 — 동료 strength +3
	# MIMIC: 여우 분신 — 영웅 누적 데미지 30% 반사 (분신 컨셉)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.nine_tailed_spirit"
	e.max_hp = 450
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.DEBUFF
	i1.value = 2
	i1.status_type = "weak"
	i1.target = IntentRes.TargetType.RANDOM
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 105
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "curse"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.MIMIC
	i3.value = 30
	i3.target = IntentRes.TargetType.LOWEST_HP
	i3.play_animation = "debuff"
	e.intent_pattern = [i1, i2, i3]
	var dt := IntentRes.new()
	dt.action_type = IntentRes.ActionType.BUFF_ALLY
	dt.value = 3
	dt.status_type = "strength"
	e.death_trigger = dt
	return e


static func dragon_king_child(scene: PackedScene) -> Resource:
	# T3-MARK: 용왕 자식의 봉인 — LOWEST_HP 영웅 마킹 → 이후 ATTACK +50%
	# 밸런스 튜닝: ATK 130→160, ALL 100→120 (daoist #9 평탄 해결)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.dragon_king_child"
	e.max_hp = 720
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.BUFF
	i1.value = 60
	i1.status_type = "block"
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.MARK_TARGET
	i2.target = IntentRes.TargetType.LOWEST_HP
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 160
	i3.target = IntentRes.TargetType.LOWEST_HP
	i3.damage_type = "holy_arrow"
	var i4 := IntentRes.new()
	i4.action_type = IntentRes.ActionType.ATTACK
	i4.value = 120
	i4.target = IntentRes.TargetType.ALL
	i4.damage_type = "holy_fire"
	e.intent_pattern = [i1, i2, i3, i4]
	return e


static func immortal_warrior(scene: PackedScene) -> Resource:
	# T3-SACRIFICE: 자기 HP -40 → strength +4 (불사 전사의 헌신) + 인카운터 #10 보스급
	# 밸런스 튜닝: ATK 140→160 (daoist #9 강화)
	var e := EnemyRes.new()
	e.enemy_name = "enemy.daoist.immortal_warrior"
	e.max_hp = 680
	e.character_scene = scene
	e.mythology = "daoist"
	var i1 := IntentRes.new()
	i1.action_type = IntentRes.ActionType.SACRIFICE
	i1.value = 4
	var i2 := IntentRes.new()
	i2.action_type = IntentRes.ActionType.ATTACK
	i2.value = 160
	i2.target = IntentRes.TargetType.RANDOM
	i2.damage_type = "slash"
	var i3 := IntentRes.new()
	i3.action_type = IntentRes.ActionType.ATTACK
	i3.value = 160
	i3.target = IntentRes.TargetType.LOWEST_HP
	i3.damage_type = "slash"
	e.intent_pattern = [i1, i2, i3]
	return e


# ──── 인카운터 조합 테이블 (난이도 오름차순 1~10) ────

static func encounters() -> Array:
	return [
		["child_immortal"],
		["dao_disciple", "dao_disciple"],
		["hermit_ghost"],
		["mountain_spirit", "thunder_messenger"],
		["immortal_sprite", "immortal_sprite", "immortal_sprite"],
		["cloud_beast", "jade_puppet", "river_spirit"],
		["elder_hermit", "elder_hermit", "celestial_soldier"],
		["fire_salamander", "iron_guard", "wind_sprite", "earth_dragon"],
		["azure_guardian", "celestial_lion", "nine_tailed_spirit"],
		["dragon_king_child", "immortal_warrior"],
	]


# 같은 단계(1~10)가 뽑혔을 때 encounters() 의 조합과 번갈아 나오는 조합. 한 단계에 하나까지, 혼자인 영웅은 6단계까지만 만난다.
static func encounter_variants() -> Array:
	return [
		{"stage": 6, "pack": ["nine_tailed_spirit", "elder_hermit"]},
		{"stage": 8, "pack": ["dao_disciple", "dao_disciple", "immortal_warrior"]},
		{"stage": 9, "pack": ["dragon_king_child", "wind_sprite", "celestial_lion"]},
	]
