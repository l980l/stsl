# scenes/tutorial/lessons.gd
# 튜토리얼 레슨 목록과, 레슨들이 함께 쓰는 재료(카드·적·예고 만들기).
#
# 레슨 파일(lessons/lesson_<id>.gd)은 아래 다섯 함수로 이루어진다.
#   mythology() -> String        배경 신화
#   decks() -> Dictionary        영웅 id → 카드 배열. 적힌 순서대로 영웅 자리에 선다
#   hands() -> Dictionary        영웅 id → 차례마다 손에 들어올 카드 이름 배열의 배열. 다 쓰면 보통 뽑기로 돌아간다
#   enemy() -> EnemyResource
#   steps() -> Array             tutorial_coach.gd 가 읽는 안내. 형식은 그 파일 머리말에 있다
extends RefCounted

const CardRevision := preload("res://resources/cards/card_revision_v3.gd")
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")

const ORDER: Array[String] = ["first_battle", "together", "myth"]
const _PATH := "res://scenes/tutorial/lessons/lesson_%s.gd"


static func has(id: String) -> bool:
	return id in ORDER


static func script_of(id: String) -> GDScript:
	return load(_PATH % id)


## 다음 레슨 id. 마지막이면 "".
static func next_of(id: String) -> String:
	var i := ORDER.find(id)
	return ORDER[i + 1] if i >= 0 and i + 1 < ORDER.size() else ""


# ── 레슨 재료 ──

## 영웅 카드 파일에서 카드를 꺼낸다. 실제 게임과 같은 효과·그림·번역을 쓴다.
static func cards(hero_id: String, names: Array) -> Array:
	var source: GDScript = load("res://resources/cards/cards_%s.gd" % hero_id)
	return CardRevision.apply_all(
			names.map(func(n: String) -> Resource: return source.call("_" + n))
	)


static func card_name(hero_id: String, name: String) -> String:
	return "card.%s.%s.name" % [hero_id, name]


## 실제 몬스터의 그림을 쓰되 체력과 행동은 레슨에 맞춘 적. 숫자는 전투 화면에 보이는 그대로 적는다.
static func make_enemy(enemy_name: String, hp: int, intents: Array) -> EnemyResource:
	var e := EnemyResource.new()
	e.enemy_name = enemy_name
	e.grade = EnemyResource.Grade.NORMAL
	e.max_hp = hp
	e.signatures_enabled = false
	e.character_scene = load("res://characters/enemies/enemy_placeholder.tscn")
	e.intent_pattern = intents
	e.set_meta(SmallNumbers.PROFILE_META, true)  # 이미 전투 화면의 수치다
	return e


static func attack(damage: int) -> IntentResource:
	var it := IntentResource.new()
	it.action_type = IntentResource.ActionType.ATTACK
	it.value = damage
	it.damage_type = "blunt"
	return it


static func gather_strength(amount: int) -> IntentResource:
	var it := IntentResource.new()
	it.action_type = IntentResource.ActionType.BUFF
	it.status_type = "strength"
	it.value = amount
	return it


static func charge(damage: int) -> IntentResource:
	var it := IntentResource.new()
	it.action_type = IntentResource.ActionType.CHARGE_UP
	it.charge_turns = 2
	it.payoff_intents = [attack(damage)]
	return it
