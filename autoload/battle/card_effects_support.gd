extends RefCounted
# 방어·회복·드로우·기력·사기·병사처럼 아군을 돕는 카드 효과 (rule_id 가 없는 것).

const EffectRes = preload("res://resources/effect_resource.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")


static func handlers() -> Dictionary:
	return {
		EffectRes.EffectType.BLOCK: _block,
		EffectRes.EffectType.BLOCK_ALL: _block_all,
		EffectRes.EffectType.FORMATION_BLOCK: _formation_block,
		EffectRes.EffectType.BLOCK_PER_CARDS_PLAYED: _block_per_cards_played,
		EffectRes.EffectType.MORALE_TO_BLOCK: _morale_to_block,
		EffectRes.EffectType.CONSUME_TEAM_MORALE: _consume_team_morale,
		EffectRes.EffectType.HEAL: _heal,
		EffectRes.EffectType.HEAL_ALL: _heal_all,
		EffectRes.EffectType.HEAL_PER_DEAD_ALLY: _heal_per_dead_ally,
		EffectRes.EffectType.REVIVE: _revive,
		EffectRes.EffectType.SACRIFICE_HP: _sacrifice_hp,
		EffectRes.EffectType.GAIN_MORALE: _gain_morale,
		EffectRes.EffectType.SUMMON_TOKEN: _summon_token,
		EffectRes.EffectType.DRAW: _draw,
		EffectRes.EffectType.ON_KILL_DRAW: _draw_per_kill,
		EffectRes.EffectType.DRAW_PER_ENTHRALL: _draw_per_enthrall,
		EffectRes.EffectType.DISCARD_PICK_DRAW: _discard_pick_draw,
		EffectRes.EffectType.ENERGY: _energy,
		EffectRes.EffectType.COST_NEXT: _cost_next,
		EffectRes.EffectType.COST_ZERO_TURN: _cost_zero_turn,
	}


static func _block(bm: Object, play: CardPlay, effect: Resource) -> void:
	var hero_id: String = play.ally_or_owner() if effect.target == "ALLY" else play.owner_id
	bm._gain_block(hero_id, effect.value)


# 사망 영웅 제외 — 살아있는 영웅만 BLOCK
static func _block_all(bm: Object, _play: CardPlay, effect: Resource) -> void:
	if bm.team_mgr:
		_block_living_heroes(bm, effect.value)


static func _formation_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.team_mgr:
		var count: int = bm.team_mgr.get_living_heroes().size()
		ResourceRules.add_block_quietly(bm, play.owner_id, count * effect.value)


# 본인 영웅 차례 내 카드 사용 횟수 (DeckManager 영웅별)
static func _block_per_cards_played(bm: Object, play: CardPlay, effect: Resource) -> void:
	var played: int = 0
	if bm.deck_mgr:
		played = bm.deck_mgr.get_cards_played_this_turn(play.owner_id)
	ResourceRules.add_block_quietly(bm, play.owner_id, played * effect.value)


static func _morale_to_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	var morale: int = bm._hero_status.get(play.owner_id, {}).get("morale", 0)
	if morale > 0:
		ResourceRules.add_block_quietly(bm, play.owner_id, morale * effect.value)


# 교차 영웅: 생존 영웅 각자 value 사기 소모 → 소모 총량 × bonus_value 만큼 팀 전체 방어
static func _consume_team_morale(bm: Object, _play: CardPlay, effect: Resource) -> void:
	if not bm.team_mgr:
		return
	var spent: int = 0
	for hero: Resource in bm.team_mgr.heroes:
		if not bm.team_mgr.is_alive(hero.hero_id):
			continue
		var morale: int = bm._hero_status.get(hero.hero_id, {}).get("morale", 0)
		var taken: int = mini(morale, effect.value)
		if taken > 0:
			bm._hero_status[hero.hero_id]["morale"] = morale - taken
			bm.morale_changed.emit(hero.hero_id, morale - taken)
			ResourceRules.on_morale_spent(bm, hero.hero_id)
			spent += taken
	if spent > 0:
		_block_living_heroes(bm, spent * effect.bonus_value)


static func _heal(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.team_mgr:
		return
	var hero_id: String = Targeting.heal_target(bm, effect, play.owner_id, play.ally_id)
	bm._heal_hero_safe(hero_id, effect.value)
	# 성녀의 방패 (잔다르크×이순신): 잔다르크 힐 시 대상 방어구 +40
	if play.owner_id == "joan_of_arc" and bm.team_mgr.is_alive("yi_sun_sin"):
		var block: int = bm.combat_literal(40)
		ResourceRules.add_block_quietly(bm, hero_id, block)
		bm.hero_block_gained.emit(hero_id, block)
		bm.hero_block_vfx.emit(hero_id)


# 사망 영웅 제외 — 살아있는 영웅만 HEAL (REVIVE 는 별도 effect_type)
static func _heal_all(bm: Object, _play: CardPlay, effect: Resource) -> void:
	if not bm.team_mgr:
		return
	var amount: int = effect.value
	if effect.status_type == "dead_ally_count":
		amount *= Targeting.dead_hero_count(bm)
	for hero: Resource in bm.team_mgr.heroes:
		if bm.team_mgr.is_alive(hero.hero_id):
			bm._heal_hero_safe(hero.hero_id, amount)


static func _heal_per_dead_ally(bm: Object, play: CardPlay, effect: Resource) -> void:
	var dead: int = Targeting.dead_hero_count(bm)
	if dead <= 0:
		return
	if effect.target == "ALL":
		for hero: Resource in bm.team_mgr.heroes:
			bm._heal_hero_safe(hero.hero_id, dead * effect.value)
	else:
		bm._heal_hero_safe(play.owner_id, dead * effect.value)


static func _revive(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.team_mgr:
		return
	var hero_id: String = play.ally_id
	if hero_id == "" or bm.team_mgr.is_alive(hero_id):
		hero_id = Targeting.first_dead_hero(bm)
	if hero_id == "":
		return
	var hero: Resource = bm.team_mgr.get_hero(hero_id)
	if hero != null:
		@warning_ignore("integer_division")
		var hp: int = maxi(1, hero.max_hp * effect.value / 100)
		bm.team_mgr.revive(hero_id, hp)


static func _sacrifice_hp(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.team_mgr:
		ResourceRules.sacrifice_hp(bm, play.owner_id, effect.value)
		bm._check_lose_condition()


static func _gain_morale(bm: Object, play: CardPlay, effect: Resource) -> void:
	ResourceRules.grant_morale(bm, play.owner_id, effect.value)


static func _summon_token(bm: Object, play: CardPlay, effect: Resource) -> void:
	var status: Dictionary = ResourceRules.hero_status_of(bm, play.owner_id)
	var tokens: int = status.get("tokens", 0) + effect.value
	status["tokens"] = mini(tokens, bm.get_token_cap(play.owner_id))
	bm.status_applied.emit(play.owner_id, "tokens", effect.value)


static func _draw(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.deck_mgr:
		bm.deck_mgr.draw_cards_h(play.owner_id, effect.value)
		bm._cards_drawn_this_turn += effect.value


# 이번 카드로 처치된 적 수만큼 본인 영웅 드로우
static func _draw_per_kill(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.deck_mgr:
		for _i: int in range(bm._kills_this_card):
			bm.deck_mgr.draw_cards_h(play.owner_id, effect.value)


# 이번 카드로 반함 발동 횟수 × value, 본인 영웅 드로우
static func _draw_per_enthrall(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.deck_mgr and bm._enthralls_this_card > 0:
		var count: int = bm._enthralls_this_card * effect.value
		bm.deck_mgr.draw_cards_h(play.owner_id, count)
		bm._cards_drawn_this_turn += count


static func _discard_pick_draw(bm: Object, play: CardPlay, effect: Resource) -> void:
	bm._trigger_discard_pick(effect.value, 1, play.owner_id)


static func _energy(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.deck_mgr:
		bm.deck_mgr.add_energy_h(play.owner_id, effect.value)


static func _cost_next(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.deck_mgr:
		bm.deck_mgr.add_pending_cost_reduction(play.owner_id, effect.value)


static func _cost_zero_turn(bm: Object, play: CardPlay, _effect: Resource) -> void:
	if bm.deck_mgr:
		bm.deck_mgr.set_pending_all_cost_zero(play.owner_id, true)


static func _block_living_heroes(bm: Object, amount: int) -> void:
	for hero: Resource in bm.team_mgr.heroes:
		if bm.team_mgr.is_alive(hero.hero_id):
			ResourceRules.add_block_quietly(bm, hero.hero_id, amount)
			bm.hero_block_gained.emit(hero.hero_id, amount)
