# autoload/enemy_signature_system.gd
# Phase 3 — 6 신화 시그니처 자동 적용. mythology 키 기반 분기.
# signatures_enabled=false 인 적은 모든 시그니처 미발동 (#1~3 인카운터 단순 적).
# BattleManager 인스턴스를 첫 인자로 받는 static 메서드 모음.
class_name EnemySignatureSystem
extends RefCounted

const CombatScale = preload("res://resources/balance/combat_scale.gd")

# ─── Hook: 적이 데미지 받음 ───
# 그리스 휴브리스 — 단일 25+ 피해 → 다음 턴 strength +2 (pending 플래그)
# 북유럽 라그나로크 — HP 30% 미만 도달 → 모든 적 strength +1 (전투당 1회)
static func on_enemy_damaged(bm: Object, idx: int, amount: int) -> void:
	if not _signatures_enabled(bm, idx):
		return
	var enemy: Resource = bm._enemies[idx]
	# 누적 피해 추적 (불교 인과응보용)
	bm._enemy_status[idx]["damage_taken"] = bm._enemy_status[idx].get("damage_taken", 0) + amount
	match enemy.mythology:
		"greek":
			if amount >= CombatScale.amount(25) and not bm._enemy_status[idx].get("greek_hubris_pending", false):
				bm._enemy_status[idx]["greek_hubris_pending"] = true
				bm.signature_fired.emit(idx, "hubris", "")  # 토스트용
		"norse":
			if not bm._enemy_status[idx].get("norse_ragnarok_fired", false) and bm._enemy_alive[idx]:
				var hp_ratio: float = float(bm._enemy_hp[idx]) / float(enemy.max_hp)
				if hp_ratio < 0.3:
					bm._enemy_status[idx]["norse_ragnarok_fired"] = true
					for i in range(bm._enemy_alive.size()):
						if bm._enemy_alive[i]:
							bm._apply_status_to_enemy(i, "strength", 1)
							bm.passive_buff_applied.emit(i, "strength", 1)
					bm.signature_fired.emit(idx, "ragnarok", "")  # 토스트용 (전투당 1회)

# ─── Hook: 적이 영웅에게 ATTACK ───
# 이집트 저주 누적 — 자기 ATTACK 적중 시 타겟에 vulnerable +1 자동 부여
static func on_enemy_attack(bm: Object, idx: int, target_hero_id: String) -> void:
	if not _signatures_enabled(bm, idx):
		return
	if target_hero_id == "":
		return
	var enemy: Resource = bm._enemies[idx]
	if enemy.mythology == "egyptian":
		bm._apply_status_to_hero(target_hero_id, "vulnerable", 1)
		bm.signature_fired.emit(idx, "egyptian_curse", target_hero_id)  # 토스트 (battle_scene 에서 1턴 1회 throttle), VFX 는 피격 타겟에

# ─── Hook: 적 사망 ───
# 불교 인과응보 — 받은 누적 피해의 25%를 ALL 영웅에 반환 (1회)
static func on_enemy_death(bm: Object, idx: int) -> void:
	if not _signatures_enabled(bm, idx):
		return
	var enemy: Resource = bm._enemies[idx]
	if enemy.mythology == "buddhist":
		var taken: int = bm._enemy_status[idx].get("damage_taken", 0)
		# 엘리트 난이도 배율로 늘어난 체력만큼 반사가 커지지 않게 원래 체력 기준으로 되돌린다.
		var hp_mul: float = float(enemy.get_meta("hp_mul", 1.0))
		var reflect: int = int(taken * 0.25 / hp_mul)
		if reflect > 0 and bm.team_mgr:
			# 인과응보는 이긴 전투를 뒤집지 않는다: 영웅 체력을 1 아래로 내리지 않는다(사용자 결정 2026-10-31).
			# 취약이면 피해가 1.5배로 불어나므로, 미리 깎은 값만으로는 모자라다. 마지막 체력 1은 피해 함수가 지킨다.
			for hero in bm.team_mgr.get_living_heroes():
				var survivable: int = mini(reflect, bm.team_mgr.get_current_hp(hero.hero_id) - 1 + bm._hero_block.get(hero.hero_id, 0))
				if survivable > 0:
					bm._deal_damage_to_hero(hero.hero_id, survivable, "", false, -1, {}, true)
			bm.signature_fired.emit(idx, "karma", "")  # 토스트용 (사망 시 1회)

# ─── Hook: 적 턴 시작 ───
# 그리스 휴브리스 pending 처리 — strength +2 부여 후 플래그 해제
# 도교 음양 — 공격형(strength +1) ↔ 방어형(block +15) 자동 교대
# 일본 결계 — 매 5턴마다 자기 block +20
static func on_enemy_turn_start(bm: Object, idx: int) -> int:
	# 반환: passive_buff_applied emit 횟수 (caller 가 vfx_impact_resolved await 위해)
	if not _signatures_enabled(bm, idx):
		return 0
	var enemy: Resource = bm._enemies[idx]
	var emitted: int = 0
	# Greek: hubris pending 처리
	if enemy.mythology == "greek" and bm._enemy_status[idx].get("greek_hubris_pending", false):
		var strength_gain: int = bm.gain_authored_enemy_strength(idx, 2, "hubris")
		bm._enemy_status[idx]["greek_hubris_pending"] = false
		if strength_gain > 0:
			bm.passive_buff_applied.emit(idx, "strength", strength_gain)
			emitted += 1
	# Daoist: 음양 자세 교대
	elif enemy.mythology == "daoist":
		var stance: int = bm._enemy_status[idx].get("daoist_stance", 0)
		if stance == 0:
			var strength_gain: int = bm.gain_authored_enemy_strength(idx, 1, "yin_yang")
			if strength_gain > 0:
				bm.passive_buff_applied.emit(idx, "strength", strength_gain)
				emitted += 1
		else:
			var defense_block := CombatScale.amount(15)
			bm._enemy_block[idx] += defense_block
			bm.passive_buff_applied.emit(idx, "block", defense_block)
			emitted += 1
		bm._enemy_status[idx]["daoist_stance"] = 1 - stance
		bm.signature_fired.emit(idx, "yin_yang", "")  # 토스트 (1턴 1회 throttle)
	# Japanese: 결계 매 5턴마다
	elif enemy.mythology == "japanese":
		var turn_count: int = bm._enemy_status[idx].get("japanese_turn_count", 0) + 1
		bm._enemy_status[idx]["japanese_turn_count"] = turn_count
		if turn_count % 5 == 0:
			var ward_block := CombatScale.amount(20)
			bm._enemy_block[idx] += ward_block
			bm.passive_buff_applied.emit(idx, "block", ward_block)
			emitted += 1
			bm.signature_fired.emit(idx, "kekkai", "")  # 토스트용 (5턴마다)
	return emitted

# ─── 헬퍼 ───
static func _signatures_enabled(bm: Object, idx: int) -> bool:
	if bm == null or idx < 0 or idx >= bm._enemies.size():
		return false
	var enemy: Resource = bm._enemies[idx]
	if enemy == null:
		return false
	return enemy.get("signatures_enabled") if enemy.get("signatures_enabled") != null else true
