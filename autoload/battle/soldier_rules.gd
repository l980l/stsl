extends RefCounted
# 병사(tokens): 차례가 시작될 때 나와서 무작위 적을 쏜다.

const PowerRules = preload("res://autoload/battle/power_rules.gd")
const SynergyRules = preload("res://autoload/battle/synergy_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")

# 영웅별 병사 공격 종류 — 이순신: 함포 폭발 / 칭기즈칸: 화살 / 그 외: 총탄
const DAMAGE_TYPES := {"yi_sun_sin": "explosive", "genghis_khan": "projectile"}
const DEFAULT_DAMAGE_TYPE := "bullet"
const PARTNER_DELAY: float = 0.6  # 수륙 협공: 본인 병사가 모두 복귀할 때까지


# 한 영웅의 병사 토큰 일괄 공격
static func run_attacks(bm: Object, owner_id: String, count: int) -> bool:
	var attacked: bool = false
	if bm._enemy_alive.has(true):
		bm.token_squad_called.emit(owner_id, count)
		if bm.is_inside_tree() and bm.turn_interval > 0.0:  # 다 나와 선 뒤에 쏜다
			var settings: Node = bm.get_node_or_null("/root/GameSettings")
			var pace: float = settings.anim_speed_multiplier if settings else 1.0
			var march: float = bm.SOLDIER_MARCH_TIME / maxf(pace, 0.01)
			await bm.get_tree().create_timer(march).timeout
			if not bm.is_battle_active:
				return attacked
	for soldier: int in range(count):
		if not bm._fire_token(owner_id, soldier):
			break
		attacked = true
		# 토큰 사이 짧은 랜덤 지연 — SFX 겹침 방지 (0.08~0.18s)
		if count > 1 and bm.is_inside_tree():
			await bm.get_tree().create_timer(0.08 + randf() * 0.10).timeout
			if not bm.is_battle_active:
				return attacked
	return attacked


# 병사 1명의 공격 1회 — 랜덤 생존 적에게 병사 피해(+칸의 깃발 보너스)와 조합 시너지. 생존 적이 없으면 false.
static func fire(
		bm: Object, owner_id: String, soldier: int, forced_target: int, extra_damage: int
) -> bool:
	var living: Array = Targeting.living_enemies(bm)
	if living.is_empty():
		return false
	var pick: int = forced_target
	if forced_target not in living:
		pick = living[randi() % living.size()]
	bm._last_attacker[pick] = owner_id
	# 토큰 인덱스 + 타겟 적 전달 — battle_scene 이 병사 타일 위치에서 VFX 발사
	bm.token_attack_fired.emit(owner_id, soldier, pick)
	var bonus: int = PowerRules.value_of(bm, "power.token_bonus_dmg", owner_id) + extra_damage
	var prev_hint: String = bm._mech_source_hint
	var prev_card: Resource = bm._mech_card_ctx
	bm._mech_card_ctx = null
	# 병사가 준 피해·독은 병사 주인의 것 (source_owner 를 넘기면 결투·처치 보상까지 바뀐다)
	bm._mech_source_hint = owner_id
	bm._firing_token = true
	bm._deal_damage_to_enemy(
			pick, bm.combat_literal(bm.TOKEN_DMG_PER_STACK) + bonus,
			DAMAGE_TYPES.get(owner_id, DEFAULT_DAMAGE_TYPE)
	)
	bm._firing_token = false
	SynergyRules.on_soldier_hit(bm, owner_id, pick)
	bm._mech_source_hint = prev_hint
	bm._mech_card_ctx = prev_card
	return true
