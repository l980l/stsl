# autoload/run/enemy_factory.gd
# 신화와 막에 맞는 적 데이터를 만든다. 신화별 데이터 파일의 목록도 여기 한 곳에만 둔다.
extends RefCounted

const Difficulty := preload("res://autoload/run/difficulty.gd")
const EnemyRes := preload("res://resources/enemy_resource.gd")
const IntentRes := preload("res://resources/intent_resource.gd")
const EliteCounters := preload("res://resources/enemies/elite_counters.gd")
const EscortPacks := preload("res://resources/enemies/escort_packs.gd")
const BuddhistAct1 := preload("res://resources/enemies/buddhist/buddhist_act1.gd")
const DaoistAct1 := preload("res://resources/enemies/daoist/daoist_act1.gd")
const JapaneseAct1 := preload("res://resources/enemies/japanese/japanese_act1.gd")

const MYTHOLOGIES := {
	"greek": {
		"normals": preload("res://resources/enemies/greek/greek_normals.gd"),
		"acts": [
			preload("res://resources/enemies/greek/greek_act1.gd"),
			preload("res://resources/enemies/greek/greek_act2.gd"),
			preload("res://resources/enemies/greek/greek_act3.gd"),
		],
	},
	"egyptian": {
		"normals": preload("res://resources/enemies/egyptian/egyptian_normals.gd"),
		"acts": [
			preload("res://resources/enemies/egyptian/egyptian_act1.gd"),
			preload("res://resources/enemies/egyptian/egyptian_act2.gd"),
			preload("res://resources/enemies/egyptian/egyptian_act3.gd"),
		],
	},
	"norse": {
		"normals": preload("res://resources/enemies/norse/norse_normals.gd"),
		"acts": [
			preload("res://resources/enemies/norse/norse_act1.gd"),
			preload("res://resources/enemies/norse/norse_act2.gd"),
			preload("res://resources/enemies/norse/norse_act3.gd"),
		],
	},
	"buddhist": {
		"normals": preload("res://resources/enemies/buddhist/buddhist_normals.gd"),
		"acts": [
			BuddhistAct1,
			preload("res://resources/enemies/buddhist/buddhist_act2.gd"),
			preload("res://resources/enemies/buddhist/buddhist_act3.gd"),
		],
	},
	"daoist": {
		"normals": preload("res://resources/enemies/daoist/daoist_normals.gd"),
		"acts": [
			DaoistAct1,
			preload("res://resources/enemies/daoist/daoist_act2.gd"),
			preload("res://resources/enemies/daoist/daoist_act3.gd"),
		],
	},
	"japanese": {
		"normals": preload("res://resources/enemies/japanese/japanese_normals.gd"),
		"acts": [
			JapaneseAct1,
			preload("res://resources/enemies/japanese/japanese_act2.gd"),
			preload("res://resources/enemies/japanese/japanese_act3.gd"),
		],
	},
}

const ACT_HP_MULT := {1: 1.0, 2: 1.3, 3: 1.6}
const ACT_DMG_MULT := {1: 1.0, 2: 1.2, 3: 1.4}


# 챕터의 세 막에 하나씩 쓸 신화 (섞기 전)
static func chapter_mythologies(chapter: int) -> Array[String]:
	if chapter != 2:
		return ["greek", "egyptian", "norse"]
	var available: Array[String] = []
	if BuddhistAct1.elites().size() > 0:
		available.append("buddhist")
	if DaoistAct1.elites().size() > 0:
		available.append("daoist")
	if JapaneseAct1.elites().size() > 0:
		available.append("japanese")
	if available.is_empty():
		available = ["buddhist"]
	var pool: Array[String] = []
	for i in range(3):
		pool.append(available[i % available.size()])
	return pool


# 모든 enemy 가 동일 placeholder 사용. battle_scene 가 instantiate 후 set_enemy_id 호출 →
# enemy_name 기반으로 assets/art/enemies/{myth}_{name}.png 로드.
static func placeholder_scene() -> PackedScene:
	return load("res://characters/enemies/enemy_placeholder.tscn")


static func make_normals(myth: String, fn_names: Array) -> Array:
	var scene := placeholder_scene()
	var normals: GDScript = MYTHOLOGIES[myth]["normals"]
	return fn_names.map(func(fn_name: String) -> Resource: return normals.call(fn_name, scene))


# 정예 하나와 호위. living은 살아 있는 영웅 수로, 호위 수와 인원 보정의 기준이다.
static func make_elite(myth: String, act: int, fn_name: String, living: int) -> Array:
	var act_mod: GDScript = MYTHOLOGIES[myth]["acts"][act - 1]
	var scene := placeholder_scene()
	var elite: Resource = act_mod.call(fn_name, scene)
	# 모든 정예 팩토리는 같은 경로로 전투에 들어온다. 여기서 등급을 확정해
	# 기본 속도 폴백이 NORMAL 45가 아니라 ELITE 53을 사용하게 한다.
	elite.grade = EnemyRes.Grade.ELITE
	# 엘리트 배율은 3인 기준이다. 혼자 싸우는 1막 첫 엘리트처럼 인원이 적으면 줄인다.
	EliteCounters.fit_party(elite, living)
	return [elite] + _escorts(myth, act_mod, fn_name, elite, living, scene)


static func make_boss(myth: String, act: int, living: int) -> Array:
	var act_mod: GDScript = MYTHOLOGIES[myth]["acts"][act - 1]
	var fn_name: String = act_mod.boss()
	if fn_name == "":
		push_error("신화 %s Act %d 보스 없음" % [myth, act])
		return []
	var scene := placeholder_scene()
	var boss: Resource = act_mod.call(fn_name, scene)
	return [boss] + _escorts(myth, act_mod, fn_name, boss, living, scene)


static func _escorts(
	myth: String,
	act_mod: GDScript,
	fn_name: String,
	lead: Resource,
	living: int,
	scene: PackedScene,
) -> Array:
	return EscortPacks.build(act_mod, MYTHOLOGIES[myth]["normals"], fn_name, lead, living, scene)


# 막이 오를수록, 난이도가 높을수록 체력과 공격을 올린다.
static func scale_for_act(enemies: Array, act: int, difficulty: int = 0) -> void:
	var hp_mult: float = ACT_HP_MULT.get(act, 1.0) * Difficulty.multiplier(difficulty, "hp")
	var dmg_mult: float = ACT_DMG_MULT.get(act, 1.0) * Difficulty.multiplier(difficulty, "attack")
	for enemy: Resource in enemies:
		# 한 Resource 안에서 intent_pattern이 phase_patterns[0]을 가리키는 보스가
		# 있다. 객체별로 한 번만 변형해야 막 배율이 두 번 곱해지지 않는다.
		if enemy.has_meta("stsl_act_difficulty"):
			continue
		enemy.max_hp = int(enemy.max_hp * hp_mult)
		var scaled: Dictionary = {}
		_scale_attacks_once(enemy.intent_pattern, dmg_mult, scaled)
		for phase_pattern: Array in enemy.phase_patterns:
			_scale_attacks_once(phase_pattern, dmg_mult, scaled)
		enemy.set_meta("stsl_act_difficulty", act)


static func _scale_attacks_once(intents: Array, dmg_mult: float, scaled: Dictionary) -> void:
	for intent: Resource in intents:
		if intent == null:
			continue
		var intent_id: int = intent.get_instance_id()
		if scaled.has(intent_id):
			continue
		scaled[intent_id] = true
		if intent.action_type == IntentRes.ActionType.ATTACK:
			intent.value = int(intent.value * dmg_mult)
		elif intent.action_type == IntentRes.ActionType.CHARGE_UP:
			_scale_attacks_once(intent.payoff_intents, dmg_mult, scaled)
