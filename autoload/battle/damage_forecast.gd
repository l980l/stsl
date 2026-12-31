extends RefCounted
# 화면에 보여 줄 예상 피해: 카드 문구의 숫자, 사망 예정 표시, 적 의도의 숫자.
# 치명타·dnd 는 확률·1회성이라 넣지 않는다. 그 밖의 버킷은 실제 해결과 같다.

const EffectRes = preload("res://resources/effect_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const Mechanics = preload("res://autoload/enemy_mechanic_system.gd")
const CardNumbers = preload("res://autoload/battle/card_numbers.gd")
const CardStrike = preload("res://autoload/battle/card_strike.gd")
const DamageContext = preload("res://autoload/battle/damage_context.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")


# 적 인텐트 표시용 — strength·weak·FORM_SWITCH·counter_pool 적용된 실제 데미지 추정
# (타겟별 vulnerable 은 미포함 — 실제 경로와 공격자 쪽 버킷 동일)
static func intent_damage(bm: Object, enemy_index: int, intent: Resource) -> int:
	if enemy_index < 0 or enemy_index >= bm._enemy_status.size():
		return intent.value
	var status: Dictionary = bm._enemy_status[enemy_index]
	var ctx := DamageContext.new()
	ctx.base = intent.value
	ctx.flat = status.get("strength", 0) + status.get("counter_pool", 0)
	ctx.out_pct = StatusRules.enemy_outgoing_pct(bm, enemy_index)
	if (
			intent.action_type == IntentRes.ActionType.ATTACK
			and bm._mech_hooks.has(&"enemy_outgoing")
	):
		Mechanics.fire_owner(
				bm, &"enemy_outgoing", enemy_index,
				{"ctx": ctx, "intent": intent, "preview": true}
		)
	return ctx.rounded()


# UI 용 — 단일 DAMAGE effect 의 buff/debuff 반영 데미지 (1회 hit 기준).
# target >= 0 시 그 적의 vulnerable 도 추가 반영. -1 면 hero 측만. DAMAGE 아니면 effect.value 그대로.
static func effect_damage(
		bm: Object, effect: Resource, owner_id: String, target: int, card: Resource
) -> int:
	if effect.rule_id == "poison_tick_now":
		return bm._card_effect_base_damage(effect, owner_id, target, true)
	if effect.rule_id == "paired_draw_damage":
		return _paired_draw(bm, effect, owner_id, target)
	if effect.effect_type not in [
		EffectRes.EffectType.DAMAGE, EffectRes.EffectType.CONDITIONAL_DMG,
	]:
		return effect.value
	var ctx := DamageContext.new()
	ctx.base = bm._card_effect_base_damage(effect, owner_id, target, true)
	if effect.rule_id == "sacrifice_total_damage_all" and card != null:
		ctx.base = effect.value + CardNumbers.sacrifice_bonus(
				bm, owner_id, effect.rule_params, _upcoming_sacrifice(card)
		)
	ctx.flat = bm._hero_strength(owner_id)
	# 검사의 결의 — 카드를 넘겨받았고 그 카드가 이번 차례 첫 공격이 될 때만 반영
	ctx.out_pct = CardNumbers.attack_pct_preview(bm, card)
	if bm._hero_status.get(owner_id, {}).get("weak", 0) > 0:
		ctx.out_pct -= 0.25
	if target >= 0 and target < bm._enemy_status.size():
		ctx.in_pct = _taken_pct(_status_after_spend(bm, effect, target), owner_id)
	return ctx.rounded()


# 카드의 단일 타겟/ALL 데미지 추정. 결과: enemy_index → 예측 데미지 합 (hit_count 포함)
static func card_damage(bm: Object, card: Resource, target: int) -> Dictionary:
	var result: Dictionary = {}
	var strength: int = bm._hero_strength(card.owner_id)
	var out_pct: float = CardStrike.outgoing_pct(bm, card)
	for effect: Resource in card.effects:
		if effect.damage_type == "":
			continue
		if effect.condition != "" and not bm._evaluate_condition(effect.condition, card):
			continue
		var targets: Array = [target] if target >= 0 and target < bm._enemies.size() else []
		if effect.target == "ALL":
			targets = Targeting.living_enemies(bm)
		for i: int in targets:
			var amount: int = _card_effect_damage(bm, card, effect, i, strength, out_pct)
			result[i] = int(result.get(i, 0)) + amount
	return result


static func card_has_damage(card: Resource) -> bool:
	return card.effects.any(func(e: Resource) -> bool: return e.damage_type != "")


# ─── 차지 중인 카드의 예측 누적 데미지 ───
static func add_pending(bm: Object, index: int, amount: int) -> void:
	if amount <= 0:
		return
	bm._pending_dmg_to_enemy[index] = bm.get_pending_dmg(index) + amount
	bm.pending_damage_changed.emit(index)


static func clear_pending(bm: Object, index: int, amount: int) -> void:
	if amount <= 0 or not bm._pending_dmg_to_enemy.has(index):
		return
	var left: int = bm.get_pending_dmg(index) - amount
	if left <= 0:
		bm._pending_dmg_to_enemy.erase(index)
	else:
		bm._pending_dmg_to_enemy[index] = left
	bm.pending_damage_changed.emit(index)


static func _card_effect_damage(
		bm: Object, card: Resource, effect: Resource, index: int, strength: int, out_pct: float
) -> int:
	if effect.rule_id == "poison_tick_now":
		return bm._card_effect_base_damage(effect, card.owner_id, index)
	if effect.rule_id == "paired_draw_damage":
		return bm.estimate_effect_damage(effect, card.owner_id, index)
	var ctx := DamageContext.new()
	ctx.base = bm._card_effect_base_damage(effect, card.owner_id, index)
	ctx.flat = 0 if effect.rule_id == "poison_burst_multiplier" else strength
	ctx.out_pct = out_pct
	ctx.in_pct = _taken_pct(_status_after_spend(bm, effect, index), card.owner_id)
	return ctx.rounded() * bm._effect_hits(card, effect)


static func _paired_draw(bm: Object, effect: Resource, owner_id: String, target: int) -> int:
	var ctx := DamageContext.new()
	ctx.base = CardNumbers.paired_draw_damage(bm, owner_id, effect.rule_params)
	if target >= 0 and target < bm._enemy_status.size():
		if bm._enemy_status[target].get("invuln", 0) > 0:
			return 0
		ctx.in_pct = _taken_pct(bm._enemy_status[target], owner_id)
		if bm._is_enemy_in_defense_mode(target):
			ctx.mitigation.append(0.5)
	return ctx.rounded()


# 맞는 적이 더 받는 % (취약 +50%, 이 영웅과의 결투 +50%)
static func _taken_pct(status: Dictionary, owner_id: String) -> float:
	var pct: float = 0.0
	if StatusRules.in_duel_with(status, owner_id):
		pct += 0.5
	if status.get("vulnerable", 0) > 0:
		pct += 0.5
	return pct


# 디버프를 써서 때리는 효과는 쓰고 난 뒤의 상태로 피해를 받는다.
static func _status_after_spend(bm: Object, effect: Resource, index: int) -> Dictionary:
	var status: Dictionary = bm._enemy_status[index]
	if effect.rule_id != "debuff_cash_damage":
		return status
	var projected: Dictionary = status.duplicate(true)
	for key: String in effect.rule_params.statuses:
		projected[key] = maxi(
				0, int(projected.get(key, 0)) - int(effect.rule_params.consume_cap)
		)
	return projected


# 성녀의 화염: 이 카드가 먼저 바칠 체력도 미리 센다.
static func _upcoming_sacrifice(card: Resource) -> int:
	var amount: int = 0
	for effect: Resource in card.effects:
		if effect.effect_type == EffectRes.EffectType.SACRIFICE_HP:
			amount += effect.value
	return amount
