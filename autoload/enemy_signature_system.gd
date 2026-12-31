# autoload/enemy_signature_system.gd
# 신화 시그니처 가운데 이집트 저주·북유럽 라그나로크의 규칙과, 여섯 신화 모두의 설명 문구.
# 그리스·도교·일본·불교의 규칙은 resources/enemies/mechanics/sig_<신화>.gd 장치에 있다.
# signatures_enabled=false 인 적은 모든 시그니처 미발동 (#1~3 인카운터 단순 적).
# BattleManager 인스턴스를 첫 인자로 받는 static 메서드 모음.
class_name EnemySignatureSystem
extends RefCounted

const CombatScale = preload("res://resources/balance/combat_scale.gd")
const EnemyRes = preload("res://resources/enemy_resource.gd")
const SigGreek = preload("res://resources/enemies/mechanics/sig_greek.gd")
const SigDaoist = preload("res://resources/enemies/mechanics/sig_daoist.gd")
const SigJapanese = preload("res://resources/enemies/mechanics/sig_japanese.gd")
const SigBuddhist = preload("res://resources/enemies/mechanics/sig_buddhist.gd")

# ─── 화면 문구 ───
# sig 는 신화 이름("greek" — signature.<신화>.desc) 또는 시그니처 이름("hubris" — battle.signature.<이름>.desc).
const MYTHOLOGIES := ["greek", "norse", "egyptian", "buddhist", "daoist", "japanese"]


static func desc_key(sig: String) -> String:
	return ("signature.%s.desc" if sig in MYTHOLOGIES else "battle.signature.%s.desc") % sig


# desc_key 의 반대: 설명 번역 키 → sig. 시그니처 설명이 아니면 "".
static func sig_of(key: String) -> String:
	for prefix: String in ["battle.signature.", "signature."]:
		if key.begins_with(prefix) and key.ends_with(".desc"):
			return key.trim_prefix(prefix).trim_suffix(".desc")
	return ""


# 설명 문구의 서식 자리에 순서대로 들어갈 값. 장치로 옮긴 넷은 장치 파일의 등급별 기본값을 읽는다.
static func desc_args(sig: String) -> Array:
	match sig:
		"greek", "hubris":
			var normal: Dictionary = SigGreek.DEFAULTS[EnemyRes.Grade.NORMAL]
			return [CombatScale.amount(
					normal["amt_threshold"]
			), _word("status.strength.name"), CombatScale.amount(normal["amt_strength"]),
				CombatScale.amount(SigGreek.DEFAULTS[EnemyRes.Grade.ELITE]["amt_strength"]),
				normal["n_max"]]
		"norse", "ragnarok":
			return [_word("status.strength.name")]
		"egyptian":
			return [_word("keyword.attack"), _word("status.vulnerable.name")]
		"egyptian_curse":
			return [_word("status.vulnerable.name")]
		"daoist", "yin_yang":
			var normal: Dictionary = SigDaoist.DEFAULTS[EnemyRes.Grade.NORMAL]
			return [
				normal["pct_yang_out"],
				SigDaoist.DEFAULTS[EnemyRes.Grade.ELITE]["pct_yang_out"],
				normal["pct_yin_in"],
			]
		"japanese", "kekkai":
			return [SigJapanese.DEFAULTS[EnemyRes.Grade.NORMAL]["n_regen"]]
		"buddhist", "karma":
			return [SigBuddhist.DEFAULTS[EnemyRes.Grade.NORMAL]["pct_reflect"]]
	return []


static func _word(key: String) -> String:
	return str(TranslationServer.translate(key))


# ─── Hook: 적이 데미지 받음 ───
# 북유럽 라그나로크 — HP 30% 미만 도달 → 모든 적 strength +1 (전투당 1회)
static func on_enemy_damaged(bm: Object, idx: int, _amount: int) -> void:
	if not _signatures_enabled(bm, idx):
		return
	var enemy: Resource = bm._enemies[idx]
	match enemy.mythology:
		"norse":
			if (
					not bm._enemy_status[idx].get("norse_ragnarok_fired", false)
					and bm._enemy_alive[idx]
			):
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
		# 토스트 (battle_scene 에서 1턴 1회 throttle), VFX 는 피격 타겟에
		bm.signature_fired.emit(idx, "egyptian_curse", target_hero_id)


# ─── Hook: 적 사망·적 턴 시작 ───
# 전투 관리자가 부르는 자리. 여기 있던 규칙은 모두 장치로 옮겨 지금은 하는 일이 없다.
static func on_enemy_death(_bm: Object, _idx: int) -> void:
	return


# 반환: passive_buff_applied emit 횟수 (caller 가 vfx_impact_resolved await 위해)
static func on_enemy_turn_start(_bm: Object, _idx: int) -> int:
	return 0


# ─── 헬퍼 ───
static func _signatures_enabled(bm: Object, idx: int) -> bool:
	if bm == null or idx < 0 or idx >= bm._enemies.size():
		return false
	var enemy: Resource = bm._enemies[idx]
	if enemy == null:
		return false
	return enemy.get("signatures_enabled") if enemy.get("signatures_enabled") != null else true
