extends RefCounted
# 발키리의 전사의 유령: 동료 회복을 언제나 본체에게 쓴다.
# 기본 규칙은 남은 체력이 가장 낮은 동료를 골라서, 유령이 둘이면 발키리는 두고 서로를 회복한다.
# 의도 표시(회복 숫자)는 기본 그대로라 따로 보여 줄 칩·설명이 없다.
const ID := "escort_mend"
const Packs := preload("res://resources/enemies/escort_packs.gd")
const IntentRes := preload("res://resources/intent_resource.gd")


static func before_intent(bm: Object, me: int, ev: Dictionary) -> bool:
	var p: Dictionary = bm.mech_params(me, ID)
	if p.role != "escort" or ev.intent.action_type != IntentRes.ActionType.HEAL_ALLY:
		return false
	var main := Packs.main_of(bm, me, p)
	if main < 0:
		return false
	Packs.heal(bm, main, ev.intent.value)
	return true
