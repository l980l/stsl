extends SceneTree

# 몬스터 전체의 수치와 행동 순서를 지금 전투에서 쓰는 작은 수로 한 줄씩 적는다. 읽기 전용.
# 몬스터를 고치기 전과 후에 한 번씩 떠서 diff 로 무엇이 달라졌는지 본다.
#   MON_DUMP_OUT=/절대/경로.txt bash tools/run_live_balance_checks.sh run_monster_dump
# MON_DUMP_OUT 을 비우면 화면(검사 로그)에 출력한다. 막 보정은 넣지 않은 수치다.
const IntentRes = preload("res://resources/intent_resource.gd")
const ESN = preload("res://resources/balance/enemy_small_numbers.gd")
const GameManagerScript = preload("res://autoload/game_manager.gd")
const EnemyFactory := preload("res://autoload/run/enemy_factory.gd")
const T := ["최저체력", "마지막공격자", "무작위", "전체"]
var lines: Array = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TranslationServer.set_locale("ko")
	var count := 0
	var gm: Variant = GameManagerScript.new()
	var registry: Dictionary = EnemyFactory.MYTHOLOGIES
	gm.free()
	for myth in registry:
		var nf: GDScript = registry[myth]["normals"]
		lines.append("\n################ %s ################" % myth)
		var encs: Array = nf.encounters()
		lines.append("## 일반 조우 (난이도 순)")
		for i in range(encs.size()):
			var names: Array = []
			for m in encs[i]:
				names.append("%s(%s)" % [TranslationServer.translate("enemy.%s.%s" % [myth, m]), m])
			lines.append("  #%d: %s" % [i + 1, " + ".join(names)])
		var seen := {}
		lines.append("## 일반 적")
		for grp in encs:
			for m in grp:
				if seen.has(m):
					continue
				seen[m] = true
				_enemy(nf, m, "일반")
				count += 1
		for a in range(registry[myth]["acts"].size()):
			var act: int = a + 1
			var af: GDScript = registry[myth]["acts"][a]
			if af == null:
				continue
			lines.append("## %d막 엘리트" % act)
			for entry in af.elites():
				count += _pack(af, nf, entry, "%d막 엘리트" % act)
			lines.append("## %d막 보스" % act)
			count += _pack(af, nf, af.boss(), "%d막 보스" % act)
	var out_path := OS.get_environment("MON_DUMP_OUT")
	if out_path == "":
		for line in lines:
			print(line)
	else:
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f == null:
			push_error("MON_DUMP_OUT 에 쓸 수 없음: " + out_path)
			quit(1)
			return
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("DUMPED %d monsters, %d lines" % [count, lines.size()])
	quit(0)


# elites()·boss() 의 한 항목은 이름 하나이거나, 호위가 붙으면 [주인공, 호위, ...] 배열이다.
func _pack(act_file: GDScript, normals: GDScript, entry: Variant, where: String) -> int:
	var names: Array = entry if entry is Array else [entry]
	if names.size() > 1:
		lines.append("  조우: " + " + ".join(names))
	for m in names:
		_enemy(act_file if act_file.has_method(m) else normals, m, where)
	return names.size()


func _enemy(file: GDScript, method: String, where: String) -> void:
	var raw: Resource = file.call(method, null)
	if raw == null:
		lines.append("!! %s 없음" % method)
		return
	var e: Resource = ESN.convert(raw)
	var head := "== %s [%s] %s | HP %d" % [
		TranslationServer.translate(e.enemy_name),
		method,
		where,
		e.max_hp,
	]
	if e.speed != 0:
		head += " | 속도 %d" % e.speed
	if not e.signatures_enabled:
		head += " | 시그니처 꺼짐"
	if e.charm_resistance != 0:
		head += " | 매혹저항 %d" % e.charm_resistance
	lines.append(head)
	if e.phase_patterns.is_empty():
		lines.append("   패턴: " + _pattern(e.intent_pattern))
	else:
		for p in range(e.phase_patterns.size()):
			var label := "   페이즈%d" % p
			if p > 0 and p - 1 < e.phase_thresholds.size():
				label += "(체력≤%d%%)" % int(round(float(e.phase_thresholds[p - 1]) * 100.0))
			lines.append(label + ": " + _pattern(e.phase_patterns[p]))
	if not e.phase_thresholds.is_empty() and e.phase_patterns.is_empty():
		lines.append("   체력 문턱: %s" % str(e.phase_thresholds))
	if not e.phase_heal_ratios.is_empty():
		lines.append("   페이즈 전환 회복: %s" % str(e.phase_heal_ratios))
	if not e.phase_buffs.is_empty():
		lines.append("   페이즈 버프(문턱 %s): %s" % [str(e.phase_thresholds), str(e.phase_buffs)])
	if not e.card_count_trigger.is_empty():
		var t: Dictionary = e.card_count_trigger
		lines.append(
				"   카드 카운터: 종류%d %d장마다 → %s (반복 %s)" % [
					int(t.get("card_type", -1)),
					int(t.get("threshold", 0)),
					_intent(t.get("intent")),
					str(t.get("repeat", false)),
				]
		)
	if e.death_trigger != null:
		lines.append("   죽을 때: " + _intent(e.death_trigger))
	if not e.turn_modes.is_empty():
		lines.append("   모드 순환: %s" % str(e.turn_modes))
	if not e.counter_window_intent.is_empty():
		lines.append("   충전 반격 창: %s" % str(e.counter_window_intent))
	if not e.dynamic_affinity_pool.is_empty():
		lines.append("   속성 풀: %s" % str(e.dynamic_affinity_pool))
	if e.time_limit_turns > 0:
		lines.append("   시간 제한: %d턴 뒤 매 턴 힘 +" % e.time_limit_turns)
	if not e.dynamic_resistance_pool.is_empty():
		lines.append("   바뀌는 약점 풀: %s" % str(e.dynamic_resistance_pool))
	var metas: Array = []
	for k in e.get_meta_list():
		metas.append("%s=%s" % [k, str(e.get_meta(k))])
	if not metas.is_empty():
		lines.append("   meta: " + ", ".join(metas))


func _pattern(arr: Array) -> String:
	var out: Array = []
	for it in arr:
		out.append(_intent(it))
	return " → ".join(out)


func _intent(it: Resource) -> String:
	if it == null:
		return "(없음)"
	var tg: String = T[it.target]
	var s := ""
	match it.action_type:
		IntentRes.ActionType.ATTACK:
			s = "공격%d(%s)" % [it.value, tg]
		IntentRes.ActionType.BUFF:
			s = "자기+%s%d" % [it.status_type, it.value]
		IntentRes.ActionType.DEBUFF:
			s = "디버프 %s%d(%s)" % [it.status_type, it.value, tg]
		IntentRes.ActionType.SPECIAL:
			s = "특수:%s%d" % [
				it.status_type
						if it.status_type != "" and it.status_type != "weak"
						else "remove_card",
				it.value,
			]
		IntentRes.ActionType.PREPARE:
			s = "준비"
		IntentRes.ActionType.HEAL_ALLY:
			s = "동료회복%d(%s)" % [it.value, tg]
		IntentRes.ActionType.BUFF_ALLY:
			s = "동료+%s%d(%s)" % [it.status_type, it.value, tg]
		IntentRes.ActionType.COUNTER_PREPARE:
			s = "되갚기준비%d%%" % it.value
		IntentRes.ActionType.MARK_TARGET:
			s = "마킹(%s)" % tg
		IntentRes.ActionType.SACRIFICE:
			s = "자해(체력-%d)+힘%d" % [it.small_sacrifice_hp_cost, it.value]
		IntentRes.ActionType.WARD:
			s = "무적%d턴" % it.value
		IntentRes.ActionType.SUMMON:
			s = "소환:%s×%d" % [it.status_type, maxi(1, it.value)]
		IntentRes.ActionType.MIMIC:
			s = "모방%d%%(%s)" % [it.value, tg]
		IntentRes.ActionType.CHARGE_UP:
			s = "충전%d턴⇒[%s]" % [it.charge_turns, _pattern(it.payoff_intents)]
		IntentRes.ActionType.DISPEL:
			s = "해제:%s%d(%s)" % [
				it.status_type if it.status_type != "" else "strength+block",
				it.value,
				tg,
			]
		IntentRes.ActionType.FORM_SWITCH:
			s = "폼전환"
		IntentRes.ActionType.CHANGE_AFFINITY:
			s = "속성변경"
		IntentRes.ActionType.INFLICT_WEAKNESS:
			s = "약점부여:%s%d(%s)" % [it.status_type, it.value, tg]
		_:
			s = "?%d" % it.action_type
	if it.duration > 0:
		s += "{%d턴}" % it.duration
	if it.condition != "":
		s += "<%s>" % it.condition
	return s
