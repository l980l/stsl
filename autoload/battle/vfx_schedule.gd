extends RefCounted
# 연출 시간표. 화면(battle_scene)이 띄우는 것과 효과가 들어가는 시각이 모두 card_vfx_steps 하나에서 나온다.
# 시간의 원본은 각 이펙트 스크립트의 IMPACT_DELAY 상수다 (단일 진실).

const CardRes = preload("res://resources/card_resource.gd")
const EffectRes = preload("res://resources/effect_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")

const VFX_PATH := "res://scenes/vfx/%s.gd"
# 한 카드에 연출이 여럿이면 화면은 0.25초 간격으로 차례로 띄운다.
const STEP_DELAY: float = 0.25

# 피해 종류 → 이펙트 (없으면 slash 처럼 맞는 순간에만 뜨는 즉발)
const HIT_VFX := {
	"lightning": "lightning_beam_gpu",
	"ice": "ice_shards_gpu",
	"fire": "fire_blast_gpu",
	"poison": "poison_splash_gpu",
	"acid_spray": "acid_spray_gpu",
	"needle_sting": "needle_sting_gpu",
	"bite_attack": "bite_attack_gpu",
	"claw_attack": "claw_attack_gpu",
	"projectile": "arrow_shot_gpu",
	"explosive": "explosion_blast_gpu",
	"blunt": "blunt_smash_gpu",
	"bullet": "bullet_shot_gpu",
	"holy_strike": "holy_strike_gpu",
	"holy_slash": "holy_slash_gpu",
	"holy_bolt": "holy_arrow_gpu",
	"holy_arrow": "holy_arrow_gpu",
	"holy_fire": "holy_fire_gpu",
	"holy_blunt": "holy_blunt_gpu",
	"curse": "debuff_hex_gpu",  # curse 공격 = debuff hex 빔
	"charm": "charm_kiss_gpu",
}
const HEX_VFX := "debuff_hex_gpu"
# 전용 연출이 없어 저주 빔을 함께 쓰는 상태이상
const HEX_STATUSES := ["heal_block", "silence", "stun"]
# 날아가서 거는 상태이상 → 이펙트
const STATUS_VFX := {
	"weak": "weaken_debuff_gpu",
	"vulnerable": "vulnerable_debuff_gpu",
	"charm": "charm_kiss_gpu",
	"enthrall": "infatuation_gpu",
	"poison": "poison_splash_gpu",
	"heal_block": HEX_VFX,
	"silence": HEX_VFX,
	"stun": HEX_VFX,
}
const POWER_VFX := "holy_buff_gpu"  # holy_buff / warrior_buff 동일 차지
# 몸에 거는 연출 → 이펙트
const BODY_VFX := {
	"power": "warrior_buff_gpu",
	"block": "defense_buff",
	"heal": "heal_blessing_gpu",
	"speed": "speed_buff_gpu",
	"slow": "slow_debuff_gpu",
	"morale": "morale_boost_gpu",
	"sacrifice": "sacrifice_gpu",
	"purge": "purge_status_gpu",
	"summon": "summon_burst_gpu",
	"taunt": "taunt",
	"mark": "target_marking_gpu",
}
# 상태·피해 종류와 상관없이 이펙트가 정해진 적 행동
const INTENT_VFX := {
	IntentRes.ActionType.CHARGE_UP: "power_up_gpu",
	IntentRes.ActionType.SUMMON: "summon_circle_gpu",
	IntentRes.ActionType.WARD: "defense_buff",
	IntentRes.ActionType.HEAL_ALLY: "heal_blessing_gpu",
	IntentRes.ActionType.MARK_TARGET: "target_marking_gpu",
	IntentRes.ActionType.MIMIC: "mimic_gpu",
	IntentRes.ActionType.SACRIFICE: "sacrifice_gpu",
	IntentRes.ActionType.COUNTER_PREPARE: "counter_prepare",
	IntentRes.ActionType.DISPEL: "dispel_gpu",
	IntentRes.ActionType.FORM_SWITCH: "form_change_gpu",
}
const STEAL_VFX := "steal_card_gpu"

# 규칙 효과의 연출: rule_id → [묶음, 연출, 누구에게] (누구에게는 _units_of 의 이름)
const RULE_LOOKS := {
	"ally_attack_discount": ["ally", "power", "ally"],
	"ally_next_card_free": ["ally", "power", "ally"],
	"allies_next_turn_energy": ["ally", "power", "others"],
	"heal_ally_if_owner_hp_below": ["heal", "heal", "ally"],
	"heal_if_enemy_debuff": ["heal", "heal", "self"],
	"overflow_heal": ["heal", "heal", "ally"],
	"block_to_heal": ["heal", "heal", "ally"],
	"block_transfer": ["block", "block", "ally"],
	"block_ally_if_owner_survives": ["block", "block", "ally"],
	"block_if_target_survives": ["block", "block", "self"],
	"block_per_prior_card": ["block", "block", "self"],
	"formation_block": ["block", "block", "self"],
	"discard_up_to_one_for_block": ["block", "block", "self"],
	"charm_to_block": ["block", "block", "self"],
	"formation_drill": ["block", "block", "heroes"],
	"team_block_consume_morale": ["block", "block", "heroes"],
	"sacrifice_bank_team_block": ["block", "block", "heroes"],
	"morale_if_survives": ["buff", "morale", "self"],
	"marked_scout": ["mark", "mark", "target"],
	"purge_to_poison": ["debuff", "poison", "enemies"],
	"poison_by_debuff": ["debuff", "poison", "enemies"],
	"poison_existing_all_bonus": ["debuff", "poison", "enemies"],
	"extend_enemy_debuffs": ["debuff", "weak", "enemies"],
}
# 늘 같은 연출을 쓰는 효과: effect_type → [묶음, 연출, 누구에게]
const TYPE_LOOKS := {
	EffectRes.EffectType.CHARM: ["debuff", "charm", "foes"],
	EffectRes.EffectType.DEBUFF_SPEED: ["debuff", "slow", "foes"],
	EffectRes.EffectType.MARK_ENEMY: ["mark", "mark", "target"],
	EffectRes.EffectType.HEAL_ALL: ["heal", "heal", "heroes"],
	EffectRes.EffectType.FORMATION_BLOCK: ["block", "block", "self"],
	EffectRes.EffectType.BLOCK_PER_CARDS_PLAYED: ["block", "block", "self"],
	EffectRes.EffectType.BLOCK_ALL: ["block", "block", "heroes"],
	EffectRes.EffectType.CONSUME_TEAM_MORALE: ["block", "block", "heroes"],
	EffectRes.EffectType.SACRIFICE_HP: ["buff", "sacrifice", "self"],
	EffectRes.EffectType.GAIN_MORALE: ["buff", "morale", "self"],
}
const DEBUFF_LOOKS := ["weak", "vulnerable", "charm", "enthrall", "poison", "taunt"]
# 날아가는 저주
const THROWN_LOOKS := ["weak", "vulnerable", "poison", "enthrall", "charm", "mark"]

# 패·기력·비용만 바꾸는 규칙. 몸에 걸리는 것이 없으니 연출을 기다리지 않고 바로 들어간다.
const HAND_RULES := [
	"add_card_to_hand", "target_low_hp_draw", "discard_for_draw", "bank_draw",
	"combo_energy_once", "third_card_draw_once", "hand_empty_energy_once",
	"next_cards_cost_reduction", "next_attack_cost_reduction", "guard_attack_discount",
	"weak_enemy_draw", "morale_attack_discount",
	# 바로 이어 내는 카드가 쓰는 장부. 연출을 기다리면 다음 카드가 놓친다.
	"next_attack_first_hit_bonus", "duel_preparation",
	"cleanse_self_weak_vulnerable_if_hand_empty", "raise_token_cap",
]
# 맞은 적이 살아남았는지는 공격이 닿은 순간에 정해진다. 연출을 기다리는 사이 다른 카드가 처치해도 그대로 준다.
const SURVIVE_RULES := ["block_if_target_survives", "morale_if_survives"]

# 이펙트는 전투 화면이 들고 있다. 여기서는 시간표만 읽으므로 처음 쓸 때 불러온다 (시작이 빨라진다).
static var _scripts: Dictionary = {}


# ─── 이펙트가 뜬 뒤 터지기까지의 시간(초, 속도 설정을 곱하기 전) ───
static func hit_delay(damage_type: String) -> float:
	return _impact_of(HIT_VFX.get(damage_type, ""))


static func status_delay(status_type: String) -> float:
	if status_type.begins_with("power."):
		return _impact_of(POWER_VFX)
	return _impact_of(STATUS_VFX.get(status_type, ""))


static func look_delay(look: String) -> float:
	return _impact_of(BODY_VFX.get(look, ""))


# 적 인텐트 차지 시간 (속도 설정을 곱한 값)
static func intent_delay(bm: Object, intent: Resource) -> float:
	return _intent_impact(intent) * bm._vfx_speed_mul()


# 카드 빼앗기 말고 다른 SPECIAL 의 연출. hex = 영웅 모두에게 거는 저주, mark = 노린 영웅, 나머지는 자기 몸
static func special_look(variant: String) -> String:
	if variant.begins_with("cleanse_"):
		return "purge"
	match variant.get_slice(":", 1) + ":" + variant.get_slice(":", 2):
		"riddle:", "hero_weakness:inflict":
			return "hex"
		"hero_weakness:shift":
			return "power"
		"doom:":
			return "mark"
	return ""


# ─── 카드 연출 순서표 ───
# 이 카드가 차례로 띄우는 연출. [{"group", "look", "units", "effect", "start": 뜨는 시각, "at": 터지는 시각}]
# 효과는 적힌 순서대로 들어가므로, 뒤에 적힌 연출이 앞의 것보다 먼저 터지지 않게 늦춰 띄운다.
static func card_vfx_steps(bm: Object, play: CardPlay) -> Array:
	var steps: Array = []
	var groups: Dictionary = {}
	var last: float = 0.0
	for effect: Resource in play.card.effects:
		if (
				effect.condition != "" and effect.damage_type == ""
				and not bm._evaluate_condition(effect.condition, play.card)
		):
			continue
		var step: Dictionary = _effect_look(bm, play, effect)
		if step.is_empty() or groups.has(step["group"]):
			continue
		# 공격에 딸린 저주는 공격이 닿을 때 함께 걸린다. 공격이 가지 않는 적에게만 따로 띄운다.
		var beside: bool = step["group"] == "debuff" and groups.has("attack")
		if beside:
			step["units"] = step["units"].filter(
					func(unit: String) -> bool: return unit not in groups["attack"]
			)
			if step["units"].is_empty():
				continue
		groups[step["group"]] = step["units"]
		var delay: float = _step_delay(bm, play, effect, step["look"])
		step["effect"] = effect
		if effect.rule_id in SURVIVE_RULES:
			step["foe"] = play.target
		var earliest: float = 0.0 if beside else steps.size() * STEP_DELAY
		step["start"] = 0.0 if steps.is_empty() else maxf(earliest, last - delay)
		step["at"] = step["start"] + delay
		last = step["at"]
		steps.append(step)
	return steps


# 이 효과가 들어갈 연출. 없으면 빈 사전
static func step_of(bm: Object, steps: Array, play: CardPlay, effect: Resource) -> Dictionary:
	if effect.rule_id in HAND_RULES and effect.damage_type == "":
		return {}
	var group: String = _effect_look(bm, play, effect).get("group", "")
	for wanted: String in [group, "attack"] if group == "debuff" else [group]:
		for step: Dictionary in steps:
			if step["group"] == wanted:
				return step
	return {}


# 효과가 속한 연출 묶음 ("none" = 연출 없음)
static func effect_group(bm: Object, effect: Resource, card: Resource) -> String:
	if card == null:
		card = CardRes.new()
		card.effects.append(effect)
	return _effect_look(bm, CardPlay.new(card, 0, ""), effect).get("group", "none")


# 카드를 낸 뒤 동작이 맞출 이펙트가 닿기까지의 시간. 공격이 있으면 공격, 다음은 날아가는 저주, 없으면 처음 뜨는 이펙트.
static func card_impact_delay(bm: Object, steps: Array) -> float:
	var hits: Array = steps.filter(func(s: Dictionary) -> bool: return s["look"] == "hit")
	var thrown: Array = steps.filter(
			func(s: Dictionary) -> bool: return s["look"] in THROWN_LOOKS
	)
	for step: Dictionary in hits + thrown + steps:
		return step["at"] * bm._vfx_speed_mul()
	return 0.0


# 그 적의 공격 가운데 가장 센 것 (공격이 둘 이상이고 차이가 뚜렷할 때) — 큰 동작과 잔상을 쓴다
static func is_heavy_intent(enemy: Resource, intent: Resource) -> bool:
	if enemy == null:
		return false
	var low: int = 99999
	var high: int = 0
	for pattern: Array in [enemy.intent_pattern] + enemy.phase_patterns:
		for other: Resource in pattern:
			if other.action_type == IntentRes.ActionType.ATTACK:
				low = mini(low, other.value)
				high = maxi(high, other.value)
	return intent.value >= high and high >= low * 1.4


static func _impact_of(vfx: String) -> float:
	if vfx == "":
		return 0.0
	if not _scripts.has(vfx):
		_scripts[vfx] = load(VFX_PATH % vfx)
	return _scripts[vfx].IMPACT_DELAY


static func _intent_impact(intent: Resource) -> float:
	var status_type: String = intent.status_type
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			return hit_delay(intent.vfx_type())
		IntentRes.ActionType.BUFF:
			# 적 자기 강화 — block(defense_buff) / power.*(warrior_buff)
			var looks: Dictionary = {"block": "block", "speed_bonus": "speed"}
			return look_delay(looks.get(status_type, "power"))
		IntentRes.ActionType.BUFF_ALLY:
			return look_delay("block" if status_type == "block" else "power")
		IntentRes.ActionType.DEBUFF:
			if status_type in ["speed_penalty", "taunt"]:
				return look_delay("slow" if status_type == "speed_penalty" else "taunt")
			# 침처럼 공격 연출로 거는 상태이상은 그 공격이 닿을 때
			var hit: float = hit_delay(intent.damage_type)
			return hit if hit > 0.0 else status_delay(status_type)
		IntentRes.ActionType.SPECIAL:
			# remove_card variant (또는 미설정·"weak") 만 steal_card VFX
			if status_type in ["", "weak", "remove_card"]:
				return _impact_of(STEAL_VFX)
			var look: String = special_look(status_type)
			return _impact_of(HEX_VFX) if look == "hex" else look_delay(look)
	return _impact_of(INTENT_VFX.get(intent.action_type, ""))


# 연출이 뜬 뒤 터지기까지의 시간(초, 속도 설정을 곱하기 전). 화면이 없으면 0
static func _step_delay(bm: Object, play: CardPlay, effect: Resource, look: String) -> float:
	if bm._vfx_speed_mul() <= 0.0:
		return 0.0
	if look == "hit":
		return hit_delay(effect.vfx_type())
	# 반하게 될 적에게는 매혹 빔(긴 차지)이 간다
	if look == "charm" and effect.effect_type == EffectRes.EffectType.CHARM:
		var foes: Array = [play.target]
		if effect.target == "ALL":
			foes = range(bm._enemies.size())
		if foes.any(func(i: int) -> bool: return bm.will_enthrall_enemy(i, effect.value)):
			look = "enthrall"
	var body: float = look_delay(look)
	return body if body > 0.0 else status_delay(look)


# ─── 효과 하나의 연출 {"group", "look", "units"} — 없으면 빈 사전. 같은 묶음은 한 번만 뜬다 ───
static func _effect_look(bm: Object, play: CardPlay, effect: Resource) -> Dictionary:
	if effect.damage_type != "":
		return _look("attack", "hit", _units_hit(bm, play, effect))
	if effect.rule_id != "":
		var rule_look: Variant = _rule_look(bm, play, effect)
		if rule_look != null:
			return rule_look
	return _type_look(bm, play, effect)


static func _look(group: String, look: String, units: Array) -> Dictionary:
	return {"group": group, "look": look, "units": units}


# null = 규칙에 따로 정한 연출이 없다 (효과 종류의 연출을 쓴다)
static func _rule_look(bm: Object, play: CardPlay, effect: Resource) -> Variant:
	var owner: Array = [play.owner_id]
	var status: Dictionary = {}
	if play.target >= 0 and play.target < bm._enemy_status.size():
		status = bm._enemy_status[play.target]
	match effect.rule_id:
		# 지금 상태로는 회복·방어가 생기지 않으면 그 연출을 띄우지 않는다
		"heal_if_enemy_debuff":
			if int(status.get(effect.rule_params.status, 0)) <= 0:
				return {}
		"block_to_heal":
			if int(bm._hero_block.get(play.ally_or_owner(), 0)) <= 0:
				return _look("buff", "power", owner)
		"block_per_prior_card":
			if (
					bm.deck_mgr == null
					or bm.deck_mgr.get_cards_played_this_turn(play.owner_id) <= 1
			):
				return _look("buff", "power", owner)
		"resource_to_block":
			var who: String = "heroes" if effect.target == "ALL" else "self"
			return _look("block", "block", _units_of(bm, play, who, effect))
		"curse_weave":
			var curse: String = "weak" if status.get("vulnerable", 0) > 0 else "vulnerable"
			return _look("debuff", curse, _units_of(bm, play, "target", effect))
		"revive_or_heal":
			if bm.team_mgr != null and Targeting.dead_hero_count(bm) == 0:
				return _look("heal", "heal", [play.ally_or_owner()])
		"duel_counts_solo":
			return {}
		"poison_seed_spread":
			var seeded: Array = _units_of(bm, play, "target", effect)
			if int(status.get("poison_dmg", 0)) > 0:
				var spread: Array = _units_of(bm, play, "enemies", effect)
				spread.erase(seeded[0])
				return _look("debuff", "poison", spread)
			return _look("debuff", "poison", seeded)
		"recruit_or_draw":
			if _tokens_of(bm, play.owner_id) < bm.TOKEN_MAX_STACK:
				return _look("summon", "summon", owner)
	if RULE_LOOKS.has(effect.rule_id):
		return _look_from(bm, play, effect, RULE_LOOKS[effect.rule_id])
	return null


static func _type_look(bm: Object, play: CardPlay, effect: Resource) -> Dictionary:
	if TYPE_LOOKS.has(effect.effect_type):
		return _look_from(bm, play, effect, TYPE_LOOKS[effect.effect_type])
	var owner: Array = [play.owner_id]
	var chosen: Array = [play.ally_or_owner()] if effect.target == "ALLY" else owner
	match effect.effect_type:
		EffectRes.EffectType.APPLY_STATUS:
			return _status_look(bm, play, effect)
		EffectRes.EffectType.HEAL:
			var healed: String = Targeting.heal_target(bm, effect, play.owner_id, play.ally_id)
			return _look("heal", "heal", [healed])
		EffectRes.EffectType.HEAL_PER_DEAD_ALLY:
			if Targeting.dead_hero_count(bm) > 0:
				var who: String = "heroes" if effect.target == "ALL" else "self"
				return _look("heal", "heal", _units_of(bm, play, who, effect))
		EffectRes.EffectType.BLOCK:
			return _look("block", "block", chosen)
		EffectRes.EffectType.MORALE_TO_BLOCK:
			var morale: int = bm._hero_status.get(play.owner_id, {}).get("morale", 0)
			if morale > 0 or _gives_morale(play.card):
				return _look("block", "block", owner)
		EffectRes.EffectType.SUMMON_TOKEN:
			if _tokens_of(bm, play.owner_id) < _token_cap_after(bm, play):
				return _look("summon", "summon", owner)
		EffectRes.EffectType.PURGE_STATUS:
			var who: String = "heroes" if effect.target in ["ALL", "ALL_ALLIES"] else "self"
			return _look("purge", "purge", _units_of(bm, play, who, effect))
		EffectRes.EffectType.BUFF_SPEED:
			if effect.target == "ALL_ALLIES":
				chosen = _units_of(bm, play, "heroes", effect)
			return _look("buff", "speed", chosen)
	return {}


static func _status_look(bm: Object, play: CardPlay, effect: Resource) -> Dictionary:
	if effect.status_type.begins_with("power.") or effect.target == "SELF":
		return _look("buff", "power", [play.owner_id])
	if effect.status_type == "duel_lock":
		return _look("mark", "mark", _units_of(bm, play, "target", effect))
	if effect.status_type in DEBUFF_LOOKS:
		return _look("debuff", effect.status_type, _units_of(bm, play, "foes", effect))
	return {}


static func _look_from(
		bm: Object, play: CardPlay, effect: Resource, row: Array
) -> Dictionary:
	return _look(row[0], row[1], _units_of(bm, play, row[2], effect))


# self / ally / heroes / others(주인을 뺀 생존 영웅) / target(노린 적) / enemies / foes(효과의 대상대로)
static func _units_of(bm: Object, play: CardPlay, who: String, effect: Resource) -> Array:
	if who == "foes":
		who = "enemies" if effect.target == "ALL" else "target"
	if who == "ally":
		return [play.ally_or_owner()]
	if who == "target":
		return ["enemy_%d" % play.target]
	if who == "self" or bm.team_mgr == null:
		return [play.owner_id]
	if who == "enemies":
		return Targeting.living_enemies(bm).map(
				func(i: int) -> String: return "enemy_%d" % i
		)
	var hero_ids: Array = bm.team_mgr.get_living_heroes().map(
			func(h: Resource) -> String: return h.hero_id
	)
	if who == "others":
		hero_ids.erase(play.owner_id)
	return hero_ids


static func _units_hit(bm: Object, play: CardPlay, effect: Resource) -> Array:
	if effect.target != "ALL" and effect.effect_type == EffectRes.EffectType.MULTI_HIT_RANDOM:
		var units: Array = []
		for i: int in bm.vfx_picks:
			if "enemy_%d" % i not in units:
				units.append("enemy_%d" % i)
		return units
	return _units_of(bm, play, "foes", effect)


static func _tokens_of(bm: Object, hero_id: String) -> int:
	return int(bm._hero_status.get(hero_id, {}).get("tokens", 0))


# 이 카드가 먼저 늘리는 상한까지 센 병사 상한
static func _token_cap_after(bm: Object, play: CardPlay) -> int:
	var cap: int = bm.get_token_cap(play.owner_id)
	for effect: Resource in play.card.effects:
		if effect.rule_id == "raise_token_cap":
			cap = maxi(cap, int(effect.rule_params.cap))
	return cap


static func _gives_morale(card: Resource) -> bool:
	return card.effects.any(
			func(effect: Resource) -> bool:
				return effect.effect_type == EffectRes.EffectType.GAIN_MORALE
	)
