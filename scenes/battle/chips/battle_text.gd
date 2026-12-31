# scenes/battle/chips/battle_text.gd
# 전투 화면의 번역문을 채우는 함수들. 상태가 없어 모두 static 이다.
extends RefCounted

const SignatureSys := preload("res://autoload/enemy_signature_system.gd")
const CombatScale := preload("res://resources/balance/combat_scale.gd")
# 시너지 설명의 %s 자리에 들어갈 기준 수치 (실제 값은 전투 배율이 정한다)
const _SYNERGY_AMOUNTS := {
	"synergy.yi_cleopatra.desc": 30,
	"synergy.joan_yi.desc": 30,
	"synergy.joan_genghis.desc": 30,
	"synergy.joan_cleopatra.desc": 15,
	"synergy.napoleon_cleopatra.desc": 3,
	"synergy.genghis_cleopatra.desc": 5,
}


## 번역문의 서식 자리를 채운다.
static func trf(key: String, args) -> String:
	var sig := SignatureSys.sig_of(key)
	if sig != "":
		key = SignatureSys.desc_key(sig)
	if key == "synergy.napoleon_yi.desc" and CombatScale.enabled():
		key = "synergy.napoleon_yi.small.desc"
	var s := _tr(key)
	if "%d" in s or "%s" in s or "%f" in s:
		s = s % args
		# 몬스터 장치 문구는 "%d을"처럼 조사를 하나로 적어 둔다. 한국어에서는 채운 숫자에 맞게 고친다 (카드 설명과 같은 규칙).
		if key.begins_with("mech.") and TranslationServer.get_locale().begins_with("ko"):
			s = EffectResource.fix_korean_number_particles(s)
		return s
	return s.replace("%%", "%")


# damage_type 영어 키 → i18n 번역. 미등록 dtype 은 raw 영어 fallback.
static func element_name(dtype: String) -> String:
	var key := "battle.element." + dtype
	var translated := _tr(key)
	return translated if translated != key else dtype


static func status_name(status_type: String) -> String:
	# 상태/키워드 영어 raw → 현지화 명칭. block 은 keyword.block(방어도), 나머지는 status.X.name.
	var key := "keyword.block" if status_type == "block" else "status.%s.name" % status_type
	var t := _tr(key)
	return t if t != key else status_type


# 신화 시그니처 desc 의 %s placeholder 에 들어갈 번역된 키워드 args 배열.
# 값은 enemy_signature_system.gd 가 정한다.
static func signature_args(mythology: String) -> Array:
	return SignatureSys.desc_args(mythology)


# battle.signature.X.desc / synergy.X.desc 키 → placeholder args.
# 시그니처 보스 아이콘 / 활성 시너지 tooltip 에 사용.
static func desc_args(desc_key: String) -> Array:
	if _SYNERGY_AMOUNTS.has(desc_key):
		return [BattleManager.combat_literal(_SYNERGY_AMOUNTS[desc_key])]
	return SignatureSys.desc_args(SignatureSys.sig_of(desc_key))  # 시그니처가 아니면 빈 배열


## 영웅 이름. 이름을 모르면 id 를 그대로 쓴다.
static func hero_name(hero_id: String) -> String:
	var hero: Resource = TeamManager.get_hero(hero_id)
	return hero_id if hero == null or hero.hero_name == "" else _tr(hero.hero_name)


## 적 이름. 적이 없으면 "?"
static func enemy_name(enemy_index: int) -> String:
	var enemy: Resource = BattleManager.get_enemy(enemy_index)
	return "?" if enemy == null or enemy.enemy_name == "" else _tr(enemy.enemy_name)


## 배너 가운데 글 — 지금 누구 차례인지
static func turn_message() -> String:
	var actor_id: String = BattleManager.get_current_actor_id()
	if actor_id.begins_with("hero:"):
		return "%s — %s" % [hero_name(actor_id.substr(5)), _tr("battle.msg_player_turn")]
	var message := _tr("battle.msg_enemy_turn")
	if actor_id.begins_with("enemy:"):
		var index := int(actor_id.substr(6))
		if BattleManager.get_enemy(index) != null:
			return "%s — %s" % [enemy_name(index), message]
	return message


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)
