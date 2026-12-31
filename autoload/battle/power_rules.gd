extends RefCounted
# 지속 효과(권능)의 등록과 발동. bm._active_powers: "<권능>:<영웅>" → {"value", "owner_id", "params"}
# 시점이 정해진 권능은 _triggers 표에 한 줄을 더하면 된다.

const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")

# '다음 카드 비용 0'(황제의 포위령)을 기존 비용 할인 예약으로 표현하는 값.
const FREE_CARD_REDUCTION: int = 99
const VULNERABLE_GUARD_LIMIT: int = 3
const VULNERABLE_HEAL_LIMIT: int = 3
# 황제의 군단: 차례 시작 때 병사가 이만큼 있으면 사기를 얻는다. 정복 칙령: 방어로 세는 사기 상한.
const LEGION_MORALE_SOLDIERS: int = 3
const MORALE_GUARD_CAP: int = 5
const GLOBAL_OWNER := "__global__"
const DOUBLE_NEXT := "power.double_next_damage"
# 강화하면 몇 차례마다 값이 커지는 권능
const GROWING_POWERS := [
	"power.poison_per_turn", "power.block_per_turn", "power.heal_team_per_turn",
]

# 시점 → 권능 → 처리 함수 (bm, owner_id, amount, power_key, ctx) -> void
static var _triggers: Dictionary = {
	"player_turn_start": {
		"power.poison_per_turn": _poison_enemies,
		"power.block_per_turn": _block_owner,
		"power.guard_weakest": _guard_weakest,
		"power.heal_team_per_turn": _heal_team,
		"power.limited_team_heal": _heal_team,
		"power.draw_per_turn": _draw,
		"power.morale_per_turn": _raise_morale,
		"power.summon_per_turn": _summon,
		# ── 예약 보너스는 받는 영웅의 차례가 시작될 때 쓰이고 사라진다 ──
		"power.queued_attack_discount": _pay_attack_discount,
		"power.queued_card_free": _pay_free_card,
		"power.queued_energy": _pay_energy,
		"power.soldier_morale": _legion_morale,
	},
	"player_turn_end": {"power.morale_end_block": _morale_guard},
	"enemy_attack": {"power.counter_per_attack": _counter_attack},
	"on_enthrall": {"power.on_enthrall_strength": _grow_strength},
}


static func value_of(bm: Object, power: String, hero_id: String) -> int:
	return int(bm._active_powers.get(power + ":" + hero_id, {}).get("value", 0))


static func hero_strength(bm: Object, hero_id: String) -> int:
	var own: int = int(bm._hero_status.get(hero_id, {}).get("strength", 0))
	return own + value_of(bm, "power.strength_player", hero_id)


# ─── 등록 ───
static func register(
		bm: Object, power: String, owner_id: String, value: int, params: Dictionary
) -> void:
	var power_key: String = power + ":" + owner_id
	if power == "power.strength_player" and params.has("card_name"):
		_register_strength(bm, power_key, owner_id, value, params.card_name)
	elif bm._active_powers.has(power_key):
		_raise_existing(bm._active_powers[power_key], value, params)
	else:
		bm._active_powers[power_key] = {
			"value": value,
			"owner_id": owner_id,
			"params": params.duplicate(true),
		}
	bm.active_powers_changed.emit()


# 다음 차례에 받을 보너스를 예약한다. 받는 영웅의 권능 목록에 보이고, 그 영웅 차례가 시작될 때 쓰이고 사라진다.
static func queue_turn_bonus(
		bm: Object, power: String, hero_id: String, amount: int, additive: bool = false
) -> void:
	var current: int = value_of(bm, power, hero_id)
	bm._active_powers[power + ":" + hero_id] = {
		"value": current + amount if additive else maxi(current, amount),
		"owner_id": hero_id,
		"params": {},
	}
	bm.active_powers_changed.emit()


# ─── 시점 발동 ───
static func trigger(bm: Object, phase: String, ctx: Dictionary) -> void:
	# 본인 영웅 차례 한정 — owner_id 영웅 power 만 발동 (owner 없는 글로벌 power 는 모든 영웅 차례에 발동, 3× 효과)
	var handlers: Dictionary = _triggers.get(phase, {})
	var turn_hero: String = ""
	if phase in ["player_turn_start", "player_turn_end"]:
		turn_hero = ctx.get("hero_id", "")
	for power_key: String in bm._active_powers.keys():
		var power: Dictionary = bm._active_powers[power_key]
		var power_name: String = power_key.get_slice(":", 0)
		var owner_id: String = power.get("owner_id", "")
		if turn_hero != "" and owner_id != "" and owner_id != turn_hero:
			continue
		if handlers.has(power_name):
			var amount: int = int(power.get("value", 0))
			if phase == "player_turn_start" and power_name in GROWING_POWERS:
				amount += _growth_bonus(power.get("params", {}))
			handlers[power_name].call(bm, owner_id, amount, power_key, ctx)
	if phase == "player_turn_start":
		bm.active_powers_changed.emit()


# 기동의 권능: 카드를 낼 때마다 무작위 적에게 피해 (차례당 CARD_PING_LIMIT회).
static func card_play_ping(bm: Object, owner_id: String, power: Dictionary) -> void:
	if power.is_empty() or not Targeting.can_act(bm, owner_id):
		return
	var living: Array = Targeting.living_enemies(bm)
	if living.is_empty() or not ResourceRules.use_limited_per_turn(
			bm, owner_id, "card_play_ping", bm.CARD_PING_LIMIT
	):
		return
	var pick: int = living[randi() % living.size()]
	bm._last_attacker[pick] = owner_id
	bm._deal_damage_to_enemy(pick, int(power.get("value", 0)), "projectile", false, owner_id)


# power.every_nth_attack_bonus: 피해 효과 N번마다 추가 피해
static func trigger_damage_rhythm(
		bm: Object, owner_id: String, effect: Resource, target: int
) -> void:
	for power_key: String in _owned_keys(bm, "power.every_nth_attack_bonus", owner_id):
		var power: Dictionary = bm._active_powers[power_key]
		var params: Dictionary = power.get_or_add("params", {})
		var interval: int = int(params.get("bonus_value", 3))
		if interval <= 0:
			interval = 3
		params["count"] = int(params.get("count", 0)) + 1
		if params["count"] < interval:
			continue
		params["count"] = 0
		var amount: int = power.get("value", 0)
		if amount <= 0:
			continue
		var targets: Array = [target]
		if effect.target == "ALL":
			targets = range(bm._enemies.size())
		for i: int in targets:
			if bm.is_enemy_alive(i):
				bm._deal_damage_to_enemy(i, amount, effect.damage_type)


# power.debuff_amplify: 약화/취약/독 부여 시 추가 스택. power.poison_double_application: 독 스택 ×2
static func amplified_stacks(
		bm: Object, owner_id: String, status_type: String, stacks: int
) -> int:
	if status_type in ["weak", "vulnerable", "poison"]:
		stacks += value_of(bm, "power.debuff_amplify", owner_id)
	if (
			status_type == "poison"
			and bm._active_powers.has("power.poison_double_application:" + owner_id)
	):
		stacks *= 2
	return stacks


# ─── 다음 피해 2배 ───
static func arm_double_next_damage(bm: Object, hero_id: String) -> void:
	for owner_id: String in [hero_id, GLOBAL_OWNER]:
		bm._active_powers[DOUBLE_NEXT + ":" + owner_id] = {
			"value": 1, "owner_id": owner_id, "params": {},
		}
	bm.active_powers_changed.emit()


# 지금 차례인 영웅의 것과 글로벌 것을 함께 소진한다. 있었으면 true (2배는 한 번만).
static func consume_double_next_damage(bm: Object) -> bool:
	var consumed: bool = false
	for owner_id: String in [bm.get_current_hero_id(), GLOBAL_OWNER]:
		if owner_id != "":
			consumed = bm._active_powers.erase(DOUBLE_NEXT + ":" + owner_id) or consumed
	if consumed:
		bm.active_powers_changed.emit()
	return consumed


# ─── 피해·회복에 딸린 발동 ───
# 람세스의 방패: 아군 영웅(차례 중인 영웅 포함)이 취약한 적을 칠 때마다 클레오파트라 방어 (차례당 3회).
static func on_vulnerable_hit(bm: Object, source_owner: String) -> void:
	var hitter: String = source_owner if source_owner != "" else bm.get_current_hero_id()
	if hitter == "" or bm.team_mgr == null:
		return
	var guard: Dictionary = bm._active_powers.get("power.vulnerable_hit_block:cleopatra", {})
	if (
			bm.team_mgr.is_alive("cleopatra") and not guard.is_empty()
			and bm._vulnerable_guard_hits < VULNERABLE_GUARD_LIMIT
	):
		bm._vulnerable_guard_hits += 1
		bm._gain_block("cleopatra", int(guard.get("value", 0)))
	# 십자군의 신앙: 같은 순간에 체력 비율이 가장 낮은 아군을 회복시킨다 (차례당 3회).
	for power_key: String in _living_owner_keys(bm, "power.vulnerable_hit_heal"):
		if bm._vulnerable_heal_hits >= VULNERABLE_HEAL_LIMIT:
			break
		var weakest: String = Targeting.lowest_hp_hero(bm)
		if weakest != "":
			bm._vulnerable_heal_hits += 1
			bm._heal_hero_safe(weakest, int(bm._active_powers[power_key].get("value", 0)))


static func on_enemy_killed(bm: Object, source_owner: String) -> void:
	if not bm.deck_mgr:
		return
	for power_key: String in bm._active_powers:
		if power_key.get_slice(":", 0) == "power.on_kill_energy":
			var power: Dictionary = bm._active_powers[power_key]
			bm.deck_mgr.add_energy_h(power.get("owner_id", ""), power.get("value", 1))
	if source_owner == "":
		return
	var bounty: Dictionary = bm._active_powers.get(
			"power.on_kill_energy_once:" + source_owner, {}
	)
	if (
			not bounty.is_empty()
			and ResourceRules.use_once_per_turn(bm, source_owner, "kill_energy")
	):
		bm.deck_mgr.add_energy_h(source_owner, bounty.get("value", 1))


# 포격 리듬: 아군이 적의 공격을 방어로 전부 막으면 그 적에게 반격 (적 행동당 1회).
static func on_full_block(bm: Object, enemy_index: int) -> void:
	for power_key: String in bm._active_powers.keys():
		if (
				not power_key.begins_with("power.full_block_counter:")
				or not bm._enemy_alive[enemy_index]
		):
			continue
		var power: Dictionary = bm._active_powers[power_key]
		var owner_id: String = power.get("owner_id", "")
		if bm.team_mgr.is_alive(owner_id):
			bm._full_block_counter_fired = true
			bm._deal_damage_to_enemy(
					enemy_index, int(power.get("value", 0)), "explosive", false, owner_id
			)


# 수호 천사: 넘친 회복량만큼 그 아군에게 방어 (영웅 차례당 권능 값까지).
static func on_overheal(bm: Object, hero_id: String, overflow: int) -> void:
	for power_key: String in _living_owner_keys(bm, "power.overheal_block"):
		var left: int = (
				int(bm._active_powers[power_key].get("value", 0)) - bm._overheal_block_turn
		)
		var grant: int = mini(overflow, left)
		if grant > 0:
			bm._overheal_block_turn += grant
			bm._gain_block(hero_id, grant)
			bm.hero_block_vfx.emit(hero_id)


static func _owned_keys(bm: Object, power: String, owner_id: String) -> Array:
	return bm._active_powers.keys().filter(
			func(key: String) -> bool:
				return (
						key.begins_with(power + ":")
						and bm._active_powers[key].get("owner_id", "") == owner_id
				)
	)


static func _living_owner_keys(bm: Object, power: String) -> Array:
	return bm._active_powers.keys().filter(
			func(key: String) -> bool:
				return (
						key.begins_with(power + ":")
						and bm.team_mgr.is_alive(bm._active_powers[key].get("owner_id", ""))
				)
	)


# 힘은 카드마다 큰 값 하나씩만 세어 더한다.
static func _register_strength(
		bm: Object, power_key: String, owner_id: String, value: int, card_name: String
) -> void:
	var params: Dictionary = bm._active_powers.get(power_key, {}).get("params", {})
	var sources: Dictionary = params.get("sources", {})
	sources[card_name] = maxi(sources.get(card_name, 0), value)
	var total: int = 0
	for strength: int in sources.values():
		total += strength
	bm._active_powers[power_key] = {
		"value": total, "owner_id": owner_id, "params": {"sources": sources},
	}


# 같은 권능은 겹치지 않고 큰 값만 남는다.
static func _raise_existing(existing: Dictionary, value: int, params: Dictionary) -> void:
	existing["value"] = maxi(existing.get("value", 0), value)
	var kept: Dictionary = existing["params"]
	for param: String in params:
		if typeof(params[param]) == TYPE_INT:
			kept[param] = maxi(kept.get(param, 0), params[param])
		elif not kept.has(param):
			kept[param] = params[param]


static func _growth_bonus(params: Dictionary) -> int:
	var period: int = int(params.get("upgrade_tick_period", 0))
	if period <= 0:
		return 0
	params["_upgrade_tick_count"] = int(params.get("_upgrade_tick_count", 0)) + 1
	if params["_upgrade_tick_count"] % period != 0:
		return 0
	return int(params.get("upgrade_tick_bonus", 0))


# ─── 시점마다의 처리 (_triggers) ───
static func _poison_enemies(
		bm: Object, _owner_id: String, amount: int, _key: String, _ctx: Dictionary
) -> void:
	for i: int in range(bm._enemies.size()):
		if bm._enemy_alive[i]:
			bm._apply_status_to_enemy(i, "poison", amount)


static func _block_owner(
		bm: Object, owner_id: String, amount: int, _key: String, _ctx: Dictionary
) -> void:
	ResourceRules.add_block_quietly(bm, owner_id, amount)


# 진형의 힘: 내 차례가 시작될 때 체력 비율이 가장 낮은 아군에게 방어.
static func _guard_weakest(
		bm: Object, _owner_id: String, amount: int, _key: String, _ctx: Dictionary
) -> void:
	bm._gain_block(Targeting.lowest_hp_hero(bm), amount)


static func _heal_team(
		bm: Object, _owner_id: String, amount: int, power_key: String, _ctx: Dictionary
) -> void:
	if not bm.team_mgr:
		return
	var params: Dictionary = bm._active_powers[power_key].get("params", {})
	for hero: Resource in bm.team_mgr.heroes:
		bm._heal_hero_safe(hero.hero_id, amount)
	if params.has("remaining_turns"):
		params["remaining_turns"] -= 1
		if params["remaining_turns"] <= 0:
			bm._active_powers.erase(power_key)


static func _draw(
		bm: Object, owner_id: String, amount: int, _key: String, _ctx: Dictionary
) -> void:
	if bm.deck_mgr:
		bm.deck_mgr.draw_cards_h(owner_id, amount)
		bm._cards_drawn_this_turn += amount


static func _raise_morale(
		bm: Object, owner_id: String, amount: int, _key: String, _ctx: Dictionary
) -> void:
	ResourceRules.raise_morale(bm, owner_id, amount)


static func _summon(
		bm: Object, owner_id: String, amount: int, _key: String, _ctx: Dictionary
) -> void:
	var status: Dictionary = ResourceRules.hero_status_of(bm, owner_id)
	status["tokens"] = mini(status.get("tokens", 0) + amount, bm.get_token_cap(owner_id))
	bm.status_applied.emit(owner_id, "tokens", amount)


static func _pay_attack_discount(
		bm: Object, owner_id: String, amount: int, power_key: String, _ctx: Dictionary
) -> void:
	if bm.deck_mgr:
		bm.deck_mgr.reserve_cost_reduction(owner_id, amount, 1, true)
		bm._active_powers.erase(power_key)


static func _pay_free_card(
		bm: Object, owner_id: String, _amount: int, power_key: String, _ctx: Dictionary
) -> void:
	if bm.deck_mgr:
		bm.deck_mgr.reserve_cost_reduction(owner_id, FREE_CARD_REDUCTION, 1)
		bm._active_powers.erase(power_key)


static func _pay_energy(
		bm: Object, owner_id: String, amount: int, power_key: String, _ctx: Dictionary
) -> void:
	if bm.deck_mgr:
		bm.deck_mgr.add_energy_h(owner_id, amount)
		bm._active_powers.erase(power_key)


static func _legion_morale(
		bm: Object, owner_id: String, amount: int, _key: String, _ctx: Dictionary
) -> void:
	var soldiers: int = int(bm._hero_status.get(owner_id, {}).get("tokens", 0))
	if soldiers >= LEGION_MORALE_SOLDIERS:
		ResourceRules.grant_morale(bm, owner_id, amount)


static func _morale_guard(
		bm: Object, owner_id: String, amount: int, _key: String, _ctx: Dictionary
) -> void:
	var morale: int = int(bm._hero_status.get(owner_id, {}).get("morale", 0))
	bm._gain_block(owner_id, mini(morale, MORALE_GUARD_CAP) * amount)


static func _counter_attack(
		bm: Object, owner_id: String, amount: int, _key: String, ctx: Dictionary
) -> void:
	var enemy_index: int = ctx.get("enemy_index", -1)
	var block: int = bm._hero_block.get(owner_id, 0)
	if enemy_index >= 0 and block > 0:
		bm._deal_damage_to_enemy(enemy_index, int(block * amount / 100.0))


static func _grow_strength(
		bm: Object, owner_id: String, amount: int, _key: String, _ctx: Dictionary
) -> void:
	bm._active_powers["power.strength_player:" + owner_id] = {
		"value": value_of(bm, "power.strength_player", owner_id) + amount,
		"owner_id": owner_id,
		"params": {},
	}
	bm.active_powers_changed.emit()
