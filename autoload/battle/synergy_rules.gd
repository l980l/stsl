extends RefCounted
# 영웅 조합(시너지) 효과. 화면이 있으면 연출 신호만 보내고, 연출이 터질 때 battle_scene 이
# apply_synergy_* 로 효과를 넣는다. 화면이 없으면(테스트) 여기서 바로 넣는다.

const EffectRes = preload("res://resources/effect_resource.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")
const TurnQueue = preload("res://autoload/battle/turn_queue.gd")

const VOW_BANK_CAP: int = 60  # 검사의 약속: 이순신 차례 끝 방어 이월 상한 (기존 단위)
const VOW_TURNS: int = 999  # 전투 끝까지
const VENOM_DELAY: float = 0.2  # 독침 반격: 맞은 뒤 반격 연출이 뜨기까지

# 조합 이름의 번역 키 → 함께 살아 있어야 하는 두 영웅 (화면에 보이는 순서)
const PAIRS := {
	"synergy.napoleon_yi.name": ["napoleon", "yi_sun_sin"],
	"synergy.yi_cleopatra.name": ["yi_sun_sin", "cleopatra"],
	"synergy.napoleon_cleopatra.name": ["napoleon", "cleopatra"],
	"synergy.joan_napoleon.name": ["joan_of_arc", "napoleon"],
	"synergy.genghis_cleopatra.name": ["genghis_khan", "cleopatra"],
	"synergy.musashi_yi.name": ["musashi", "yi_sun_sin"],
	"synergy.joan_yi.name": ["joan_of_arc", "yi_sun_sin"],
	"synergy.joan_cleopatra.name": ["joan_of_arc", "cleopatra"],
	"synergy.joan_genghis.name": ["joan_of_arc", "genghis_khan"],
	"synergy.joan_musashi.name": ["joan_of_arc", "musashi"],
	"synergy.napoleon_genghis.name": ["napoleon", "genghis_khan"],
	"synergy.napoleon_musashi.name": ["napoleon", "musashi"],
	"synergy.yi_genghis.name": ["yi_sun_sin", "genghis_khan"],
	"synergy.genghis_musashi.name": ["genghis_khan", "musashi"],
	"synergy.cleopatra_musashi.name": ["cleopatra", "musashi"],
}


static func active(bm: Object) -> Array:
	if bm.team_mgr == null:
		return []
	var synergies: Array = []
	for pair: String in PAIRS:
		if _both_alive(bm, pair):
			synergies.append({
				"name_key": pair, "desc_key": pair.trim_suffix(".name") + ".desc",
			})
	return synergies


# 이 카드를 내면 조합 효과가 붙는가 (손패의 후광 표시용)
static func has_bonus(bm: Object, card: Resource) -> bool:
	if bm.team_mgr == null:
		return false
	return card.effects.any(
			func(effect: Resource) -> bool: return _glows(bm, card.owner_id, effect)
	)


# ─── 카드에 붙는 조합 ───
# 카드의 효과가 모두 들어간 뒤
static func after_card(bm: Object, card: Resource, target: int) -> void:
	if bm.team_mgr == null:
		return
	for effect: Resource in card.effects:
		match effect.effect_type:
			EffectRes.EffectType.GAIN_MORALE:
				_iron_march(bm, card.owner_id, effect.value)
				_conquerors_momentum(bm, card.owner_id, effect.value)
			EffectRes.EffectType.SACRIFICE_HP:
				_blade_of_sacrifice(bm, card.owner_id)
			EffectRes.EffectType.APPLY_STATUS:
				if effect.status_type == "poison":
					_holy_poison(bm, card.owner_id, target)


# 공격 카드의 효과가 들어가기 전
static func on_attack_card(bm: Object, owner_id: String) -> void:
	if owner_id != "musashi":
		return
	_swordsman_vow_speed(bm)
	# 황제의 무도 (나폴레옹×무사시): 적이 1명뿐일 때 무사시가 공격하면 나폴레옹 사기 +1 (무사시 차례당 1회)
	_emperor_dance(bm, "synergy_emperor_dance_solo", 1)


# 황제의 무도 (나폴레옹×무사시): 무사시가 처치해 적이 1명만 남으면 나폴레옹 사기 +2 (차례당 1회)
static func on_enemy_killed(bm: Object, killer_id: String) -> void:
	if killer_id == "musashi":
		_emperor_dance(bm, "synergy_emperor_dance", 2)


# ─── 검사의 약속 (이순신×무사시) ───
# 이순신이 내어 준 방어만큼 무사시의 다음 공격 첫 타가 세진다.
static func bank_swordsman_vow(bm: Object, amount: int) -> void:
	if amount > 0 and bm.team_mgr.is_alive("musashi"):
		ResourceRules.add_first_hit_bonus(bm, "musashi", amount)
		bm.synergy_triggered.emit("synergy.musashi_yi.name", "yi_sun_sin")


# 이순신 차례가 끝날 때 남은 방어의 절반(최대 6)을 무사시 다음 공격 첫 타에 더한다.
static func on_hero_turn_end(bm: Object, hero_id: String) -> void:
	if hero_id == "yi_sun_sin":
		@warning_ignore("integer_division")
		var half: int = bm._hero_block.get(hero_id, 0) / 2
		bank_swordsman_vow(bm, mini(half, bm.combat_literal(VOW_BANK_CAP)))


# ─── 병사 ───
static func on_soldier_hit(bm: Object, owner_id: String, enemy_index: int) -> void:
	if bm.team_mgr == null or not bm.team_mgr.is_alive("cleopatra"):
		return
	if not bm._enemy_alive[enemy_index]:
		return
	match owner_id:
		"napoleon":  # 혼란의 돌격 (황제×파라오): 나폴레옹 병사 공격 1회당 매혹 +3
			bm._apply_status_to_enemy(enemy_index, "charm", bm.combat_literal(3))
			bm.synergy_triggered.emit("synergy.napoleon_cleopatra.name", owner_id)
		"genghis_khan":  # 약탈과 독 (정복자×파라오): 칭기즈칸 병사 공격 1회당 독 +5
			bm._apply_status_to_enemy(enemy_index, "poison", bm.combat_literal(5))
			bm.synergy_triggered.emit("synergy.genghis_cleopatra.name", owner_id)


# 수륙 협공 (이순신×칭기즈칸): 본인 병사에 이어 병사를 내보낼 짝 (없으면 "")
static func volley_partner(bm: Object, hero_id: String) -> String:
	if (
			hero_id not in PAIRS["synergy.yi_genghis.name"]
			or not _both_alive(bm, "synergy.yi_genghis.name")
	):
		return ""
	return "genghis_khan" if hero_id == "yi_sun_sin" else "yi_sun_sin"


# ─── 치명타 ───
# 독날 (클레오파트라×무사시): 반함 상태 적에게 치명타 확률 100%
static func crit_is_certain(bm: Object, enemy_index: int) -> bool:
	return (
			bm.team_mgr != null and _both_alive(bm, "synergy.cleopatra_musashi.name")
			and enemy_index < bm._enemy_status.size()
			and bm._enemy_status[enemy_index].get("enthrall", 0) > 0
	)


# 초원의 결투사 (칭기즈칸×무사시): 무사시가 칭기즈칸 표식이 있는 적을 치면 표식을 지우고 치명타 확정 (차례당 1회).
static func steppe_duel_crit(bm: Object, enemy_index: int, attacker: String) -> bool:
	if attacker != "musashi" or bm.team_mgr == null or not bm.team_mgr.is_alive("genghis_khan"):
		return false
	if enemy_index < 0 or enemy_index >= bm._enemy_status.size():
		return false
	if (
			"genghis_khan" not in bm._enemy_status[enemy_index].get("marked_by", [])
			or not ResourceRules.use_once_per_turn(bm, "musashi", "synergy_steppe_duel")
	):
		return false
	StatusRules.erase_mark(bm, enemy_index, "genghis_khan")
	bm.synergy_triggered.emit("synergy.genghis_musashi.name", attacker)
	return true


# 신의 원정 (잔다르크×칭기즈칸): 아군 치명타 발동 시 아군 전체 힐 +30
static func on_crit(bm: Object, enemy_index: int) -> void:
	if bm.team_mgr != null and _both_alive(bm, "synergy.joan_genghis.name"):
		bm.synergy_triggered.emit("synergy.joan_genghis.name", "joan_of_arc")
		_drain_heal(bm, bm.combat_literal(30), enemy_index)


# ─── 피격·회복 ───
# 독침 반격 (이순신×클레오파트라): 파티원 피격 시 클레오파트라가 공격한 적에 독 30 반격.
# 적 공격 impact 이후 — 클레오 → 적 독 VFX, VFX 임팩트 시점에 poison 적용 (battle_scene).
static func on_hero_hit(bm: Object, hero_id: String, enemy_index: int) -> void:
	if not bm._enemy_alive[enemy_index] or not _both_alive(bm, "synergy.yi_cleopatra.name"):
		return
	bm.synergy_triggered.emit("synergy.yi_cleopatra.name", hero_id)
	var poison: int = bm.combat_literal(30)
	if not bm.is_inside_tree():
		bm.apply_synergy_status_to_enemy(enemy_index, "poison", poison, "cleopatra")
		return
	bm.get_tree().create_timer(VENOM_DELAY).timeout.connect(func() -> void:
		if bm.is_enemy_alive(enemy_index):
			bm.synergy_counter_vfx.emit("cleopatra", enemy_index, "poison", poison)
	)


static func on_heal(bm: Object, hero_id: String, amount: int, healed: int) -> void:
	# 성전 (잔다르크×나폴레옹): 잔다르크 차례에 실제로 회복시키면 나폴레옹 사기 +1 (차례당 1회)
	if (
			healed > 0 and bm.get_current_hero_id() == "joan_of_arc"
			and bm.team_mgr.is_alive("napoleon")
			and ResourceRules.use_once_per_turn(bm, "joan_of_arc", "synergy_holy_war")
	):
		ResourceRules.grant_morale(bm, "napoleon", 1)
		bm.synergy_triggered.emit("synergy.joan_napoleon.name", "joan_of_arc")
	# 성녀의 방패 (성녀×통제사): 힐 적용 시 대상 방어구 +30
	if amount > 0 and _both_alive(bm, "synergy.joan_yi.name"):
		ResourceRules.add_block_quietly(bm, hero_id, bm.combat_literal(30))
		bm.hero_block_vfx.emit(hero_id)
		bm.synergy_triggered.emit("synergy.joan_yi.name", hero_id)


# ─── 내부 ───
static func _both_alive(bm: Object, pair: String) -> bool:
	return bm.team_mgr.is_alive(PAIRS[pair][0]) and bm.team_mgr.is_alive(PAIRS[pair][1])


static func _any_alive(bm: Object, hero_ids: Array) -> bool:
	return hero_ids.any(func(id: String) -> bool: return bm.team_mgr.is_alive(id))


static func _living_ids(bm: Object) -> Array:
	return bm.team_mgr.get_living_heroes().map(func(h: Resource) -> String: return h.hero_id)


# 무사시가 공격할 때 이순신에게 방어가 있으면 두 영웅 속도 +1 (전투 동안).
static func _swordsman_vow_speed(bm: Object) -> void:
	if not bm.team_mgr.is_alive("yi_sun_sin") or bm._hero_block.get("yi_sun_sin", 0) <= 0:
		return
	for hero_id: String in ["musashi", "yi_sun_sin"]:
		var actor_id: String = TurnQueue.hero_actor(hero_id)
		var old_speed: int = TurnQueue.actor_speed(bm, actor_id)
		var entries: Array = StatusRules.speed_entries(
				ResourceRules.hero_status_of(bm, hero_id), "speed_bonus"
		)
		# 전투 지속 항목 하나에 누적 — 툴팁 1줄 유지
		var lasting: Array = entries.filter(
				func(entry: Dictionary) -> bool: return int(entry.get("dur", 0)) >= VOW_TURNS
		)
		if lasting.is_empty():
			entries.append({"value": 1, "dur": VOW_TURNS})
		else:
			lasting[0]["value"] = int(lasting[0].get("value", 0)) + 1
		TurnQueue.adjust_for_speed_change(bm, actor_id, old_speed)
		bm.status_applied.emit(hero_id, "speed_bonus", 1)
	bm.synergy_triggered.emit("synergy.musashi_yi.name", "musashi")


static func _emperor_dance(bm: Object, use_key: String, morale: int) -> void:
	if (
			bm._get_living_enemy_count() == 1 and bm.team_mgr.is_alive("napoleon")
			and ResourceRules.use_once_per_turn(bm, "musashi", use_key)
	):
		ResourceRules.grant_morale(bm, "napoleon", morale)
		bm.synergy_triggered.emit("synergy.napoleon_musashi.name", "musashi")


# 철벽 진군 (나폴레옹×이순신) — 사기 획득 시 아군 전원 방어도 +(획득 사기×5)
static func _iron_march(bm: Object, owner_id: String, morale: int) -> void:
	if owner_id != "napoleon" or not bm.team_mgr.is_alive("yi_sun_sin"):
		return
	for hero_id: String in _living_ids(bm):
		ResourceRules.add_block_quietly(bm, hero_id, bm.combat_literal(morale * 5))
		bm.hero_block_vfx.emit(hero_id)
	bm.synergy_triggered.emit("synergy.napoleon_yi.name", owner_id)


# 정복자의 기세 (나폴레옹×칭기즈칸) — 사기 획득 카드 시 파트너도 동일 사기
static func _conquerors_momentum(bm: Object, owner_id: String, morale: int) -> void:
	if owner_id not in PAIRS["synergy.napoleon_genghis.name"]:
		return
	var partner: String = "genghis_khan" if owner_id == "napoleon" else "napoleon"
	if not bm.team_mgr.is_alive(partner):
		return
	bm.synergy_triggered.emit("synergy.napoleon_genghis.name", owner_id)
	if bm.is_inside_tree():
		# 파트너 사기 획득 — morale VFX 임팩트 시점에 적용
		bm.synergy_ally_vfx.emit("morale", [partner], morale, 0)
	else:
		ResourceRules.raise_morale(bm, partner, morale)


# 희생의 칼날 (잔다르크×무사시) — 체력 희생 시 파티 전원 속도 +5 (3턴) — 속도 버프 VFX 임팩트에 적용
static func _blade_of_sacrifice(bm: Object, owner_id: String) -> void:
	if owner_id != "joan_of_arc" or not bm.team_mgr.is_alive("musashi"):
		return
	bm.synergy_triggered.emit("synergy.joan_musashi.name", owner_id)
	var hero_ids: Array = _living_ids(bm)
	if bm.is_inside_tree():
		bm.synergy_ally_vfx.emit("speed_buff", hero_ids, 5, 3)
	else:
		for hero_id: String in hero_ids:
			bm.apply_speed_bonus(hero_id, 5, 3)


# 성스러운 독 (성녀×파라오): 클레오파트라 독 부여 시 아군 전체 회복 +15 — 흡수 VFX 임팩트에 적용
static func _holy_poison(bm: Object, owner_id: String, target: int) -> void:
	if owner_id == "cleopatra" and bm.team_mgr.is_alive("joan_of_arc"):
		bm.synergy_triggered.emit("synergy.joan_cleopatra.name", owner_id)
		_drain_heal(bm, bm.combat_literal(15), target)


static func _drain_heal(bm: Object, amount: int, enemy_index: int) -> void:
	var hero_ids: Array = _living_ids(bm)
	if bm.is_inside_tree():
		bm.synergy_drain_vfx.emit(hero_ids, amount, enemy_index)
	else:
		for hero_id: String in hero_ids:
			bm._heal_hero_safe(hero_id, amount)


static func _glows(bm: Object, owner_id: String, effect: Resource) -> bool:
	match effect.effect_type:
		EffectRes.EffectType.GAIN_MORALE:
			return owner_id == "napoleon" and _any_alive(bm, ["yi_sun_sin", "genghis_khan"])
		EffectRes.EffectType.CONSUME_MORALE:
			var morale: int = bm._hero_status.get("napoleon", {}).get("morale", 0)
			return (
					owner_id == "napoleon" and morale >= effect.value
					and _any_alive(bm, ["cleopatra", "musashi"])
			)
		EffectRes.EffectType.REVIVE:
			return owner_id == "joan_of_arc" and bm.team_mgr.is_alive("yi_sun_sin")
		EffectRes.EffectType.PURGE_STATUS:
			return owner_id == "joan_of_arc" and bm.team_mgr.is_alive("cleopatra")
		EffectRes.EffectType.SACRIFICE_HP:
			return owner_id == "joan_of_arc" and bm.team_mgr.is_alive("musashi")
		EffectRes.EffectType.HEAL_ALL:
			return owner_id == "joan_of_arc" and _any_alive(bm, ["napoleon", "genghis_khan"])
		EffectRes.EffectType.DAMAGE:
			return _damage_glows(bm, owner_id, effect.target == "ALL")
		EffectRes.EffectType.CONDITIONAL_DMG:
			return (
					owner_id == "musashi" and effect.status_type == "enemy_count_1"
					and bm.team_mgr.is_alive("yi_sun_sin")
			)
		# 교차 영웅 빌드 카드 — 생존 영웅 2명 이상(팀)이면 후광
		EffectRes.EffectType.DAMAGE_PER_TEAM_MORALE, \
		EffectRes.EffectType.CONSUME_TEAM_MORALE, \
		EffectRes.EffectType.DAMAGE_PER_TEAM_TOKEN:
			return bm.team_mgr.get_living_heroes().size() >= 2
	return false


static func _damage_glows(bm: Object, owner_id: String, hits_all: bool) -> bool:
	match owner_id:
		"yi_sun_sin":
			if bm.team_mgr.is_alive("cleopatra") and _any_enemy_poisoned(bm):
				return true
			return hits_all and bm.team_mgr.is_alive("genghis_khan")
		"genghis_khan":
			return hits_all and bm.team_mgr.is_alive("cleopatra")
		"musashi":
			return _any_alive(bm, ["genghis_khan", "cleopatra"])
	return false


static func _any_enemy_poisoned(bm: Object) -> bool:
	return Targeting.living_enemies(bm).any(
			func(i: int) -> bool: return bm._enemy_status[i].get("poison_dmg", 0) > 0
	)
