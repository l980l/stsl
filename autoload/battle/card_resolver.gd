extends RefCounted
# 카드를 낸 뒤 효과가 들어가기까지의 진행: 연출을 띄우고, 효과마다 자기 연출이 터질 때까지 기다렸다가
# card_effects.gd 에 넘긴다. 효과가 하는 일 자체는 여기서 모른다.

const CardRes = preload("res://resources/card_resource.gd")
const EffectRes = preload("res://resources/effect_resource.gd")
const CardEffects = preload("res://autoload/battle/card_effects.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const DamageForecast = preload("res://autoload/battle/damage_forecast.gd")
const PowerRules = preload("res://autoload/battle/power_rules.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const SynergyRules = preload("res://autoload/battle/synergy_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")
const VfxSchedule = preload("res://autoload/battle/vfx_schedule.gd")

# 다음 공격 강화는 방어 연출을 기다리지 않는다. 바로 이어 낸 공격이 쓸 수 있어야 한다.
const FIRST_RULES := ["next_attack_first_hit_bonus", "duel_preparation"]


# 기다리는 동안 다른 카드·적의 행동이 끼어들므로, 이 카드의 것으로 표시해 둔 값들을 챙겨 둔다.
class Stage extends RefCounted:
	var clock: SceneTreeTimer = null
	var elapsed: float = 0.0
	var motion_wait: float = 0.0
	var several: bool = false  # 연출이 여럿인가
	var pending: Dictionary = {}  # 적 번호 → 예측 피해. 첫 효과가 들어가기 직전에 걷는다
	var prev_hint: String = ""
	var prev_card: Resource = null
	var prev_thorns: String = ""

	func now() -> float:
		return 60.0 - clock.time_left

	# 여기서 들어가는 피해·독은 이 카드와 그 주인의 것. 연출을 기다리는 동안에는 꺼 둔다 — 그 사이의 피해는 남의 것이다.
	func claim(bm: Object, card: Resource) -> void:
		prev_hint = bm._mech_source_hint
		prev_card = bm._mech_card_ctx
		prev_thorns = bm._thorns_attacker
		bm._mech_source_hint = card.owner_id
		bm._mech_card_ctx = card
		# 가시에 찔릴 영웅
		bm._thorns_attacker = (
				card.owner_id if card.card_type == CardRes.CardType.ATTACK else ""
		)

	func release_source(bm: Object) -> void:
		bm._mech_source_hint = prev_hint
		bm._mech_card_ctx = prev_card

	func clear_pending(bm: Object) -> void:
		for index: int in pending:
			DamageForecast.clear_pending(bm, index, pending[index])
		pending = {}


static func run(bm: Object, card: Resource, target: int, ally_id: String) -> void:
	# 카드 소유 영웅이 사망 상태면 효과 없음
	if bm.team_mgr and not bm.team_mgr.is_alive(card.owner_id):
		return
	_note_attack_order(bm, card)
	# 기동의 권능: 이 카드를 내기 전에 이미 올라와 있던 권능만 발동한다 (권능 카드 자신은 세지 않는다).
	var ping_power: Dictionary = bm._active_powers.get(
			"power.card_play_ping:" + card.owner_id, {}
	)
	var play := CardPlay.new(card, target, ally_id)
	var stage := Stage.new()
	var steps: Array = _start_vfx(bm, play)
	stage.motion_wait = bm.motion_wait
	stage.several = steps.size() > 1
	# 차지 중 카드의 예측 데미지 즉시 누적 — 다음 카드 입력 시 사망 예정 적 차단/UI 갱신
	stage.pending = bm._estimate_card_damage(card, target)
	for index: int in stage.pending:
		DamageForecast.add_pending(bm, index, stage.pending[index])
	if bm._vfx_speed_mul() > 0.0:
		stage.clock = bm.get_tree().create_timer(60.0)
	var queue: Array = _effect_queue(bm, play, steps, stage)
	bm._kills_this_card = 0
	bm._enthralls_this_card = 0
	if card.card_type == CardRes.CardType.ATTACK:
		play.hit_bonus = _take_first_hit_bonus(bm, card.owner_id)
		SynergyRules.on_attack_card(bm, card.owner_id)
	stage.claim(bm, card)
	if not await _apply_in_order(bm, play, queue, stage):
		return
	_replay_echo(bm, play)
	stage.release_source(bm)
	_forget_attack_order(bm, card)
	PowerRules.card_play_ping(bm, card.owner_id, ping_power)
	bm._apply_synergy_bonus(card, target)
	bm._thorns_attacker = stage.prev_thorns


# 효과를 차례로 넣는다. 기다리는 사이 전투가 끝났거나 주인이 쓰러졌으면 false.
static func _apply_in_order(
		bm: Object, play: CardPlay, queue: Array, stage: Stage
) -> bool:
	for entry: Dictionary in queue:
		if bm.team_mgr and not bm.team_mgr.is_alive(play.owner_id):
			break
		if entry["at"] > stage.elapsed + 0.02:
			if not await _wait_for_step(bm, play, entry, stage):
				stage.clear_pending(bm)
				return false
		# 첫 실제 적용 직전 1회 pending(예측 데미지) 차감 → 실제 데미지 시그널이 hp 갱신
		stage.clear_pending(bm)
		CardEffects.apply(bm, play, entry["effect"])
	return true


# 이 효과의 연출이 터질 때까지 기다린다 (다음 vfx_impact_resolved 신호 = 이 묶음의 빔).
# 처치·반함 수도 이 카드의 것이다. 기다리는 동안 다른 카드가 고쳐 쓰므로 보관했다가 되돌린다.
static func _wait_for_step(
		bm: Object, play: CardPlay, entry: Dictionary, stage: Stage
) -> bool:
	stage.release_source(bm)
	bm._thorns_attacker = stage.prev_thorns
	var own_kills: int = bm._kills_this_card
	var own_enthralls: int = bm._enthralls_this_card
	var left: float = entry["at"] - stage.now()
	var lived: bool = (
			entry["effect"].rule_id in VfxSchedule.SURVIVE_RULES
			and bm.is_enemy_alive(play.target)
	)
	if left > 0.0 and entry["has_impact"]:
		# 연출이 여럿이면 제 차례보다 이른 신호는 다른 연출의 것이다. 무기가 아직 닿지 않았을 때의 신호도 그렇다.
		var ignore_before: float = left - 0.1
		if not stage.several:
			ignore_before = stage.motion_wait - stage.now() - 0.05
		await bm._await_vfx_impact(left + 0.5, ignore_before)
	elif left > 0.0:
		await bm.get_tree().create_timer(left).timeout
	stage.elapsed = entry["at"]
	if not bm.is_battle_active:
		return false
	if bm.team_mgr and not bm.team_mgr.is_alive(play.owner_id):
		return false
	stage.claim(bm, play.card)
	bm._kills_this_card = own_kills
	bm._enthralls_this_card = own_enthralls
	bm._lived_at_hit = lived
	return true


# VFX 차지 시작 — battle_scene 이 받아 owner→target VFX 재생
static func _start_vfx(bm: Object, play: CardPlay) -> Array:
	bm.motion_wait = 0.0
	play.picks = _roll_random_hits(bm, play.card)
	bm.vfx_picks = play.picks
	var steps: Array = VfxSchedule.card_vfx_steps(bm, play)
	bm.vfx_steps = steps
	bm.card_vfx_charge_start.emit(play.card, play.target, play.ally_id)
	return steps


# 무작위 연타가 맞힐 적을 미리 고른다 — 연출이 실제로 맞을 적에게 가도록. 그 사이에 쓰러진 적은 맞힐 때 다시 고른다.
static func _roll_random_hits(bm: Object, card: Resource) -> Array:
	var picks: Array = []
	for effect: Resource in card.effects:
		if effect.effect_type != EffectRes.EffectType.MULTI_HIT_RANDOM or not picks.is_empty():
			continue
		var living: Array = Targeting.living_enemies(bm)
		for _hit: int in range(effect.hit_count if not living.is_empty() else 0):
			picks.append(living[randi() % living.size()])
	return picks


# 효과마다 {"effect", "at": 들어갈 시각(초), "has_impact": 터지는 신호가 오는가}. 적힌 순서를 지킨다.
# Effects resolve in authored order; VFX timing must not reorder sacrifice/payoff.
# 화면의 연출은 속도 설정과 상관없이 같은 빠르기로 뜬다. 그래서 설정을 곱하지 않은 시간으로 기다린다.
# 테스트 환경(_vfx_speed_mul()==0)에서는 시각이 모두 0 → 대기 없이 즉시 일괄 적용.
static func _effect_queue(
		bm: Object, play: CardPlay, steps: Array, stage: Stage
) -> Array:
	var queue: Array = []
	var is_attack: bool = play.card.card_type == CardRes.CardType.ATTACK
	for effect: Resource in play.card.effects:
		var entry: Dictionary = {"effect": effect, "at": 0.0, "has_impact": false}
		if stage.clock != null:
			var step: Dictionary = VfxSchedule.step_of(bm, steps, play, effect)
			if not step.is_empty():
				# 베기처럼 이펙트가 따로 없는 공격은 무기가 닿는 순간까지만 기다린다
				entry["at"] = step["at"] + stage.motion_wait
				entry["has_impact"] = step["at"] > step["start"]
		if not is_attack and effect.rule_id in FIRST_RULES:
			queue.push_front(entry)
		else:
			queue.append(entry)
	return queue


# 검사의 결의: 이번 차례 첫 공격 카드를 기록한다 (예측 피해보다 먼저).
# 선풍참: 이번 차례에 낸 공격 카드 수. 이 카드보다 먼저 낸 수는 카드마다 적어 둔다.
static func _note_attack_order(bm: Object, card: Resource) -> void:
	if card.card_type != CardRes.CardType.ATTACK or bm._in_echo_replay:
		return
	var uses: Dictionary = ResourceRules.turn_uses_of(bm, card.owner_id)
	if not uses.has("first_attack_card"):
		uses["first_attack_card"] = card.get_instance_id()
	var prior: int = int(uses.get("attack_cards", 0))
	uses["attack_cards"] = prior + 1
	uses.get_or_add("attack_order", {})[card.get_instance_id()] = prior


# 첫 공격 카드의 해결이 끝났다. 같은 카드를 이번 차례에 다시 내도 보너스는 없다.
static func _forget_attack_order(bm: Object, card: Resource) -> void:
	var uses: Dictionary = bm._turn_effect_uses.get(card.owner_id, {})
	if int(uses.get("first_attack_card", 0)) == card.get_instance_id():
		uses["first_attack_card"] = 0
	uses.get("attack_order", {}).erase(card.get_instance_id())


static func _take_first_hit_bonus(bm: Object, owner_id: String) -> int:
	var status: Dictionary = bm._hero_status.get(owner_id, {})
	var bonus: int = status.get("next_attack_first_hit_bonus", 0)
	status.erase("next_attack_first_hit_bonus")
	return bonus


# power.echo_next_attack: 이 ATTACK 카드 효과 전체를 1회 재시전 (재진입 가드)
static func _replay_echo(bm: Object, play: CardPlay) -> void:
	if bm._in_echo_replay or play.card.card_type != CardRes.CardType.ATTACK:
		return
	var key: String = "power.echo_next_attack:" + play.owner_id
	if not Targeting.can_act(bm, play.owner_id) or not bm._active_powers.has(key):
		return
	bm._active_powers.erase(key)
	bm.active_powers_changed.emit()
	bm._in_echo_replay = true
	play.hit_bonus = 0
	for effect: Resource in play.card.effects:
		if not Targeting.can_act(bm, play.owner_id):
			break
		CardEffects.apply_echo(bm, play, effect)
	bm._in_echo_replay = false
