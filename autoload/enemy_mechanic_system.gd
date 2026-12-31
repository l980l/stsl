# autoload/enemy_mechanic_system.gd
# 몬스터 장치 디스패처. 장치 하나 = resources/enemies/mechanics/<id>.gd (정적 함수만).
# BattleManager 인스턴스를 첫 인자로 받는 static 메서드 모음. 전투 상태는 BattleManager 의 _mech* 에 있다.
# 훅 이름·인자·부르는 때는 resources/enemies/mechanics/README.md 참고.
class_name EnemyMechanics
extends RefCounted

const IntentRes = preload("res://resources/intent_resource.gd")
const DIR := "res://resources/enemies/mechanics/"
const INTENT_PREFIX := "mech:"

# 전투마다 한 번, 적과 무관하게 도는 장치 (me = -1).
const GLOBAL_IDS: Array[String] = ["hero_weakness", "shared_mark"]
# 신화 시그니처 → 장치 id. signatures_enabled 인 적에게만 붙는다.
const SIGNATURE_IDS := {
	"greek": "sig_greek", "daoist": "sig_daoist", "japanese": "sig_japanese",
	"buddhist": "sig_buddhist",
}
const HOOKS: Array[StringName] = [
	&"on_attach", &"enemy_turn_start", &"before_intent", &"special", &"enemy_outgoing",
	&"enemy_incoming",
	&"enemy_damaged", &"enemy_lethal", &"enemy_death", &"enemy_turn_end", &"hero_incoming",
	&"hero_damaged",
	&"card_played", &"cards_stolen", &"hero_turn_start", &"hero_turn_end", &"battle_end",
	&"readouts", &"hero_readouts", &"intent_info", &"describe",
]

static var _scripts: Dictionary = {}  # id → GDScript, 파일이 없으면 null
static var _hooks: Dictionary = {}  # id → {훅 이름: true}
static var _flags: Dictionary = {}  # GDScript → 그 파일의 const FLAGS (없으면 [])

# ─── 장치 파일 찾기 ───

# id 의 장치 파일. 없으면 null — 아직 만들지 않은 장치는 조용히 건너뛴다.
# id 가 res:// 로 시작하면 그 경로를 그대로 쓴다(테스트용).
static func script_for(id: String) -> GDScript:
	if not _scripts.has(id):
		var path: String = id if id.begins_with("res://") else DIR + id + ".gd"
		var script: GDScript = load(path) as GDScript if ResourceLoader.exists(path) else null
		var hooks: Dictionary = {}
		if script != null:
			for hook in HOOKS:
				if script.has_method(hook):
					hooks[hook] = true
		_scripts[id] = script
		_hooks[id] = hooks
	return _scripts[id]


static func hooks_of(id: String) -> Dictionary:
	script_for(id)
	return _hooks[id]


# 이 전투에 깃발을 든 장치가 있는가: 전역 + 살아 있는 적의 장치 파일에 적힌 const FLAGS := ["no_mark_crit", ...].
# 파일을 읽는 것만 기억하고 누가 살아 있는지는 매번 본다 — 사망·퇴장·소환·새 전투에 저절로 맞는다.
static func has_flag(bm: Object, flag: String) -> bool:
	for id: String in bm._mech_global:
		if flag in _flags_of(id):
			return true
	for me in range(bm._mech.size()):
		if bm.is_enemy_alive(me):
			for id: String in bm._mech[me]["ids"]:
				if flag in _flags_of(id):
					return true
	return false


static func _flags_of(id: String) -> Array:
	var script := script_for(id)
	if script == null:
		return []
	if not _flags.has(script):
		_flags[script] = script.get_script_constant_map().get("FLAGS", [])
	return _flags[script]


static func global_ids() -> Array:
	return GLOBAL_IDS.filter(func(id: String) -> bool: return script_for(id) != null)


# ─── 적이 갖는 장치 ───

# 적 하나의 장치 목록 [{"id": ..., 매개변수...}]. 암시 → 명시 순서, 같은 id 는 명시가 덮고 "off": true 는 뺀다.
static func ids_for(enemy: Resource) -> Array:
	if enemy == null:
		return []
	var explicit: Dictionary = {}
	var listed: Variant = enemy.get("mechanics")
	if listed is Array:
		for item: Variant in listed:
			if item is Dictionary and str(item.get("id", "")) != "":
				explicit[str(item["id"])] = item
	var out: Array = []
	for id: String in _implied_ids(enemy):
		if not explicit.has(id):
			out.append({"id": id})
	for id: String in explicit:
		if not bool(explicit[id].get("off", false)) and script_for(id) != null:
			out.append(explicit[id].duplicate(true))
	return out


# BattleManager._mech 의 한 칸.
static func entry_for(enemy: Resource) -> Dictionary:
	var entry := {"ids": [], "p": {}, "s": {}}
	for item: Dictionary in ids_for(enemy):
		entry["ids"].append(item["id"])
		entry["p"][item["id"]] = item
	return entry


# 적 데이터만 보고 저절로 붙는 장치. 파일이 아직 없는 장치는 조건을 따져 보지도 않는다.
static func _implied_ids(enemy: Resource) -> Array:
	var out: Array = []
	if script_for("charge_break") != null and _has_intent(enemy, _is_charge):
		out.append("charge_break")
	if script_for("card_thief") != null and _has_intent(enemy, _is_theft):
		out.append("card_thief")
	if script_for("stance_readout") != null and not _array_of(enemy, "turn_modes").is_empty():
		out.append("stance_readout")
	if (
			script_for("time_limit_readout") != null
			and int(_value_of(enemy, "time_limit_turns", 0)) > 0
	):
		out.append("time_limit_readout")
	var sig: String = SIGNATURE_IDS.get(str(_value_of(enemy, "mythology", "")), "")
	if sig != "" and bool(_value_of(enemy, "signatures_enabled", true)) and script_for(sig) != null:
		out.append(sig)
	return out


static func _value_of(enemy: Resource, key: String, fallback: Variant) -> Variant:
	var value: Variant = enemy.get(key)
	return fallback if value == null else value


static func _array_of(enemy: Resource, key: String) -> Array:
	return _value_of(enemy, key, [])


static func _is_charge(intent: Resource) -> bool:
	return intent.action_type == IntentRes.ActionType.CHARGE_UP


static func _is_theft(intent: Resource) -> bool:
	return (
			intent.action_type == IntentRes.ActionType.SPECIAL
			and intent.status_type in ["", "weak", "remove_card"]
	)


# 기본·페이즈 패턴, 충전 뒤 행동, 단말마, 카드 카운터 행동을 모두 훑는다.
static func _has_intent(enemy: Resource, test: Callable) -> bool:
	var pending: Array = _array_of(enemy, "intent_pattern").duplicate()
	for pattern: Variant in _array_of(enemy, "phase_patterns"):
		if pattern is Array:
			pending.append_array(pattern)
	pending.append(enemy.get("death_trigger"))
	pending.append(_value_of(enemy, "card_count_trigger", {}).get("intent"))
	var seen: Dictionary = {}
	while not pending.is_empty():
		var intent: Resource = pending.pop_back()
		if intent == null or seen.has(intent):
			continue
		seen[intent] = true
		if test.call(intent):
			return true
		pending.append_array(intent.payoff_intents)
	return false


# ─── 훅 부르기 ───

# 주인 적의 장치에게만. 장치가 true 를 돌려주면 거기서 멈추고 true (before_intent·enemy_lethal 용).
static func fire_owner(bm: Object, hook: StringName, me: int, ev: Dictionary) -> bool:
	if me < 0 or me >= bm._mech.size():
		return false
	for id: String in bm._mech[me]["ids"]:
		if hooks_of(id).has(hook):
			var answer: Variant = script_for(id).call(hook, bm, me, ev)
			if answer is bool and answer:
				return true
	return false


static func fire_global(bm: Object, hook: StringName, ev: Dictionary) -> void:
	for id: String in bm._mech_global:
		if hooks_of(id).has(hook):
			script_for(id).call(hook, bm, -1, ev)


# 전역 → 살아 있는 적(번호 순서). dead 는 죽었어도 부를 적, with_dead 는 죽은 적까지 전부.
static func fire_all(
		bm: Object, hook: StringName, ev: Dictionary, dead: int = -1, with_dead: bool = false
) -> void:
	fire_global(bm, hook, ev)
	for me in range(bm._mech.size()):
		if with_dead or me == dead or bm.is_enemy_alive(me):
			for id: String in bm._mech[me]["ids"]:
				if hooks_of(id).has(hook):
					script_for(id).call(hook, bm, me, ev)


# "mech:<id>" 또는 "mech:<id>:<arg>" → {"id", "arg"}. 장치 행동이 아니면 빈 Dictionary.
static func parse_intent(intent: Resource) -> Dictionary:
	if (
			intent == null
			or intent.action_type != IntentRes.ActionType.SPECIAL
			or not intent.status_type.begins_with(INTENT_PREFIX)
	):
		return {}
	var body: String = intent.status_type.trim_prefix(INTENT_PREFIX)
	var cut: int = body.find(":", 6 if body.begins_with("res://") else 0)
	return (
			{"id": body, "arg": ""}
			if cut < 0
			else {"id": body.left(cut), "arg": body.substr(cut + 1)}
	)


# 새 행동 실행. 그 id 의 장치 파일만 부른다(적에게 붙어 있지 않아도 된다). 장치가 없으면 false.
static func fire_special(bm: Object, me: int, intent: Resource) -> bool:
	var parsed := parse_intent(intent)
	if parsed.is_empty() or not hooks_of(parsed["id"]).has(&"special"):
		return false
	script_for(parsed["id"]).call(&"special", bm, me, {"intent": intent, "arg": parsed["arg"]})
	return true


# ─── 화면이 읽는 값 ───

static func enemy_readouts(bm: Object, me: int) -> Array:
	var out: Array = []
	for id: String in bm._mech[me]["ids"]:
		if hooks_of(id).has(&"readouts"):
			out.append_array(script_for(id).call(&"readouts", bm, me))
	return out


static func hero_readouts(bm: Object, hero_id: String) -> Array:
	var out: Array = []
	for id: String in bm._mech_global:
		if hooks_of(id).has(&"hero_readouts"):
			out.append_array(script_for(id).call(&"hero_readouts", bm, -1, hero_id))
	for me in range(bm._mech.size()):
		if bm.is_enemy_alive(me):
			for id: String in bm._mech[me]["ids"]:
				if hooks_of(id).has(&"hero_readouts"):
					out.append_array(script_for(id).call(&"hero_readouts", bm, me, hero_id))
	return out


# 의도 표시. 가리는 답(hidden)이 가장 먼저이고, 그다음은 그 행동의 장치 → 전역 → 적 번호 순서의 첫 답.
static func intent_info(bm: Object, index: int, intent: Resource) -> Dictionary:
	var ev := {"index": index, "intent": intent}
	var first: Dictionary = {}
	var asked: Array = []  # [장치 id, me]
	var own: String = parse_intent(intent).get("id", "")
	if own != "":
		asked.append([own, index])
	for id: String in bm._mech_global:
		asked.append([id, -1])
	for me in range(bm._mech.size()):
		if bm.is_enemy_alive(me):
			for id: String in bm._mech[me]["ids"]:
				if id != own or me != index:
					asked.append([id, me])
	for pair: Array in asked:
		if not hooks_of(pair[0]).has(&"intent_info"):
			continue
		var info: Dictionary = script_for(pair[0]).call(&"intent_info", bm, pair[1], ev)
		if bool(info.get("hidden", false)):
			return info
		if first.is_empty():
			first = info
	return first


# 도감·카탈로그용(전투 밖): 이 적이 가진 장치들의 설명 [{"id", "name_key", "desc_key", "desc_args"}].
static func describe(enemy: Resource) -> Array:
	var out: Array = []
	for item: Dictionary in ids_for(enemy):
		var id: String = item["id"]
		if hooks_of(id).has(&"describe"):
			var text: Dictionary = script_for(id).call(&"describe", enemy, item)
			if not text.is_empty():
				out.append({"id": id}.merged(text))
	return out
