# resources/effect_text.gd
# 카드 효과(EffectResource) 하나를 플레이어가 읽는 문장으로 옮긴다.
# 규칙이 붙은 효과(rule_id)는 규칙 표로, 나머지는 효과 종류 표로 번역 키를 찾는다.
# 새 효과는 대개 표에 한 줄을 더하면 되고, 값을 따로 계산해야 할 때만 함수를 쓴다.
extends RefCounted

const E := EffectResource.EffectType

const _STATUS_NAME_KEYS := {
	"weak": "status.weak.name",
	"vulnerable": "status.vulnerable.name",
	"morale": "status.morale.name",
	"charm": "status.charm.name",
	"strength": "status.strength.name",
	"taunt": "status.taunt.name",
}

# 효과 종류 → [번역 키, 문장에 차례로 넣을 값]. {scope}는 대상에 따라 all·single이 된다.
const _TYPE_TEXTS := {
	E.BLOCK: ["effect.block.text", ["value"]],
	E.BLOCK_ALL: ["effect.block_all.text", ["value"]],
	E.FORMATION_BLOCK: ["effect.formation_block.text", ["value"]],
	E.DRAW: ["effect.draw.text", ["value"]],
	E.ENERGY: ["effect.energy.text", ["value"]],
	E.HEAL: ["effect.heal.text", ["value"]],
	E.HEAL_ALL: ["effect.heal_all.text", ["value"]],
	E.GAIN_MORALE: ["effect.gain_morale.text", ["value"]],
	E.CONSUME_MORALE: ["effect.consume_morale.text", ["bonus_value"]],
	E.COUNTER_BLOCK: ["effect.counter_block.text", ["value"]],
	E.COST_NEXT: ["effect.cost_next.text", ["value"]],
	E.SUMMON_TOKEN: ["effect.summon_token.text", ["value"]],
	E.REVIVE: ["effect.revive.text", ["value"]],
	E.SACRIFICE_HP: ["effect.sacrifice_hp.text", ["value"]],
	E.COST_ZERO_TURN: ["effect.cost_zero_turn.text", []],
	E.BLOCK_PER_CARDS_PLAYED: ["effect.block_per_cards_played.text", ["value"]],
	E.ON_KILL_DRAW: ["effect.on_kill_draw.text", ["value"]],
	E.PURGE_STATUS: ["effect.purge_status.{scope}.text", []],
	E.PER_DRAW_DMG: ["effect.per_draw_dmg.text", ["value"]],
	E.DAMAGE_PER_BLOCK: ["effect.damage_per_block.text", ["value"]],
	E.DAMAGE_PER_DEAD_ALLY: ["effect.damage_per_dead_ally.text", ["value"]],
	E.DOUBLE_NEXT_DAMAGE: ["effect.double_next_damage.text", []],
	E.DISCARD_PICK_DRAW: ["effect.discard_pick_draw.text", ["value"]],
	E.DAMAGE_PER_HAND_SIZE: ["effect.damage_per_hand_size.text", ["value"]],
	E.DAMAGE_PER_TOKEN: ["effect.damage_per_token.text", ["value"]],
	E.HEAL_PER_DEAD_ALLY: ["effect.heal_per_dead_ally.{scope}.text", ["value"]],
	E.ENERGY_TO_DAMAGE: ["effect.energy_to_damage.text", ["value"]],
	E.STATUS_DOUBLE: ["effect.status_double.{scope}.text", []],
	E.CHARM_TO_DAMAGE: ["effect.charm_to_damage.text", ["bonus_value"]],
	E.MULTI_HIT_RANDOM: ["effect.multi_hit_random.text", ["hit_count", "value"]],
	E.DAMAGE_PER_STATUS_TYPE: ["effect.damage_per_status_type.text", ["value"]],
	E.DRAW_PER_ENTHRALL: ["effect.draw_per_enthrall.text", ["value"]],
	E.DAMAGE_PER_CHARMED_ENEMY: ["effect.damage_per_charmed_enemy.text", ["value"]],
	E.DEBUFF_SPEED: ["effect.debuff_speed.{scope}.text", ["value", "bonus_value"]],
	E.MARK_ENEMY: ["effect.mark_enemy.text", []],
	E.COUNTER_REFLECT: ["effect.counter_reflect.text", []],
	E.DAMAGE_PER_TEAM_MORALE: ["effect.damage_per_team_morale.text", ["value"]],
	E.CONSUME_TEAM_MORALE: ["effect.consume_team_morale.text", ["value", "bonus_value"]],
	E.DAMAGE_PER_TEAM_TOKEN: ["effect.damage_per_team_token.text", ["value"]],
}

# 번역 키(effect.v3.<이름>)가 규칙 이름과 같은 규칙
const _SAME_NAME_RULES: Array[String] = [
	"add_card_to_hand",
	"allies_next_turn_energy",
	"ally_attack_discount",
	"ally_next_card_free",
	"attack_chain_hits",
	"bank_draw",
	"block_damage_all",
	"block_multi_hit",
	"block_to_heal",
	"block_transfer",
	"cards_played_damage_all",
	"charm_to_block",
	"combo_energy_once",
	"cost_per_missing_hp",
	"cost_zero_below_hp",
	"curse_weave",
	"debuff_cash_damage",
	"discard_for_draw",
	"duel_counts_solo",
	"duel_preparation",
	"duel_status_damage",
	"empty_reload",
	"formation_drill",
	"guard_attack_discount",
	"heal_battle_damage",
	"heal_if_enemy_debuff",
	"heal_turn_damage",
	"in_hand_revive",
	"intent_punish_damage",
	"kill_growth_damage",
	"marked_cash_all",
	"marked_scout",
	"morale_all_damage",
	"morale_attack_discount",
	"morale_if_survives",
	"next_turn_energy",
	"on_discard_play",
	"opening_status",
	"overflow_heal",
	"plague_burst",
	"poison_by_debuff",
	"poison_seed_spread",
	"poison_tick_now",
	"purge_to_poison",
	"raise_token_cap",
	"recruit_or_draw",
	"repeat_if_healed_all",
	"resource_to_block",
	"sacrifice_total_damage_all",
	"soldier_volley",
	"soldiers_strike_marked",
	"target_low_hp_draw",
	"team_morale_damage",
	"team_token_damage",
	"token_count_damage_all",
	"weak_enemy_draw",
]

# 번역 키가 규칙 이름과 다른 규칙
const _RULE_KEYS := {
	"morale_spend_damage": "morale_spend",
	"damage_per_debuff_type": "debuff_damage",
	"poison_burst_multiplier": "poison_burst",
	"consume_charm_damage": "charm_spend",
	"poison_existing_all_bonus": "poison_increase",
	"extend_enemy_debuffs": "extend_debuffs",
	"heal_ally_if_owner_hp_below": "low_hp_heal",
	"block_ally_if_owner_survives": "ally_block",
	"delayed_team_heal": "limited_heal",
	"revive_or_heal": "revive",
	"sacrifice_then_power": "sacrifice_power",
	"sacrifice_bank_payoff": "sacrifice_damage",
	"other_card_this_turn_damage": "prior_card_damage",
	"third_card_draw_once": "third_draw",
	"block_per_prior_card": "prior_block",
	"next_cards_cost_reduction": "next_cost",
	"next_attack_cost_reduction": "next_attack_cost",
	"next_attack_first_hit_bonus": "first_hit",
	"discard_up_to_one_for_block": "meditation",
	"block_if_target_survives": "survival_block",
	"hand_empty_energy_once": "empty_energy",
	"cleanse_self_weak_vulnerable_if_hand_empty": "empty_cleanse",
	"counter_reflect": "counter",
	"paired_draw_damage": "draw_pairs",
	"consume_own_block": "block_spend",
	"consume_own_tokens": "tokens_spend",
	"consume_own_tokens_all": "tokens_spend_all",
	"formation_block": "formation",
	"team_block_consume_morale": "team_block",
	"sacrifice_bank_team_block": "sacrifice_block",
}

# 조건에 숫자가 붙는 상태(has_poison_3 등) → 번역 키. 앞에서부터 맞춰 본다.
const _COUNTED_CONDITIONS := {
	"has_poison_": "effect.condition.has_poison_n",
	"has_debuffs_": "effect.condition.has_debuffs",
	"has_morale_": "effect.condition.has_morale_n",
	"hand_size_": "effect.condition.hand_size_n",
	"enemy_count_": "effect.condition.enemy_count_n",
	"enemy_hp_below_": "effect.condition.enemy_hp_below",
}
const _PLAIN_CONDITIONS := {
	"poison": "effect.condition.has_poison",
	"has_poison": "effect.condition.has_poison",
	"has_morale": "effect.condition.has_morale",
	"low_hp": "effect.condition.low_hp",
	"very_low_hp": "effect.condition.very_low_hp",
}


# override_value >= 0 면 데미지 표시에 그 값 사용 (UI 가 buff/debuff 적용한 효과 데미지).
# DAMAGE 계열만 override 의미 있음.
static func of(e: EffectResource, override_value: int = -1) -> String:
	var text := _rule_text(e) if e.rule_id != "" else _type_text(e, override_value)
	# Generic optional effects also need their gate in the visible description.
	# CHARM already renders its target-HP condition in its own branch below.
	if e.condition != "" and e.effect_type != E.CHARM and text != "":
		var gate := _gate_text(e.condition)
		if gate != "":
			text = gate + ": " + text
	if TranslationServer.get_locale().begins_with("ko"):
		text = EffectResource.fix_korean_number_particles(text)
	return text


static func _gate_text(condition: String) -> String:
	match condition:
		"low_hp", "owner_hp_below_50":
			return _tr("effect.condition.low_hp")
		"very_low_hp":
			return _tr("effect.condition.very_low_hp")
		"team_count_3":
			return _tr("effect.condition.team_count_n") % 3
		"hand_size_0":
			return _tr("effect.condition.hand_size_n") % 0
		"enemy_count_1":
			return _tr("effect.condition.enemy_count_n") % 1
	return ""


static func _type_text(e: EffectResource, override_value: int) -> String:
	match e.effect_type:
		E.DAMAGE:
			var hits: String = " ×%d" % e.hit_count if e.hit_count > 1 else ""
			var shown: int = override_value if override_value >= 0 else e.value
			return _tr(_scoped("effect.damage.{scope}.text", e)) % [shown, hits]
		E.BLOCK when e.value == 0:
			return ""
		E.APPLY_STATUS:
			return _power_text(e) if e.status_type.begins_with("power.") else _status_text(e)
		E.CONDITIONAL_DMG:
			var condition := _condition_name(e.status_type)
			return _tr("effect.conditional_dmg.text") % [e.value, condition, e.bonus_value]
		E.POISON_BURST:
			var burst_key := "poison_burst_percent"
			if e.target == "ALL":
				burst_key = "poison_burst_all_percent"
			return _format_v3(burst_key, {"amount": e.value})
		E.MORALE_TO_BLOCK:
			return _format_v3("morale_block", {"amount": e.value})
		E.CHARM:
			return _charm_text(e)
		E.SACRIFICE_PAYOFF:
			var form := "block.text" if e.status_type == "block" else "text"
			return _tr("effect.sacrifice_payoff." + form) % e.value
		E.BUFF_SPEED:
			return _speed_text(e)
	if not _TYPE_TEXTS.has(e.effect_type):
		return ""
	var entry: Array = _TYPE_TEXTS[e.effect_type]
	var text := _tr(_scoped(entry[0], e))
	var fields: Array = entry[1]
	return text if fields.is_empty() else text % fields.map(func(f: String) -> int: return e.get(f))


static func _power_text(e: EffectResource) -> String:
	match e.status_type:
		"power.morale_per_turn" when e.rule_params.has("immediate_morale"):
			var immediate: Variant = e.rule_params["immediate_morale"]
			return _format_v3("morale_power", {"amount": e.value, "immediate": immediate})
		"power.on_kill_energy_once":
			return _format_v3("kill_energy", {"amount": e.value})
		"power.spend_all_energy_poison_double":
			return _format_v3("energy_poison", {})
		"power.charm_double_apply":
			return _format_v3("charm_multiplier", {"amount": 1 + e.value})
	var label := _tr(e.status_type + ".label")
	if e.status_type == "power.every_nth_attack_bonus":
		return label % [e.bonus_value, e.value] if label.contains("%") else label
	var text := label % e.value if label.contains("%") else label
	if e.rule_params.has("upgrade_tick_period"):
		text += " " + _format_v3("power_cadence", {
			"period": e.rule_params["upgrade_tick_period"],
			"bonus": e.rule_params["upgrade_tick_bonus"],
		})
	return text


static func _status_text(e: EffectResource) -> String:
	if e.status_type == "duel_lock":
		return _format_v3("duel", {"turns": e.value})
	if e.status_type == "poison":
		return _tr(_scoped("effect.apply_status_poison.{scope}.text", e)) % e.value
	var status := e.status_type
	if _STATUS_NAME_KEYS.has(status):
		status = _tr(_STATUS_NAME_KEYS[status])
	var key := _scoped("effect.apply_status.{scope}.text", e)
	if e.target == "SELF":
		key = "effect.apply_status.self.text"
	return _tr(key) % ("%s %d" % [status, e.value])


static func _charm_text(e: EffectResource) -> String:
	var text := _tr("effect.charm.all.text" if e.target == "ALL" else "effect.charm.text") % e.value
	if e.condition.begins_with("enemy_hp_below_"):
		text = _condition_name(e.condition) + ": " + text
	return text


static func _speed_text(e: EffectResource) -> String:
	if e.bonus_value == 999:
		return _format_v3("permanent_speed", {"amount": e.value})
	if e.rule_params.get("exclude_current_turn_end", false):
		return _format_v3("future_speed", {"amount": e.value, "turns": e.bonus_value})
	var whose := "ally"
	if e.target == "SELF":
		whose = "self"
	elif e.target == "ALL_ALLIES":
		whose = "all_allies"
	return _tr("effect.buff_speed.%s.text" % whose) % [e.value, e.bonus_value]


static func _condition_name(status: String) -> String:
	if _PLAIN_CONDITIONS.has(status):
		return _tr(_PLAIN_CONDITIONS[status])
	for prefix: String in _COUNTED_CONDITIONS:
		if status.begins_with(prefix):
			var count := status.trim_prefix(prefix).to_int()
			return _tr(_COUNTED_CONDITIONS[prefix]).replace("%d", str(count))
	return _tr(_STATUS_NAME_KEYS[status]) if _STATUS_NAME_KEYS.has(status) else status


static func _rule_text(e: EffectResource) -> String:
	var key := _rule_key(e)
	return _format_v3(key, _rule_values(e)) if key != "" else ""


# 규칙의 번역 키. 값이나 대상에 따라 문장이 달라지는 규칙만 따로 고른다.
static func _rule_key(e: EffectResource) -> String:
	match e.rule_id:
		"soldiers_strike_marked" when int(e.rule_params.get("extra", 0)) > 0:
			return "soldiers_strike_marked_bonus"
		"block_damage_all" when e.value > 0:
			return "block_damage_all_bonus"
		"discard_for_draw" when int(e.rule_params.get("draw", 0)) == 0:
			return "discard_only"
		"resource_to_block", "debuff_cash_damage" when e.target == "ALL":
			return e.rule_id + "_all"
	return e.rule_id if e.rule_id in _SAME_NAME_RULES else _RULE_KEYS.get(e.rule_id, "")


# 문장의 {이름} 자리에 넣을 값
static func _rule_values(e: EffectResource) -> Dictionary:
	var params := e.rule_params
	var values := params.duplicate()
	values["base"] = e.value
	values["bonus"] = e.bonus_value
	values["multiplier"] = params.get("multiplier", e.bonus_value)
	values["hits"] = e.hit_count
	match e.rule_id:
		"paired_draw_damage":
			var amount := int(params.get("upgrade_bonus", 0))
			var suffix := _format_v3("draw_pairs_upgrade", {"amount": amount}) if amount > 0 else ""
			values["upgrade_suffix"] = suffix
		"add_card_to_hand":
			values["card"] = _tr(str(params.get("card", "")))
			values["count"] = int(params.get("count", 1))
		"consume_own_block":
			# Keep the runtime ratio, but show 150%, never a decimal ×1.5.
			values["multiplier_percent"] = int(round(float(params.get("multiplier", 1)) * 100.0))
		"consume_own_tokens", "consume_own_tokens_all":
			values["cap"] = params.get("consume_cap", params.get("consume", 0))
		"formation_block", "team_block_consume_morale", "sacrifice_bank_team_block":
			values["base"] = params["base"]
		"resource_to_block":
			values["base"] = params.get("base", e.value)
			values["resource"] = _resource_name(str(params.get("resource", "")))
		"debuff_cash_damage":
			var names: Array = params.get("statuses", []).map(_status_name)
			values["statuses"] = ", ".join(names)
		"block_transfer":
			values["base"] = params.get("base", e.value)
		"heal_if_enemy_debuff", "duel_status_damage":
			values["status"] = _status_name(str(params.get("status", "")))
		"opening_status":
			values["status"] = _status_name(str(params.get("status", e.status_type)))
	return values


static func _format_v3(key: String, values: Dictionary) -> String:
	var result := _tr("effect.v3." + key)
	for token: String in values:
		result = result.replace("{" + token + "}", str(values[token]))
	return result


static func _resource_name(resource: String) -> String:
	match resource:
		"morale":
			return _tr("status.morale.name")
		"tokens":
			return _tr("effect.v3.tokens_name")
	return resource


static func _status_name(status: String) -> String:
	if _STATUS_NAME_KEYS.has(status):
		return _tr(_STATUS_NAME_KEYS[status])
	match status:
		"poison":
			return _tr("effect.v3.poison_name")
		"marked":
			return _tr("effect.v3.marked_name")
	return status


static func _scoped(key: String, e: EffectResource) -> String:
	return key.replace("{scope}", "all" if e.target == "ALL" else "single")


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
