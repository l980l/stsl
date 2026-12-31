extends RefCounted
# 방어·사기·병사·희생 수치처럼 쌓고 쓰는 값, 그리고 '차례당 N번' 장부.

# 고쳐 쓸 수 있는 영웅 상태. 없으면 만든다.
static func hero_status_of(bm: Object, hero_id: String) -> Dictionary:
	return bm._hero_status.get_or_add(hero_id, {})


# ─── 방어 ───
static func gain_block(bm: Object, hero_id: String, amount: int) -> void:
	if amount <= 0 or (bm.team_mgr != null and not bm.team_mgr.is_alive(hero_id)):
		return
	add_block_quietly(bm, hero_id, amount)
	bm.hero_block_gained.emit(hero_id, amount)


# 신호 없이 방어만 더한다. 알릴지는 부르는 쪽이 정한다.
static func add_block_quietly(bm: Object, hero_id: String, amount: int) -> void:
	bm._hero_block[hero_id] = bm._hero_block.get(hero_id, 0) + amount


static func spend_block(bm: Object, hero_id: String, cap: int) -> int:
	var spent: int = mini(bm._hero_block.get(hero_id, 0), maxi(0, cap))
	bm._hero_block[hero_id] = bm._hero_block.get(hero_id, 0) - spent
	if spent > 0:
		bm.hero_block_gained.emit(hero_id, -spent)
	return spent


# ─── 영웅이 쌓은 값 ───
static func spend_hero_resource(bm: Object, owner_id: String, key: String, cap: int) -> int:
	var status: Dictionary = hero_status_of(bm, owner_id)
	var spent: int = mini(status.get(key, 0), cap)
	status[key] = status.get(key, 0) - spent
	emit_status_drop(bm, owner_id, key, status[key])
	if key == "morale":
		bm.morale_changed.emit(owner_id, status[key])
		if spent > 0:
			on_morale_spent(bm, owner_id)
	return spent


static func grant_morale(bm: Object, hero_id: String, amount: int) -> void:
	var status: Dictionary = hero_status_of(bm, hero_id)
	status["morale"] = status.get("morale", 0) + amount
	bm.status_applied.emit(hero_id, "morale", amount)
	bm.morale_changed.emit(hero_id, status["morale"])


# 버프 동작 없이 사기 숫자만 올린다.
static func raise_morale(bm: Object, hero_id: String, amount: int) -> void:
	var status: Dictionary = hero_status_of(bm, hero_id)
	status["morale"] = status.get("morale", 0) + amount
	bm.morale_changed.emit(hero_id, status["morale"])


# 황제의 의지: 내 차례에 내 사기를 소비할 때마다 카드 1장 (차례당 권능 값만큼).
static func on_morale_spent(bm: Object, hero_id: String) -> void:
	var power: Dictionary = bm._active_powers.get("power.morale_spend_draw:" + hero_id, {})
	if power.is_empty() or bm.deck_mgr == null or bm.get_current_hero_id() != hero_id:
		return
	if use_limited_per_turn(bm, hero_id, "morale_spend_draw", int(power.get("value", 0))):
		bm.deck_mgr.draw_cards_h(hero_id, 1)


static func add_first_hit_bonus(bm: Object, hero_id: String, amount: int) -> void:
	var status: Dictionary = hero_status_of(bm, hero_id)
	status["next_attack_first_hit_bonus"] = (
			status.get("next_attack_first_hit_bonus", 0) + amount
	)


# 카드로 체력을 바친다. 실제로 잃은 만큼 희생 수치가 쌓인다.
static func sacrifice_hp(bm: Object, hero_id: String, amount: int) -> void:
	var before: int = bm.team_mgr.get_current_hp(hero_id)
	bm.team_mgr.take_damage(hero_id, amount)
	var lost: int = before - bm.team_mgr.get_current_hp(hero_id)
	var status: Dictionary = hero_status_of(bm, hero_id)
	status["sacrifice_bank"] = status.get("sacrifice_bank", 0) + lost
	# 성녀의 화염: 전투 동안 바친 합은 희생 수치와 달리 쓰여도 줄지 않는다.
	if lost > 0:
		bm._sacrificed_battle[hero_id] = int(bm._sacrificed_battle.get(hero_id, 0)) + lost
	bm.status_applied.emit(hero_id, "sacrifice_bank", status["sacrifice_bank"])


# 생존 영웅 전원의 합 (사기·병사)
static func team_total(bm: Object, key: String) -> int:
	var total: int = 0
	if bm.team_mgr:
		for hero: Resource in bm.team_mgr.get_living_heroes():
			total += int(bm._hero_status.get(hero.hero_id, {}).get(key, 0))
	return total


# ─── 적에게 쌓인 값 ───
static func spend_enemy_status(bm: Object, index: int, key: String, cap: int) -> int:
	var status: Dictionary = bm._enemy_status[index]
	var spent: int = mini(int(status.get(key, 0)), maxi(0, cap))
	status[key] = int(status.get(key, 0)) - spent
	if spent > 0:
		bm.status_applied.emit("enemy_%d" % index, key, status[key])
	return spent


static func emit_status_drop(bm: Object, target: String, key: String, left: int) -> void:
	bm.status_dropping = true
	bm.status_applied.emit(target, key, left)
	bm.status_dropping = false


# ─── 차례당 N번 ───
static func turn_uses_of(bm: Object, owner_id: String) -> Dictionary:
	return bm._turn_effect_uses.get_or_add(owner_id, {})


static func use_once_per_turn(bm: Object, owner_id: String, key: String) -> bool:
	var uses: Dictionary = turn_uses_of(bm, owner_id)
	if uses.get(key, false):
		return false
	uses[key] = true
	return true


static func use_limited_per_turn(
		bm: Object, owner_id: String, key: String, limit: int
) -> bool:
	var uses: Dictionary = turn_uses_of(bm, owner_id)
	var used: int = int(uses.get(key, 0))
	if used >= limit:
		return false
	uses[key] = used + 1
	return true
