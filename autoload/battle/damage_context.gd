extends RefCounted
# 데미지 계산에 필요한 모든 수치를 담는 값 객체와 그 계산식.
# 공식: (base + flat) × (1 + out_pct) × crit_mult × dnd_mult × (1 + in_pct) × mitigation 곱연쇄
# block 차감은 호출부 책임 — 이 객체는 block을 다루지 않는다.

const CombatScale = preload("res://resources/balance/combat_scale.gd")

var base: float = 0.0
var flat: int = 0  # 공격자 평탄 보너스 합산 (strength 등)
var out_pct: float = 0.0  # 공격자 증폭 % 합산 풀 (weak −0.25, 황제의무도 +0.25 등)
var crit_mult: float = 1.0  # 치명타 배율 (비치명타 시 1.0)
var dnd_mult: float = 1.0  # double_next_damage 배율 (없으면 1.0)
var in_pct: float = 0.0  # 받는 쪽 % 합산 풀 (vulnerable +0.5 등)
var mitigation: Array = []  # 경감 곱연쇄 (방어모드 0.5, 내성 0.2 등) — Array[float]
var invuln: bool = false  # 무적 — true면 데미지 0


# 최종 데미지 정수
func rounded() -> int:
	var damage: float = unrounded()
	if CombatScale.enabled() and damage > 0.0:
		return maxi(1, int(floor(damage)))
	return max(0, int(floor(damage)))


# Attacker and receiver modifiers form one calculation in small units. Only
# the final HP/block outcome is rounded; the historical harness keeps its
# original intermediate truncation so before/after comparisons stay valid.
func outgoing() -> float:
	return unrounded() if CombatScale.enabled() else float(rounded())


func unrounded() -> float:
	if invuln:
		return 0.0
	var damage: float = (
			(base + flat) * (1.0 + out_pct) * crit_mult * dnd_mult * (1.0 + in_pct)
	)
	for factor: float in mitigation:
		damage *= factor
	return maxf(0.0, damage)
