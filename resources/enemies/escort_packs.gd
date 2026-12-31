# 엘리트·보스의 호위. 조합은 각 act 파일 끝의 escorts() 에 적고, 붙이는 일은 여기서만 한다(게임·도감·측정 도구 공용).
#   {"skoll": {"pack": ["ice_wolf", "ice_wolf"], "mech": {"id": "escort_pack", ...}}}
#   안 적은 값: main_hp·main_atk·escort_scale = 1.0. heal = 호위의 HEAL_ALLY 값을 이 값(옛 단위)으로 바꾼다.
#   mech 는 본체(role: main)와 호위(role: escort)에 따로 복사해 붙인다.
extends RefCounted

const Counters := preload("res://resources/enemies/elite_counters.gd")
const IntentRes := preload("res://resources/intent_resource.gd")

# 살아 있는 영웅 수 → 호위 수의 상한. 인원을 모르면(0) 붙이지 않는다.
const ESCORT_COUNT := {0: 0, 1: 1, 2: 1, 3: 99}


static func spec(act_mod: GDScript, main_name: String) -> Dictionary:
	return act_mod.escorts().get(main_name, {}) if act_mod.has_method("escorts") else {}


# 호위를 만들어 돌려주고, 하나라도 있으면 본체를 보정한다. 막 배율을 곱하기 전, 인원 보정(fit_party)을 한 뒤에 부른다.
static func build(
		act_mod: GDScript,
		normals_mod: GDScript,
		main_name: String,
		main: Resource,
		living: int,
		scene: PackedScene = null
) -> Array:
	var s := spec(act_mod, main_name)
	var pack: Array = s.get("pack", [])
	var count: int = mini(pack.size(), ESCORT_COUNT.get(living, 0))
	if count == 0:
		return []
	var party: float = Counters.PARTY_SCALE.get(living, 1.0)
	var out: Array = []
	for i in range(count):
		var escort: Resource = normals_mod.call(pack[i], scene)
		_scale(
				escort,
				party * float(s.get("escort_scale", 1.0)),
				party * float(s.get("escort_scale", 1.0))
		)
		if party != 1.0:
			escort.set_meta("party_scale", party)
		if s.has("heal"):
			for intent: Resource in escort.intent_pattern:
				if intent.action_type == IntentRes.ActionType.HEAL_ALLY:
					intent.value = int(s["heal"])
		_attach(escort, main, s, "escort")
		out.append(escort)
	var main_hp: float = s.get("main_hp", 1.0)
	_scale(main, main_hp, s.get("main_atk", 1.0))
	if main.has_meta("hp_mul"):
		main.set_meta("hp_mul", float(main.get_meta("hp_mul")) * main_hp)
	_attach(main, main, s, "main")
	return out


# 도감용: 호위 없이 본체에만 장치 설명을 붙인다. 호위가 없는 적은 그대로다.
static func decorate(act_mod: GDScript, method: String, enemy: Resource) -> void:
	_attach(enemy, enemy, spec(act_mod, method), "main")


static func _attach(enemy: Resource, main: Resource, s: Dictionary, role: String) -> void:
	if s.has("mech"):
		var item: Dictionary = s["mech"].duplicate(true)
		item.merge(
				{
					"role": role,
					"main_name": main.enemy_name,
					"escort_name": "enemy.%s.%s" % [main.mythology, s["pack"][0]],
				}
		)
		enemy.mechanics.append(item)


static func _scale(enemy: Resource, hp: float, attack: float) -> void:
	if hp != 1.0:
		enemy.max_hp = maxi(1, roundi(enemy.max_hp * hp))
	if attack != 1.0:
		Counters._scale_attacks(enemy, attack)


# ─── escort_* 장치가 같이 쓰는 도우미 ───

# 살아 있는 다른 적 가운데 이름이 같은 것의 번호.
static func living(bm: Object, me: int, enemy_name: String) -> Array:
	return range(bm.get_enemy_count()).filter(func(i: int) -> bool:
		return i != me and bm.is_enemy_alive(i) and bm.get_enemy(i).enemy_name == enemy_name)


# 호위가 모시는 본체의 번호. 쓰러졌으면 -1.
static func main_of(bm: Object, me: int, params: Dictionary) -> int:
	var found := living(bm, me, params.main_name)
	return -1 if found.is_empty() else found[0]


static func shown(name_key: String) -> String:
	return str(TranslationServer.translate(name_key))


# InteractionSys.heal_ally 는 회복 뒤 체력을 피해 숫자처럼 띄우므로(enemy_damaged 신호) 여기서 직접 채운다.
static func heal(bm: Object, idx: int, amount: int) -> void:
	bm._enemy_hp[idx] = mini(bm._enemy_hp[idx] + amount, bm.get_enemy(idx).max_hp)
	bm.mech_notify("enemy_%d" % idx)
