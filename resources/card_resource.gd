# resources/card_resource.gd
class_name CardResource
extends Resource

enum CardType { ATTACK, SKILL, POWER }

enum Rarity {
	COMMON,     # 1강까지
	UNCOMMON,   # 1강까지
	RARE,       # 1강까지
	LEGENDARY,  # 1강까지
	DIVINE,     # 1강까지
}

@export var card_name: String = ""
@export var owner_id: String = ""
@export var cost: int = 1
@export var card_type: CardType = CardType.ATTACK
@export var rarity: Rarity = Rarity.COMMON
@export var upgrade_level: int = 0
@export var combat_unit_version: int = 1  # 1: legacy authoring, 2: live small integers
@export var effects: Array = []
@export var description: String = ""
@export var art: Texture2D
@export var play_animation: String = ""
@export var archetype: Array[String] = []  # 다중 archetype 지원. 빈 배열 = 무소속.
@export var is_exhaust: bool = false   # 사용 후 소멸
@export var is_ethereal: bool = false  # 턴 끝 손에 있으면 소멸
@export var is_retain: bool = false    # 턴 끝 손에 남음
@export var is_innate: bool = false    # 전투 시작 시 손패 보장
# 카드별 명시 강화 비용. -1이면 비용을 바꾸지 않는다.
@export var upgrade_cost: int = -1
# true면 이 카드의 효과는 명시된 upgrade_* 값만 바꾼다.
@export var has_explicit_upgrade: bool = false
# 이번 런 동안 이 카드가 자란 양 (학살의 칸: 처치할 때마다 피해가 는다). 덱과 함께 저장된다.
@export var run_bonus: int = 0

# 자라는 효과의 현재 값과 강화 값을 함께 올린다. 그래서 설명·미리보기·강화가 따로 계산할 필요가 없다.
func grow_run_bonus(effect: Resource, amount: int, cap: int) -> int:
	var add: int = mini(amount, cap - run_bonus)
	if add <= 0:
		return 0
	run_bonus += add
	effect.value += add
	if effect.upgrade_value >= 0:
		effect.upgrade_value += add
	return add

# 저장된 런을 불러올 때: 카탈로그에서 새로 만든 카드에 그동안 자란 양을 다시 얹는다.
func restore_run_bonus(amount: int) -> void:
	if amount <= 0:
		return
	run_bonus = amount
	for effect in effects:
		if effect.rule_id == "kill_growth_damage":
			effect.value += amount
			if effect.upgrade_value >= 0:
				effect.upgrade_value += amount

func max_upgrade_level() -> int:
	# 모든 등급 1강까지 통일 (COMMON 포함).
	# 이전: COMMON 0강 / LEGENDARY·DIVINE 2강 — 등급별 한도 차이가 의미적 복잡성만 더하고
	# 단계별 unique 효과 (DIVINE 2강) 는 미구현 상태였음. 일괄 1강으로 단순화.
	return 1

func can_upgrade() -> bool:
	return upgrade_level < max_upgrade_level()
