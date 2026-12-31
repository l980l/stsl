extends RefCounted
# B1 불교 인과응보 — 쓰러질 때, 피해를 준 영웅마다 그 영웅이 준 피해의 일부를 돌려준다.
# 주인 없는 피해와 죽은 영웅의 몫은 버린다. 영웅 체력은 1 아래로 내려가지 않는다(사용자 결정 2026-10-31: 이긴 전투를 뒤집지 않는다).
const EnemyRes := preload("res://resources/enemy_resource.gd")
const ID := "sig_buddhist"
# pct_reflect = 영웅이 준 피해 가운데 돌려받는 비율.
const DEFAULTS := {
	EnemyRes.Grade.NORMAL: {"pct_reflect": 25},
	EnemyRes.Grade.ELITE: {"pct_reflect": 25},
	EnemyRes.Grade.BOSS: {"pct_reflect": 25},
}


# 영웅 칩의 숫자가 바뀐다.
static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	if ev["target"] == me and ev["source_hero"] != "":
		bm.mech_notify(ev["source_hero"])


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	if ev["dead"] != me or bm.team_mgr == null:
		return
	var fired := false
	for hero: Resource in bm.team_mgr.get_living_heroes():
		var debt := _debt(bm, me, hero.hero_id)
		if debt > 0:
			fired = true
			bm._deal_damage_to_hero(hero.hero_id, debt, "", false, -1, {}, true)
			bm.mech_notify(hero.hero_id)
	if fired:
		bm.signature_fired.emit(me, "karma", "")


# 영웅마다 칩 하나: 살아 있는 불교 적 가운데 번호가 가장 작은 적이 모두의 몫을 더해 답한다.
static func hero_readouts(bm: Object, me: int, hero_id: String) -> Array:
	if bm.team_mgr == null or not bm.team_mgr.is_alive(hero_id):
		return []
	var sum := 0
	for i in range(bm._enemies.size()):
		if bm.is_enemy_alive(i) and bm.mech_has(i, ID):
			if i < me:
				return []
			sum += _debt(bm, i, hero_id)
	if sum <= 0:
		return []
	return [{"icon": "signature:karma", "text": str(sum), "tip_key": "mech.sig_buddhist.tip",
		"tip_args": [sum, _p(bm, me, "pct_reflect")], "color": Color(1.0, 0.85, 0.3)}]


static func describe(enemy: Resource, params: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.sig_buddhist.name",
		"desc_key": "mech.sig_buddhist.desc",
		"desc_args": [_value(enemy, params, "pct_reflect")],
	}


# 이 적이 쓰러지면 그 영웅이 돌려받을 피해. 난이도 배율(hp_mul)로 늘어난 체력만큼은 커지지 않는다.
static func _debt(bm: Object, me: int, hero_id: String) -> int:
	var dealt: int = bm.mech_damage_total(me).get(hero_id, 0)
	return int(
			dealt * _p(bm, me, "pct_reflect") / 100.0 / float(
					bm._enemies[me].get_meta("hp_mul", 1.0)
			)
	)


static func _p(bm: Object, me: int, key: String) -> int:
	return _value(bm._enemies[me], bm.mech_params(me, ID), key)


# 명시 매개변수가 먼저, 없으면 등급별 기본값.
static func _value(enemy: Resource, params: Dictionary, key: String) -> int:
	return int(params.get(key, DEFAULTS[enemy.grade][key]))
