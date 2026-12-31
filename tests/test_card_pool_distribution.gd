# tests/test_card_pool_distribution.gd
# 1차 영웅 3인 카드 풀 등급 분포 검증
class_name TestCardPoolDistribution
extends RefCounted

var passed: int = 0
var failed: int = 0
var _to_free: Array = []

const JOAN_MARTYR := 10
const JOAN_BLESSING := 14
const JOAN_CRUSADE := 11


func run_all() -> Dictionary:
	test_napoleon_rarity_distribution()
	test_yi_sun_sin_rarity_distribution()
	test_yi_sun_sin_archetype_distribution()
	test_cleopatra_rarity_distribution()
	test_cleopatra_archetype_distribution()
	test_joan_rarity_distribution()
	test_joan_archetype_distribution()
	test_genghis_rarity_distribution()
	test_genghis_archetype_distribution()
	test_musashi_rarity_distribution()
	test_musashi_archetype_distribution()
	for node in _to_free:
		if is_instance_valid(node):
			node.free()
	_to_free.clear()
	return {"passed": passed, "failed": failed}


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


func _load_gm() -> Variant:
	var gm: Variant = load("res://autoload/game_manager.gd").new()
	_to_free.append(gm)
	return gm


func _count_rarities(pool: Array) -> Dictionary:
	var counts := {"COMMON": 0, "UNCOMMON": 0, "RARE": 0, "LEGENDARY": 0, "DIVINE": 0}
	var CardRes: GDScript = load("res://resources/card_resource.gd")
	for c in pool:
		match c.rarity:
			CardRes.Rarity.COMMON:
				counts["COMMON"] += 1
			CardRes.Rarity.UNCOMMON:
				counts["UNCOMMON"] += 1
			CardRes.Rarity.RARE:
				counts["RARE"] += 1
			CardRes.Rarity.LEGENDARY:
				counts["LEGENDARY"] += 1
			CardRes.Rarity.DIVINE:
				counts["DIVINE"] += 1
	return counts


func test_napoleon_rarity_distribution() -> void:
	print("[TestCardPoolDistribution] test_napoleon_rarity_distribution")
	var gm: Variant = _load_gm()
	var pool: Array = CardCatalog.pool_of("napoleon")
	_assert(pool.size() == 32, "나폴레옹 풀 32장 (+speed +연합포격)")
	var counts: Dictionary = _count_rarities(pool)
	# COMMON 5: 기병위협, 참호구축, 전열재편, 진격나팔, 정찰(마킹)
	_assert(counts["COMMON"] == 5, "나폴레옹 COMMON 5장 (실제: %d)" % counts["COMMON"])
	# UNCOMMON 10
	_assert(counts["UNCOMMON"] == 10, "나폴레옹 UNCOMMON 10장 (실제: %d)" % counts["UNCOMMON"])
	# RARE 13: 아우스터리츠기동, 정복칙령, 일기당천, 아르콜레돌파, 알프스횡단, 제국보병소집, 황제군단, 포병일제사격, 보로디노포격, 독수리군기, 승리포고,
	# 황제포위령, 연합포격(교차)
	_assert(counts["RARE"] == 13, "나폴레옹 RARE 13장 (실제: %d)" % counts["RARE"])
	# LEGENDARY 2: 황제돌격, 황제명령
	_assert(counts["LEGENDARY"] == 2, "나폴레옹 LEGENDARY 2장 (실제: %d)" % counts["LEGENDARY"])
	# DIVINE 2: 황제기개, 제국영광
	_assert(counts["DIVINE"] == 2, "나폴레옹 DIVINE 2장 (실제: %d)" % counts["DIVINE"])


func test_yi_sun_sin_rarity_distribution() -> void:
	print("[TestCardPoolDistribution] test_yi_sun_sin_rarity_distribution")
	var gm: Variant = _load_gm()
	var pool: Array = CardCatalog.pool_of("yi_sun_sin")
	_assert(pool.size() == 34, "이순신 풀 34장 (+speed +카운터 +연합방벽 +수군소집)")
	var counts: Dictionary = _count_rarities(pool)
	# COMMON 4: 거북선방패, 진형결속, 군기진작, 기사회생
	_assert(counts["COMMON"] == 4, "이순신 COMMON 4장 (실제: %d)" % counts["COMMON"])
	# UNCOMMON 9: 거북선돌격, 반격, 연속방어, 진형강화, 수군훈련, 전열정비, 이판사판, 죽음의결의, 수군소집
	_assert(counts["UNCOMMON"] == 9, "이순신 UNCOMMON 9장 (실제: %d)" % counts["UNCOMMON"])
	# RARE 17: 거북의권능, 함대연합, 일제사격, 함포일제사, 돌격태세, 함대지휘, 진형의힘, 진형사수, 엄정한훈련, 배수진, 전사의각오, 위기돌파, 사지결단, 혈전,
	# 거북선점호, 카운터(universal), 연합방벽(교차)
	_assert(counts["RARE"] == 17, "이순신 RARE 17장 (실제: %d)" % counts["RARE"])
	# LEGENDARY 4: 귀선출항, 지휘본능, 필사즉생, 불사조
	_assert(counts["LEGENDARY"] == 4, "이순신 LEGENDARY 4장 (실제: %d)" % counts["LEGENDARY"])
	# DIVINE 0
	_assert(counts["DIVINE"] == 0, "이순신 DIVINE 0장 (실제: %d)" % counts["DIVINE"])


func test_yi_sun_sin_archetype_distribution() -> void:
	print("[TestCardPoolDistribution] test_yi_sun_sin_archetype_distribution")
	var gm: Variant = _load_gm()
	var pool: Array = CardCatalog.pool_of("yi_sun_sin")
	var archetypes := {"거북선": 0, "학익진": 0, "필사즉생": 0}
	for c in pool:
		var arr: Array = c.get("archetype") if c.get("archetype") != null else []
		for a_key in arr:
			var a: String = TranslationServer.translate(a_key)
			if a in archetypes:
				archetypes[a] += 1
	# 덱 정체성 개편 3단계: 병사 카드 3장(수군 소집·일제 사격·함포 일제사)을 거북선 → 학익진(함대)으로 옮겼다.
	_assert(archetypes["거북선"] == 8, "이순신 거북선 8장 (실제: %d)" % archetypes["거북선"])
	_assert(archetypes["학익진"] == 14, "이순신 학익진 14장 (실제: %d)" % archetypes["학익진"])
	# 필사즉생 10 + fleet_command 다중 archetype (학익진+필사즉생) = 11
	_assert(archetypes["필사즉생"] == 11, "이순신 필사즉생 11장 (실제: %d)" % archetypes["필사즉생"])


func test_cleopatra_rarity_distribution() -> void:
	print("[TestCardPoolDistribution] test_cleopatra_rarity_distribution")
	var gm: Variant = _load_gm()
	var pool: Array = CardCatalog.pool_of("cleopatra")
	_assert(pool.size() == 31, "클레오파트라 풀 31장 (+speed)")
	var counts: Dictionary = _count_rarities(pool)
	# COMMON 3: 독의씨앗, 모래폭풍, 뱀의눈빛
	_assert(counts["COMMON"] == 3, "클레오파트라 COMMON 3장 (실제: %d)" % counts["COMMON"])
	# UNCOMMON 9: 아스프독니, 독의향연, 독의잔치, 독의정화, 저주의시선, 사막의비책, 유혹, 나일의속삭임, 유혹의정체 (speed)
	_assert(counts["UNCOMMON"] == 9, "클레오파트라 UNCOMMON 9장 (실제: %d)" % counts["UNCOMMON"])
	# RARE 13: 나일안개, 독사권능, 파라오독력, 독살의식, 나일분노, 람세스방패, 이시스진노, 저주낙인, 파라오분노, 독꽃만개, 여왕위엄, 매혹향기, 매혹처형
	_assert(counts["RARE"] == 13, "클레오파트라 RARE 13장 (실제: %d)" % counts["RARE"])
	# LEGENDARY 5: 나일천벌, 독의옥좌, 이시스심판, 뱀의의식, 황금왕좌
	# (여왕포옹→황금왕좌 교체, 뱀의의식 신규 추가)
	_assert(counts["LEGENDARY"] == 5, "클레오파트라 LEGENDARY 5장 (실제: %d)" % counts["LEGENDARY"])
	# DIVINE 1: 클레오입맞춤
	_assert(counts["DIVINE"] == 1, "클레오파트라 DIVINE 1장 (실제: %d)" % counts["DIVINE"])


func test_cleopatra_archetype_distribution() -> void:
	print("[TestCardPoolDistribution] test_cleopatra_archetype_distribution")
	var gm: Variant = _load_gm()
	var pool: Array = CardCatalog.pool_of("cleopatra")
	var archetypes := {"독살": 0, "저주": 0, "조종": 0}
	for c in pool:
		var arr: Array = c.get("archetype") if c.get("archetype") != null else []
		for a_key in arr:
			var a: String = TranslationServer.translate(a_key)
			if a in archetypes:
				archetypes[a] += 1
	# 다중 archetype 적용:
	# 독살 12 + curse_brand(저주→+독살) = 13
	# 저주 10 + charm_execution(조종→+저주) + golden_throne(조종→+저주) = 12
	_assert(archetypes["독살"] == 13, "클레오파트라 독살 13장 (실제: %d)" % archetypes["독살"])
	_assert(archetypes["저주"] == 12, "클레오파트라 저주 12장 (실제: %d)" % archetypes["저주"])
	_assert(archetypes["조종"] == 9, "클레오파트라 조종 9장 (실제: %d)" % archetypes["조종"])


func test_joan_rarity_distribution() -> void:
	print("[TestCardPoolDistribution] test_joan_rarity_distribution")
	var JoanCards: GDScript = load("res://resources/cards/cards_joan_of_arc.gd")
	var pool: Array = JoanCards.pool()
	_assert(pool.size() == 30, "잔다르크 풀 30장 (+speed)")
	var counts: Dictionary = _count_rarities(pool)
	# COMMON 3: holy_bolt, holy_touch, communion
	_assert(counts["COMMON"] == 3, "잔다르크 COMMON 3장 (실제: %d)" % counts["COMMON"])
	# UNCOMMON 12:
	# orleans,holy_wave,crusaders_faith,crusade,hymn,holy_purification,knights_oath,martyrs_will,altar_flame,martyrdom_steps,martyr_strength,grace_of_spirit
	# (speed)
	_assert(counts["UNCOMMON"] == 12, "잔다르크 UNCOMMON 12장 (실제: %d)" % counts["UNCOMMON"])
	# RARE 10:
	# holy_fury,divine_echo,archangels_wrath,holy_judge,oracle_light,guardian_angel,angel_wings,miracle_revive,saints_revelation,last_shield
	_assert(counts["RARE"] == 10, "잔다르크 RARE 10장 (실제: %d)" % counts["RARE"])
	# LEGENDARY 4: divine_punishment,joan_return,flag_of_orleans,martyrs_light
	_assert(counts["LEGENDARY"] == 4, "잔다르크 LEGENDARY 4장 (실제: %d)" % counts["LEGENDARY"])
	# DIVINE 1: saints_flame
	_assert(counts["DIVINE"] == 1, "잔다르크 DIVINE 1장 (실제: %d)" % counts["DIVINE"])


func test_joan_archetype_distribution() -> void:
	print("[TestCardPoolDistribution] test_joan_archetype_distribution")
	var JoanCards: GDScript = load("res://resources/cards/cards_joan_of_arc.gd")
	var pool: Array = JoanCards.pool()
	# 덱 정체성 개편 4단계: 태그 8개를 순교 / 축복 / 성전 3개로 합쳤다.
	var archetypes := {"순교": 0, "축복": 0, "성전": 0}
	var stray: Array = []
	for c in pool:
		var arr: Array = c.get("archetype") if c.get("archetype") != null else []
		for a_key in arr:
			var a: String = TranslationServer.translate(a_key)
			if a in archetypes:
				archetypes[a] += 1
			else:
				stray.append(a)
	_assert(stray.is_empty(), "잔다르크 태그는 순교/축복/성전뿐 (그 외: %s)" % str(stray))
	_assert(
			archetypes["순교"] == JOAN_MARTYR,
			"잔다르크 순교 %d장 (실제: %d)" % [JOAN_MARTYR, archetypes["순교"]]
	)
	_assert(
			archetypes["축복"] == JOAN_BLESSING,
			"잔다르크 축복 %d장 (실제: %d)" % [JOAN_BLESSING, archetypes["축복"]]
	)
	_assert(
			archetypes["성전"] == JOAN_CRUSADE,
			"잔다르크 성전 %d장 (실제: %d)" % [JOAN_CRUSADE, archetypes["성전"]]
	)


func test_genghis_rarity_distribution() -> void:
	print("[TestCardPoolDistribution] test_genghis_rarity_distribution")
	var GhisCards: GDScript = load("res://resources/cards/cards_genghis_khan.gd")
	var pool: Array = GhisCards.pool()
	_assert(pool.size() == 31, "칭기즈칸 풀 31장 (+speed)")
	var counts: Dictionary = _count_rarities(pool)
	# COMMON 5: 급습, 기마도하, 기병소집, 화살세례, 노획(마킹)
	_assert(counts["COMMON"] == 5, "칭기즈칸 COMMON 5장 (실제: %d)" % counts["COMMON"])
	# UNCOMMON 12
	_assert(counts["UNCOMMON"] == 12, "칭기즈칸 UNCOMMON 12장 (실제: %d)" % counts["UNCOMMON"])
	# RARE 8: 기동의권능, 만리원정, 칭기즈광기, 칸의깃발, 약탈자의본능, 칸의도박, 처형현상금, 기마돌격 (speed)
	_assert(counts["RARE"] == 8, "칭기즈칸 RARE 8장 (실제: %d)" % counts["RARE"])
	# LEGENDARY 5: 대칸의명령, 학살의칸 + 희귀도 보강(붉은지평선, 토큰일제사격, 천만의군세)
	_assert(counts["LEGENDARY"] == 5, "칭기즈칸 LEGENDARY 5장 (실제: %d)" % counts["LEGENDARY"])
	# DIVINE 1: 군마의권능 (희귀도 보강)
	_assert(counts["DIVINE"] == 1, "칭기즈칸 DIVINE 1장 (실제: %d)" % counts["DIVINE"])


func test_genghis_archetype_distribution() -> void:
	print("[TestCardPoolDistribution] test_genghis_archetype_distribution")
	var GhisCards: GDScript = load("res://resources/cards/cards_genghis_khan.gd")
	var pool: Array = GhisCards.pool()
	var archetypes := {"기동": 0, "몽골 기병": 0, "약탈": 0}
	for c in pool:
		var arr: Array = c.get("archetype") if c.get("archetype") != null else []
		for a_key in arr:
			var a: String = TranslationServer.translate(a_key)
			if a in archetypes:
				archetypes[a] += 1
	# 약탈 8 + red_horizon(기동→+약탈) = 9
	# 질주 명령은 덱 정체성 개편 2단계에서 기동 → 몽골 기병(질주)으로 옮겼다.
	_assert(archetypes["기동"] == 12, "칭기즈칸 기동 12장 (실제: %d)" % archetypes["기동"])
	_assert(archetypes["몽골 기병"] == 11, "칭기즈칸 몽골 기병 11장 (실제: %d)" % archetypes["몽골 기병"])
	_assert(archetypes["약탈"] == 9, "칭기즈칸 약탈 9장 (실제: %d)" % archetypes["약탈"])


func test_musashi_rarity_distribution() -> void:
	print("[TestCardPoolDistribution] test_musashi_rarity_distribution")
	var MusaCards: GDScript = load("res://resources/cards/cards_musashi.gd")
	var pool: Array = MusaCards.pool()
	_assert(pool.size() == 31, "무사시 풀 31장 (+speed)")
	var counts: Dictionary = _count_rarities(pool)
	_assert(counts["COMMON"] == 5, "무사시 COMMON 5장 (실제: %d)" % counts["COMMON"])
	_assert(counts["UNCOMMON"] == 12, "무사시 UNCOMMON 12장 (실제: %d)" % counts["UNCOMMON"])
	_assert(counts["RARE"] == 11, "무사시 RARE 11장 (실제: %d)" % counts["RARE"])
	_assert(counts["LEGENDARY"] == 2, "무사시 LEGENDARY 2장 (실제: %d)" % counts["LEGENDARY"])
	_assert(counts["DIVINE"] == 1, "무사시 DIVINE 1장 (실제: %d)" % counts["DIVINE"])


func test_musashi_archetype_distribution() -> void:
	print("[TestCardPoolDistribution] test_musashi_archetype_distribution")
	var MusaCards: GDScript = load("res://resources/cards/cards_musashi.gd")
	var pool: Array = MusaCards.pool()
	var archetypes := {"이도류": 0, "결투": 0, "무심": 0}
	for c in pool:
		var arr: Array = c.get("archetype") if c.get("archetype") != null else []
		for a_key in arr:
			var a: String = TranslationServer.translate(a_key)
			if a in archetypes:
				archetypes[a] += 1
	_assert(archetypes["이도류"] == 10, "무사시 이도류 10장 (실제: %d)" % archetypes["이도류"])
	_assert(archetypes["결투"] == 10, "무사시 결투 10장 (실제: %d)" % archetypes["결투"])
	_assert(archetypes["무심"] == 11, "무사시 무심 11장 (실제: %d)" % archetypes["무심"])
