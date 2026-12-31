extends "res://tests/run_synergy_policy_balance.gd"

# 몬스터 난이도 재기. 일반 조우·엘리트·보스를 같은 덱·같은 시드로 돌려 한 줄에 한 전투씩 JSONL 로 적는다.
# 직접 실행하지 말고 tools/run_monster_difficulty.sh 로 돌린다(격리된 임시 프로젝트, 동시 실행, 집계).
#
# 측정 조건 (바꾸면 지난 결과와 비교할 수 없다)
#   - 3인 파티: 덱 주인 + 나폴레옹·이순신·클레오파트라 중 앞에서부터 두 명. 각자 체력 100, 합 300.
#   - 덱 주인은 시작 덱 10장 + 보상 6장(tests/archetype_balance_decks.gd 의 고정 16장), 동료는 시작 덱 10장.
#   - 유물 없음. 막 보정(EnemyFactory.scale_for_act 의 체력·공격 배율) 없음. 치명타 꺼짐.
#   - 카드는 봇(tools/synergy_decision_policy.gd)이 고른다. 강화 전(grade 0)과 강화 후(grade 1)를 각각 돌린다.
#   - 영웅 입력 턴 120번에서 끊는다(outcome = capped).
#   - 전투 규칙과 작은 수 변환은 실제 BattleManager·EnemySmallNumbers 를 그대로 쓴다.
#
# 환경 변수 (목록은 쉼표로 구분, 비우면 전부)
#   MON_OUT    결과 파일(필수). 같은 이름의 .names.json 에 화면용 한국어 이름을 함께 적는다.
#   MON_DECKS  덱 id     MON_SHARD  "i/n" - 고른 덱을 n묶음으로 나눈 것 중 i번째(0부터)
#   MON_SEEDS  시드 (기본 101,202)     MON_HP  시작 체력% (기본 100)
#   MON_KINDS  normal,variant,elite,boss   MON_MYTHS  신화
#   MON_ONLY   조우 id(greek.b1.hydra) 또는 신화.몬스터(greek.snake - 그 몬스터가 나오는 조우 전부)
#   MON_LIST=1 전투 없이 조우 목록만 출력
#   MON_DIFFICULTY=0~3  게임의 난이도 단계로 적 체력·공격을 올린다(기본 0 = 그대로)
#   MON_NO_ESCORT=1  엘리트·보스를 호위 없이 잰다(기본은 게임처럼 3인 기준 호위가 붙는다. id 는 같다)
const GameManagerScript = preload("res://autoload/game_manager.gd")
const EscortPacks = preload("res://resources/enemies/escort_packs.gd")
const EnemyFactory := preload("res://autoload/run/enemy_factory.gd")
const KINDS := ["normal", "variant", "elite", "boss"]

var _packages := {}
var _table_errors: Array = []


# 조우 목록은 게임이 전투를 만들 때 보는 등록부에서 가져온다. 신화나 조우를 추가하면 저절로 포함된다.
func _table() -> Array:
	var gm: Variant = GameManagerScript.new()
	var registry: Dictionary = EnemyFactory.MYTHOLOGIES
	gm.free()
	var out: Array = []
	for myth in registry:
		var normals: GDScript = registry[myth]["normals"]
		var encounters: Array = normals.encounters()
		for i in range(encounters.size()):
			out.append(
					_entry(
							"%s.n%02d" % [myth, i + 1],
							myth,
							"normal",
							i + 1,
							encounters[i],
							[normals]
					)
			)
		for variant: Dictionary in normals.encounter_variants():
			out.append(
					_entry(
							"%s.v%02d" % [myth, variant["stage"]],
							myth,
							"variant",
							variant["stage"],
							variant["pack"],
							[normals]
					)
			)
		var acts: Array = registry[myth]["acts"]
		for a in range(acts.size()):
			var act_file: GDScript = acts[a]
			if act_file == null:
				continue
			for elite in act_file.elites():
				out.append(
						_escorted(
								_entry(
										"%s.e%d.%s" % [myth, a + 1, elite],
										myth,
										"elite",
										a + 1,
										[elite],
										[act_file]
								),
								act_file,
								normals
						)
				)
			var boss: String = act_file.boss()
			out.append(
					_escorted(
							_entry(
									"%s.b%d.%s" % [myth, a + 1, boss],
									myth,
									"boss",
									a + 1,
									[boss],
									[act_file]
							),
							act_file,
							normals
					)
			)
	return out


# 게임과 같은 방법으로 3인 기준 호위를 붙인다. 본체는 0번 그대로다.
func _escorted(enc: Dictionary, act_file: GDScript, normals: GDScript) -> Dictionary:
	if OS.get_environment("MON_NO_ESCORT") == "1" or enc.members.is_empty():
		return enc
	var main_name: String = enc.names[0]
	var escorts: Array = EscortPacks.build(act_file, normals, main_name, enc.members[0], 3)
	if escorts.is_empty():
		return enc
	enc.members.append_array(escorts)
	enc.names = [main_name] + EscortPacks.spec(act_file, main_name)["pack"]
	enc.label = "+".join(enc.names)
	enc.shown = " + ".join(
			enc.members.map(
					func(enemy: Resource) -> String: return str(
							TranslationServer.translate(enemy.enemy_name)
					)
			)
	)
	return enc


func _entry(
		id: String, myth: String, kind: String, step: int, names: Array, files: Array
) -> Dictionary:
	var members: Array = []
	var shown: Array = []
	for member in names:
		var enemy: Resource = null
		for file in files:
			if file.has_method(member):
				enemy = file.call(member, null)
				break
		if enemy == null:
			_table_errors.append("몬스터를 만들 수 없음: %s 의 %s" % [id, member])
			continue
		members.append(enemy)
		shown.append(str(TranslationServer.translate(enemy.enemy_name)))
	return {
		"id": id,
		"myth": myth,
		"kind": kind,
		"step": step,
		"label": "+".join(names),
		"names": names,
		"shown": " + ".join(shown),
		"members": members,
	}


func _env_list(key: String) -> PackedStringArray:
	return OS.get_environment(key).split(",", false)


func _env_ints(key: String, fallback: Array) -> Array:
	var out: Array = []
	for raw in _env_list(key):
		out.append(int(raw))
	return out if not out.is_empty() else fallback


func _matches(enc: Dictionary, token: String) -> bool:
	return token == enc.id or enc.names.any(
			func(member: String) -> bool: return token == "%s.%s" % [enc.myth, member]
	)


# 고른 조우만 남긴다. 아무것도 가리키지 않는 이름은 조용히 넘기지 않고 오류로 돌려준다.
func _filter_table(table: Array, errors: Array) -> Array:
	var kinds := _env_list("MON_KINDS")
	var myths := _env_list("MON_MYTHS")
	var only := _env_list("MON_ONLY")
	for kind in kinds:
		if kind not in KINDS:
			errors.append("모르는 종류: " + kind)
	for myth in myths:
		if not table.any(func(enc: Dictionary) -> bool: return enc.myth == myth):
			errors.append("모르는 신화: " + myth)
	for token in only:
		if not table.any(func(enc: Dictionary) -> bool: return _matches(enc, token)):
			errors.append("모르는 조우·몬스터 id: " + token)
	var out: Array = table.filter(func(enc: Dictionary) -> bool:
		if not (kinds.is_empty() or enc.kind in kinds):
			return false
		if not (myths.is_empty() or enc.myth in myths):
			return false
		var wanted := func(token: String) -> bool: return _matches(enc, token)
		return only.is_empty() or Array(only).any(wanted))
	if out.is_empty() and errors.is_empty():
		errors.append("조건에 맞는 조우가 없음")
	return out


func _pick_decks(errors: Array) -> Array:
	var wanted := _env_list("MON_DECKS")
	for id in wanted:
		if not Definitions.DECKS.any(func(deck: Dictionary) -> bool: return deck.id == id):
			errors.append("모르는 덱: " + id)
	var decks: Array = Definitions.DECKS.filter(
			func(deck: Dictionary) -> bool: return wanted.is_empty() or deck.id in wanted
	)
	var shard := OS.get_environment("MON_SHARD").split("/", false)
	if shard.size() != 2:
		return decks
	var out: Array = []
	for i in range(decks.size()):
		if i % int(shard[1]) == int(shard[0]):
			out.append(decks[i])
	return out


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_set_legacy_combat(true)
	_all_enemies = true
	_cap = 120
	_revert_martyr = false
	_owner = ""
	_package = []
	_policy_name = "synergy_policy"
	for card in Catalog.get_all_cards():
		_sources[card.card_name] = card
	var errors: Array = []
	var table := _filter_table(_table(), errors)
	var decks := _pick_decks(errors)
	var difficulty := OS.get_environment("MON_DIFFICULTY").to_int()
	if difficulty > 0:
		for enc in table:
			EnemyFactory.scale_for_act(enc.members, 1, difficulty)
	errors.append_array(_table_errors)
	if not errors.is_empty():
		for message in errors:
			push_error("MON " + message)
		quit(1)
		return
	if OS.get_environment("MON_LIST") == "1":
		for enc in table:
			print("%s\t%s\t%s" % [enc.id, enc.label, enc.shown])
		quit(0)
		return
	var out_path := OS.get_environment("MON_OUT")
	var out := FileAccess.open(out_path, FileAccess.WRITE)
	var names_file := FileAccess.open(out_path.get_basename() + ".names.json", FileAccess.WRITE)
	if out == null or names_file == null:
		push_error("MON_OUT 에 쓸 수 없음: " + out_path)
		quit(1)
		return
	var shown := {}
	for enc in table:
		shown[enc.id] = enc.shown
	names_file.store_string(JSON.stringify(shown))
	names_file.close()
	var seeds := _env_ints("MON_SEEDS", [101, 202])
	var hp_values := _env_ints("MON_HP", [100])
	var count := 0
	for deck in decks:
		var heroes: Array = [deck.hero]
		for partner in ["napoleon", "yi_sun_sin", "cleopatra"]:
			if partner not in heroes and heroes.size() < 3:
				heroes.append(partner)
		_packages = {deck.hero: deck.cards}
		for enc in table:
			_encounter = enc.members
			for hp_percent in hp_values:
				_hp_percent = hp_percent
				for grade in [0, 1]:
					for seed_value in seeds:
						var segment := {"label": deck.id, "hero_ids": heroes, "probe_card": ""}
						var r: Dictionary = await _simulate(
								_encounter[0], segment, grade, seed_value, true
						)
						out.store_line(
								JSON.stringify(
										{
											"deck": deck.id,
											"hero": deck.hero,
											"enc": enc.id,
											"kind": enc.kind,
											"myth": enc.myth,
											"step": enc.step,
											"label": enc.label,
											"hp": hp_percent,
											"grade": grade,
											"seed": seed_value,
											"outcome": r.outcome,
											"turns": r.hero_input_turns,
											"hp_left": r.remaining_hp,
											"alive": r.living_heroes,
										}
								)
						)
						count += 1
		out.flush()
		print("MON done %s (%d battles so far)" % [deck.id, count])
	out.close()
	print("MON finished: %d battles" % count)
	quit(0)


func _starter_cards(hero_id: String, grade: int, candidate: bool) -> Array:
	var result := super._starter_cards(hero_id, grade, candidate)
	for slug in _packages.get(hero_id, []):
		result.append(
				_variant_card(_sources["card.%s.%s.name" % [hero_id, slug]], grade, candidate)
		)
	return result
