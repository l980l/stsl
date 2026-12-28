# characters/motion_pick.gd
# 카드와 적 행동에 맞는 동작을 고르고, 무기가 닿는 순간을 이펙트에 맞춘다. 동작은 tools/pixel/moves/ 에서 짠다.
extends RefCounted

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const EffectRes := preload("res://resources/effect_resource.gd")
const IntentRes := preload("res://resources/intent_resource.gd")
const STRONG_COST := 2  # 이만큼 비싼 공격 카드는 강한 공격이다 (큰 동작과 잔상)
# 날아가는 공격은 손을 떠나는 순간을, 나머지는 닿는 순간을 동작에 맞춘다. 손을 떠나 닿기까지의 시간(초).
const FLIGHT := {"projectile": 0.30, "bullet": 0.11, "fire": 0.45, "holy_fire": 0.45, "poison": 0.50, "ice": 0.32, "holy_bolt": 0.11, "holy_arrow": 0.11, "explosive": 0.55, "charm": 0.6, "vulnerable": 0.18, "mark": 0.3}

static func card_damage_type(card: Resource) -> String:
	for e: Resource in card.effects:
		if e.damage_type != "":
			return e.vfx_type()
	return ""

# FLIGHT 에서 찾을 이름: 피해 종류, 없으면 처음 나오는 저주의 종류
static func flight_key(card: Resource) -> String:
	var dtype := card_damage_type(card)
	if dtype != "" or card.effects.is_empty():
		return dtype
	var e: Resource = card.effects[0]
	match e.effect_type:
		EffectRes.EffectType.CHARM:
			return "charm"
		EffectRes.EffectType.MARK_ENEMY:
			return "mark"
		EffectRes.EffectType.APPLY_STATUS:
			return e.status_type
	return ""

static func is_strong(card: Resource) -> bool:
	return card_damage_type(card) != "" and int(card.cost) >= STRONG_COST

static func for_card(id: String, card: Resource) -> String:
	var dtype := card_damage_type(card)
	if dtype != "" or int(card.card_type) == 0:
		return _attack(id, dtype, is_strong(card))
	var names: Array = card.effects.map(_support)
	if names.has("hex"):  # 방어와 함께 저주를 던지는 카드는 손을 내미는 동작으로
		return _first(id, ["hex", "cast"])
	for name: String in names:
		if name != "":
			return _first(id, [name, "cast"])
	return "cast"

static func for_intent(id: String, intent: Resource, strong: bool) -> String:
	if intent.action_type == IntentRes.ActionType.ATTACK:
		return _attack(id, intent.damage_type, strong)
	return _first(id, [kind(intent), "cast"])

# 공격이 아닌 행동의 동작
static func kind(intent: Resource) -> String:
	match intent.action_type:
		IntentRes.ActionType.DEBUFF, IntentRes.ActionType.MARK_TARGET, IntentRes.ActionType.INFLICT_WEAKNESS, IntentRes.ActionType.DISPEL:
			return "hex"
		IntentRes.ActionType.WARD, IntentRes.ActionType.COUNTER_PREPARE:
			return "guard"
		IntentRes.ActionType.SUMMON:
			return "command"
		IntentRes.ActionType.BUFF, IntentRes.ActionType.BUFF_ALLY:
			return "guard" if intent.status_type == "block" else "power"
		IntentRes.ActionType.CHARGE_UP, IntentRes.ActionType.SACRIFICE:
			return "power"
	return "cast"

static func _attack(id: String, dtype: String, strong: bool) -> String:
	return _first(id, [dtype + "_strong", "strong", dtype, "attack"] if strong else [dtype, "attack"])

static func _support(e: Resource) -> String:
	match e.effect_type:
		EffectRes.EffectType.APPLY_STATUS:
			return "power" if e.status_type.begins_with("power.") or e.target == "SELF" else "hex"
		EffectRes.EffectType.CHARM, EffectRes.EffectType.DEBUFF_SPEED, EffectRes.EffectType.MARK_ENEMY:
			return "hex"
		EffectRes.EffectType.BLOCK, EffectRes.EffectType.BLOCK_ALL, EffectRes.EffectType.FORMATION_BLOCK, EffectRes.EffectType.COUNTER_BLOCK, EffectRes.EffectType.BLOCK_PER_CARDS_PLAYED, EffectRes.EffectType.MORALE_TO_BLOCK:
			return "guard"
		EffectRes.EffectType.SUMMON_TOKEN, EffectRes.EffectType.GAIN_MORALE:
			return "command"
		EffectRes.EffectType.BUFF_SPEED, EffectRes.EffectType.SACRIFICE_HP:
			return "power"
	return ""

static func _first(id: String, names: Array) -> String:
	var anims: Dictionary = PixelSprite.SHEETS[id]["anims"] if PixelSprite.SHEETS.has(id) else {}
	for n: String in names:
		if anims.has(n):
			return n
	return names[-1]

# 동작이 닿는 순간과 이펙트가 닿는(떠나는) 순간을 맞춘다 → {hit: 동작이 닿을 시각, wait: 이펙트를 늦출 시간}
static func sync(id: String, anim: String, dtype: String, impact: float, speed: float) -> Dictionary:
	var natural := PixelSprite.hit_time(id, anim) / maxf(speed, 0.01)
	if natural <= 0.0:
		return {"hit": -1.0, "wait": 0.0}
	var fx: float = maxf(0.0, impact - FLIGHT.get(dtype, 0.0))
	return {"hit": maxf(natural, fx), "wait": maxf(0.0, natural - fx)}
