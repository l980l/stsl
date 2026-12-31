extends SceneTree
# 묶음 A 검사: 신화 시그니처 넷 — 휴브리스(그리스)·음양(도교)·결계(일본)·인과응보(불교).
# 실행: bash tools/run_live_balance_checks.sh run_monster_a   (지금 수치. 적은 옛 단위 ×10 으로 만든다)
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Mechanics := preload("res://autoload/enemy_mechanic_system.gd")
const Signatures := preload("res://autoload/enemy_signature_system.gd")
const Card := preload("res://resources/card_resource.gd")
const Effect := preload("res://resources/effect_resource.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Enemy := preload("res://resources/enemy_resource.gd")
const Intent := preload("res://resources/intent_resource.gd")
const LOCALES := ["ko", "en", "fr", "it", "es", "ja", "el", "zh", "zh_TW", "ru", "pt", "pl", "de"]
const HA := "musashi"
const HB := "joan_of_arc"
const HC := "genghis_khan"

var passed := 0
var failed := 0
var won := 0
var lost := 0
var fired: Array = []


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: monster_a " + label)


func _same(got: Variant, want: Variant, label: String) -> void:
	_check(got == want, "%s — 나온 값 %s, 기대 %s" % [label, got, want])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_test_greek()
	_test_daoist()
	_test_japanese()
	_test_buddhist()
	_test_cleanup()
	_test_text()
	print("Monster A: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# ─── 준비물 ───

func _enemy(myth: String, hp: int, attack: int = 10, grade: int = Enemy.Grade.NORMAL) -> Resource:
	var intent := Intent.new()
	intent.action_type = Intent.ActionType.ATTACK
	intent.value = attack * 10
	var enemy := Enemy.new()
	enemy.max_hp = hp * 10
	enemy.mythology = myth
	enemy.grade = grade
	enemy.signatures_enabled = true
	enemy.intent_pattern = [intent]
	return enemy


func _battle(enemies: Array, ids: Array = [HA]) -> Object:
	var bm := BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for id: String in ids:
		var hero := Hero.new()
		hero.hero_id = id
		hero.max_hp = 100
		bm.team_mgr.add_hero(hero)
	won = 0
	lost = 0
	fired = []
	bm.battle_won.connect(func() -> void: won += 1)
	bm.battle_lost.connect(func() -> void: lost += 1)
	bm.signature_fired.connect(func(_i: int, sig: String, _hero: String) -> void: fired.append(sig))
	bm.setup_battle(enemies)
	return bm


func _free(bm: Object) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _hit(bm: Object, amount: int, who: String = HA, target: int = 0) -> void:
	bm._deal_damage_to_enemy(target, amount, "slash", false, who)


func _poison(bm: Object, amount: int, who: String = HA) -> void:
	bm._current_actor_id = "hero:" + who
	bm._apply_status_to_enemy(0, "poison", amount)
	bm._current_actor_id = ""
	bm._tick_enemy_poison(0)


func _turn(bm: Object, index: int = 0) -> void:
	bm._run_one_enemy_turn(index, true)


func _hp(bm: Object, id: String = HA) -> int:
	return bm.team_mgr.get_current_hp(id)


func _strength(bm: Object) -> int:
	return bm._enemy_status[0].get("strength", 0)


func _intent_damage(bm: Object, index: int = 0) -> int:
	return bm.get_intent_display_damage(index, bm.get_enemy_current_intent(index))


func _chip(bm: Object, index: int = 0) -> String:
	var chips: Array = bm.mech_enemy_readouts(index)
	return chips[0]["text"] if chips.size() == 1 else "칩 %d개" % chips.size()


func _debts(bm: Object, id: String) -> Array:
	return bm.mech_hero_readouts(id).map(func(c: Dictionary) -> String: return c["text"])


# ─── 그리스 휴브리스 ───

func _test_greek() -> void:
	var bm := _battle([_enemy("greek", 200)])
	_hit(bm, 14)
	_same([_strength(bm), _chip(bm), fired], [0, "0/5", []], "G1 피해 14 는 문턱 아래")
	var notified: Array = []
	bm.mech_changed.connect(func(target: String) -> void: notified.append(target))
	_hit(bm, 15)
	_same(
			[_strength(bm), _chip(bm), _intent_damage(bm), fired],
			[1, "1/5", 11, ["hubris"]],
			"G2 피해 15 에 즉시 힘 1"
	)
	_check("enemy_0" in notified, "G2 화면 갱신을 알린다")
	for i in range(4):
		_hit(bm, 15)
	_same(_strength(bm), 5, "G4 다섯 번까지")
	_hit(bm, 15)
	_same([_strength(bm), _chip(bm), fired.size()], [5, "5/5", 5], "G4 여섯 번째는 없다")
	_free(bm)
	bm = _battle([_enemy("greek", 200)])
	bm._enemy_block[0] = 5
	_hit(bm, 19)
	_same(_strength(bm), 0, "G3 방어를 뺀 14 는 문턱 아래")
	bm._enemy_block[0] = 5
	_hit(bm, 20)
	_same(_strength(bm), 1, "G3 방어를 뺀 15 는 발동")
	bm._enemy_status[0]["vulnerable"] = 1
	_hit(bm, 10)
	_same(_strength(bm), 2, "취약이 붙은 최종 피해로 본다")
	_free(bm)
	bm = _battle([_enemy("greek", 200)])
	_poison(bm, 20)
	_same([bm.get_enemy_hp(0), _strength(bm)], [180, 0], "G5 독에는 반응하지 않는다")
	_hit(bm, 8)
	_hit(bm, 8)
	_same(_strength(bm), 0, "G5 작은 공격 여러 번")
	_hit(bm, 50, "")
	_same([bm.get_enemy_hp(0), _strength(bm)], [114, 0], "주인 없는 피해에는 반응하지 않는다")
	_free(bm)
	bm = _battle([_enemy("greek", 200, 10, Enemy.Grade.ELITE)])
	_hit(bm, 15)
	_same(_strength(bm), 3, "G6 엘리트는 힘 3")
	_free(bm)
	bm = _battle([_enemy("greek", 15)])
	_hit(bm, 15)
	_same([bm.is_enemy_alive(0), won, fired], [false, 1, []], "G7 그 공격으로 죽으면 발동하지 않는다")
	_free(bm)
	# 다른 적이 맞은 것에는 반응하지 않는다.
	bm = _battle([_enemy("greek", 200), _enemy("greek", 200)])
	_hit(bm, 20, HA, 1)
	_same([_strength(bm), bm._enemy_status[1].get("strength", 0)], [0, 1], "맞은 적만 힘을 얻는다")
	_free(bm)

# ─── 도교 음양 ───

func _test_daoist() -> void:
	var bm := _battle([_enemy("daoist", 200), _enemy("daoist", 200)])
	_same([_chip(bm, 0), _chip(bm, 1)], ["-50%", "+50%"], "D1 음과 양이 엇갈려 시작한다")
	_hit(bm, 20, HA, 0)
	_hit(bm, 20, HA, 1)
	_same([bm.get_enemy_hp(0), bm.get_enemy_hp(1)], [190, 180], "D2 음은 절반, 양은 그대로 맞는다")
	_same(_intent_damage(bm, 1), 15, "D3 양의 의도 숫자")
	_turn(bm, 1)
	_same([_hp(bm), _chip(bm, 1)], [85, "-50%"], "D3 양의 실제 공격, 차례가 끝나면 음")
	_same(_intent_damage(bm, 0), 10, "음의 의도 숫자는 그대로")
	_turn(bm, 0)
	_same([_hp(bm), _chip(bm, 0)], [75, "+50%"], "D4 음의 공격 뒤 양으로")
	var before: Dictionary = bm.mech_state(0, "sig_daoist").duplicate()
	for _i in range(3):
		_same(_intent_damage(bm, 0), 15, "D4 의도 숫자")
	_same(bm.mech_state(0, "sig_daoist"), before, "D4 숫자를 그려도 상태는 그대로")
	_same([bm._enemy_status[0].get("strength", 0), bm.get_enemy_block(0)], [0, 0], "옛 효과(힘·방어)는 없다")
	_same(fired, ["yin_yang", "yin_yang"], "바뀔 때마다 알림")
	_free(bm)
	bm = _battle([_enemy("daoist", 200)])
	_poison(bm, 10)
	_same(bm.get_enemy_hp(0), 190, "D6 독은 음을 무시한다")
	_free(bm)
	var boss := _enemy("daoist", 200, 10, Enemy.Grade.BOSS)
	boss.turn_modes = ["a", "b"]
	bm = _battle([boss])
	_hit(bm, 20)
	_check(bm.mech_state(0, "sig_daoist")["off"], "D7 태세가 있는 적은 음양이 꺼진다")
	_same(
			[
				bm.get_enemy_hp(0),
				bm.mech_enemy_readouts(0).filter(
						func(c: Dictionary) -> bool: return c.get(
								"icon", ""
						) == "signature:yin_yang"
				),
			],
			[190, []],
			"D7 방어 태세 절반만, 칩 없음"
	)
	_same(
			Mechanics.describe(boss).filter(
					func(d: Dictionary) -> bool: return d["id"] == "sig_daoist"
			),
			[],
			"D7 도감에도 없다"
	)
	_turn(bm)
	_same(fired, [], "D7 차례가 끝나도 바뀌지 않는다")
	_free(bm)
	bm = _battle([_enemy("daoist", 200)])
	_turn(bm)
	bm._enemy_status[0]["stun"] = 1
	_turn(bm)
	_same([_hp(bm), _chip(bm)], [90, "-50%"], "D8 기절한 차례에도 음으로 바뀐다")
	_free(bm)
	bm = _battle([_enemy("daoist", 200, 40, Enemy.Grade.ELITE)])
	bm.mech_state(0, "sig_daoist")["yang"] = true
	_same([_intent_damage(bm), _chip(bm)], [50, "+25%"], "D9 엘리트의 양은 25%")
	_free(bm)
	bm = _battle([_enemy("daoist", 200)])
	bm.mech_state(0, "sig_daoist")["yang"] = true
	bm._enemy_status[0]["weak"] = 1
	_same(_intent_damage(bm), 12, "D9 약화와 합산")
	_turn(bm)
	_same(_hp(bm), 88, "D9 실제 피해도 같다")
	_free(bm)
	bm = _battle([_enemy("daoist", 20)])
	for _i in range(4):
		_hit(bm, 10)
	_same([bm.is_enemy_alive(0), won], [false, 1], "D10 혼자서 음인 적도 쓰러뜨린다")
	_free(bm)
	bm = _battle([_enemy("daoist", 200)])
	_same([bm.mech_spawn(_enemy("daoist", 50)), _chip(bm, 1)], [1, "+50%"], "소환된 적도 자기 번호로 시작한다")
	_free(bm)

# ─── 일본 결계 ───

func _test_japanese() -> void:
	var bm := _battle([_enemy("japanese", 200)])
	_same(_chip(bm), "1", "결계를 두르고 시작한다")
	_hit(bm, 30)
	_same(
			[bm.get_enemy_hp(0), bm.mech_state(0, "sig_japanese")["ward"], _chip(bm), fired],
			[200, 0, "0", ["kekkai"]],
			"J1 공격 한 번을 막는다"
	)
	_same(bm.mech_damage_total(0), {}, "막은 공격은 피해 기록에 없다")
	_hit(bm, 30)
	_same(bm.get_enemy_hp(0), 170, "J2 벗겨진 뒤에는 맞는다")
	_turn(bm)
	_same([_chip(bm), bm.mech_enemy_readouts(0)[0]["tip_args"]], ["0", [1]], "J3 차례 끝 한 번")
	_turn(bm)
	_same(
			[_chip(bm), bm.mech_enemy_readouts(0)[0]["tip_args"], bm.get_enemy_block(0)],
			["1", [2], 0],
			"J3 차례 끝 두 번이면 다시 생긴다"
	)
	_poison(bm, 5)
	_same([bm.get_enemy_hp(0), _chip(bm)], [165, "1"], "J4 독은 결계를 지나가고 벗기지도 않는다")
	bm._enemy_status[0]["invuln"] = 1
	_hit(bm, 30)
	_same([bm.get_enemy_hp(0), _chip(bm)], [165, "1"], "J5 무적일 때는 닳지 않는다")
	bm._enemy_status[0]["invuln"] = 0
	_hit(bm, 0)
	_same(_chip(bm), "1", "J5 피해 0 은 벗기지 않는다")
	_hit(bm, 999)
	_same([bm.is_enemy_alive(0), won], [true, 0], "결계가 있으면 그 공격으로 죽지 않는다")
	_hit(bm, 999)
	_same([bm.is_enemy_alive(0), won], [false, 1], "J2 다음 공격에 죽는다")
	_free(bm)
	# 가시: 막힌 공격에는 찔리지 않고, 들어간 공격에는 찔린다.
	bm = _battle([_enemy("japanese", 200)])
	bm._enemy_status[0]["thorns"] = 3
	bm.start_player_turn()
	for want: int in [100, 97]:
		var card := Card.new()
		card.owner_id = HA
		card.card_type = Card.CardType.ATTACK
		card.cost = 0
		var effect := Effect.new()
		effect.effect_type = Effect.EffectType.DAMAGE
		effect.value = 10
		effect.damage_type = "slash"
		card.effects = [effect]
		bm.deck_mgr._heroes[HA]["hand"].append(card)
		_check(bm.play_card(card, 0), "J7 카드를 낸다")
		_same(_hp(bm), want, "J7 가시 뒤 영웅 체력")
	_free(bm)
	var quick := _enemy("japanese", 200)
	quick.mechanics = [{"id": "sig_japanese", "n_regen": 1}]
	bm = _battle([quick])
	_hit(bm, 30)
	_turn(bm)
	_same(_chip(bm), "1", "J8 명시한 n_regen 1 은 차례 한 번에 돌아온다")
	_free(bm)
	bm = _battle([_enemy("japanese", 200, 1)])
	for _i in range(4):
		_hit(bm, 30)
		_turn(bm)
	_same(bm.get_enemy_hp(0), 140, "J9 한 라운드에 공격 한 번이어도 피해가 들어간다")
	_free(bm)

# ─── 불교 인과응보 ───

func _test_buddhist() -> void:
	var bm := _battle([_enemy("buddhist", 200)], [HA, HB, HC])
	_hit(bm, 120, HA)
	_same([_hp(bm, HA), fired], [100, []], "죽기 전에는 돌려주지 않는다")
	_hit(bm, 80, HB)
	_same(
			[_hp(bm, HA), _hp(bm, HB), _hp(bm, HC), fired, won],
			[70, 80, 100, ["karma"], 1],
			"K1 준 만큼만 돌려받는다"
	)
	_free(bm)
	bm = _battle([_enemy("buddhist", 200)])
	_hit(bm, 100, "")
	_hit(bm, 100)
	_same(_hp(bm), 75, "K2 주인 없는 피해는 버린다")
	_free(bm)
	bm = _battle([_enemy("buddhist", 20)])
	_poison(bm, 20)
	_same([bm.is_enemy_alive(0), _hp(bm)], [false, 95], "K3 독은 건 영웅의 몫")
	_free(bm)
	bm = _battle([_enemy("buddhist", 200)], [HA, HB])
	_hit(bm, 100, HA)
	bm._deal_damage_to_hero(HA, 999)
	_same(_debts(bm, HA), [], "K4 죽은 영웅에게는 칩이 없다")
	_hit(bm, 100, HB)
	_same([bm.team_mgr.is_alive(HA), _hp(bm, HB), lost, won], [false, 75, 0, 1], "K4 죽은 영웅의 몫은 버린다")
	_free(bm)
	bm = _battle([_enemy("buddhist", 200)])
	bm.team_mgr._hero_hp[HA] = 10
	_hit(bm, 200)
	_same([_hp(bm), lost, won], [1, 0, 1], "K5 혼자여도 체력 1 은 남는다")
	_free(bm)
	bm = _battle([_enemy("buddhist", 200)])
	bm._apply_status_to_hero(HA, "vulnerable", 2)
	_hit(bm, 200)
	_same(_hp(bm), 25, "K6 취약이면 1.5배")
	_free(bm)
	bm = _battle([_enemy("buddhist", 200)])
	bm._hero_block[HA] = 20
	_hit(bm, 200)
	_same([_hp(bm), bm.get_hero_block(HA)], [70, 0], "K6 방어가 먼저 깎인다")
	_free(bm)
	var hard := _enemy("buddhist", 400, 10, Enemy.Grade.ELITE)
	hard.set_meta("hp_mul", 2.0)
	bm = _battle([hard])
	_hit(bm, 400)
	_same(_hp(bm), 50, "K7 난이도 배율만큼 줄인다")
	_free(bm)
	bm = _battle([_enemy("buddhist", 200), _enemy("buddhist", 200)], [HA, HB])
	_same(_debts(bm, HA), [], "K8 준 피해가 없으면 칩도 없다")
	var notified: Array = []
	bm.mech_changed.connect(func(target: String) -> void: notified.append(target))
	_hit(bm, 120, HA)
	_same([_debts(bm, HA), notified], [["30"], [HA]], "K8 칩 하나, 그 영웅만 다시 그린다")
	_hit(bm, 40, HA, 1)
	_same([_debts(bm, HA), _debts(bm, HB)], [["40"], []], "K8 두 적의 몫을 더한다")
	_hit(bm, 80, HB)
	_same([_hp(bm, HA), _debts(bm, HA), _debts(bm, HB)], [70, ["10"], []], "K8 앞의 적이 쓰러지면 남은 적의 몫만")
	_free(bm)
	bm = _battle([_enemy("buddhist", 200)])
	_hit(bm, 100)
	bm.mech_remove_enemy(0, "leave")
	_same([_hp(bm), fired], [100, []], "K9 떠난 적은 돌려주지 않는다")
	_free(bm)
	var plain := _enemy("buddhist", 200)
	plain.signatures_enabled = false
	bm = _battle([plain])
	_hit(bm, 200)
	_same([_hp(bm), won], [100, 1], "K9 시그니처가 꺼진 적")
	_free(bm)
	bm = _battle(
			[load("res://resources/enemies/buddhist/buddhist_normals.gd").hungry_ghost(null)],
			[HA, HB, HC]
	)
	_same(bm.get_enemy_hp(0), 28, "K10 아귀 체력")
	_hit(bm, 10, HA)
	_hit(bm, 9, HB)
	_hit(bm, 9, HC)
	_same([_hp(bm, HA), _hp(bm, HB), _hp(bm, HC)], [98, 98, 98], "K10 아귀 하나")
	_free(bm)
	bm = _battle([_enemy("buddhist", 100)], [HA, HB])
	_hit(bm, 60, HA)
	_hit(bm, 100, HB)
	_same([_hp(bm, HA), _hp(bm, HB)], [85, 90], "K11 넘친 피해는 세지 않는다")
	_free(bm)

# ─── 남는 상태 없음 ───

func _test_cleanup() -> void:
	for myth: String in ["greek", "daoist", "japanese", "buddhist"]:
		var bm := _battle([_enemy(myth, 40)])
		var id := "sig_" + myth
		_check(bm.mech_has(0, id), myth + " 장치가 붙는다")
		for _i in range(8):
			if won == 0:
				_hit(bm, 15)
				_turn(bm)
		_same(
				[won, lost, bm.mech_enemy_readouts(0), bm.mech_hero_readouts(HA)],
				[1, 0, [], []],
				myth + " 혼자서도 전투가 끝나고 칩이 남지 않는다"
		)
		bm.setup_battle([_enemy(myth, 40)])
		var fresh: Dictionary = {
			"greek": {"n": 0},
			"daoist": {"yang": false, "off": false},
			"japanese": {"ward": 1, "cd": 0},
			"buddhist": {},
		}
		_same(
				[bm.mech_state(0, id), bm.mech_damage_total(0)],
				[fresh[myth], {}],
				myth + " 새 전투는 처음 상태"
		)
		var off := _enemy(myth, 40)
		off.signatures_enabled = false
		bm.setup_battle([off])
		_check(not bm.mech_has(0, id), myth + " 꺼진 적에는 붙지 않는다")
		_free(bm)

# ─── 문구 ───

func _text(key: String, args: Array, label: String) -> void:
	var before := TranslationServer.get_locale()
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		var raw := str(TranslationServer.translate(key))
		var text: String = raw % args if not args.is_empty() else raw
		_check(
				raw != key and text != "" and not "%d" in text and not "%s" in text,
				"%s %s/%s: %s" % [label, locale, key, text]
		)
	TranslationServer.set_locale(before)


func _test_text() -> void:
	var real := {
		"sig_greek": load("res://resources/enemies/greek/greek_normals.gd").cyclops(null),
		"sig_daoist": load(
				"res://resources/enemies/daoist/daoist_normals.gd"
		).mountain_spirit(null),
		"sig_japanese": load("res://resources/enemies/japanese/japanese_normals.gd").kappa(null),
		"sig_buddhist": load(
				"res://resources/enemies/buddhist/buddhist_normals.gd"
		).hungry_ghost(null),
	}
	var args := {
		"sig_greek": [15, 1, 5],
		"sig_daoist": [50, 50],
		"sig_japanese": [2],
		"sig_buddhist": [25],
	}
	for id: String in real:
		var enemy: Resource = real[id]
		enemy.signatures_enabled = true
		var found: Array = Mechanics.describe(enemy).filter(
				func(d: Dictionary) -> bool: return d["id"] == id
		)
		_same(found.size(), 1, "X1 %s 설명 하나" % id)
		if found.size() == 1:
			_same(found[0]["desc_args"], args[id], "X1 %s 설명 값" % id)
			_text(found[0]["name_key"], [], "X1")
			_text(found[0]["desc_key"], found[0]["desc_args"], "X1")
	# 명시한 amt_ 값은 옛 단위로 적는다. 도감(변환 전)과 전투(변환 뒤)가 같은 숫자를 보여야 한다.
	var tuned := _enemy("greek", 200)
	tuned.mechanics = [{"id": "sig_greek", "amt_threshold": 200}]
	var bm := _battle([tuned])
	_same(
			[
				Mechanics.describe(tuned)[0]["desc_args"],
				Mechanics.describe(bm._enemies[0])[0]["desc_args"],
				bm.mech_enemy_readouts(0)[0]["tip_args"],
			],
			[[20, 1, 5], [20, 1, 5], [20, 1, 0, 5]],
			"명시한 문턱"
	)
	_free(bm)
	# 칩 툴팁: 상태마다 13개 언어.
	bm = _battle(
			[
				_enemy("greek", 200),
				_enemy("daoist", 200),
				_enemy("daoist", 200),
				_enemy("japanese", 200),
				_enemy("japanese", 200),
				_enemy("buddhist", 200),
			]
	)
	_hit(bm, 10, HA, 4)
	_hit(bm, 40, HA, 5)
	var chips: Array = bm.mech_hero_readouts(HA)
	for i in range(5):
		chips.append_array(bm.mech_enemy_readouts(i))
	_same(
			chips.map(func(c: Dictionary) -> String: return c["tip_key"].trim_prefix("mech.sig_")),
			[
				"buddhist.tip",
				"greek.tip",
				"daoist.tip_yang",
				"daoist.tip_yin",
				"japanese.tip_up",
				"japanese.tip_down",
			],
			"칩 여섯 가지"
	)
	for chip: Dictionary in chips:
		_text(chip["tip_key"], chip["tip_args"], "칩")
		_check(
				ResourceLoader.exists(
						"res://assets/pixel/icons/%s.png" % str(chip["icon"]).replace(":", "/")
				),
				"칩 그림 " + str(chip["icon"])
		)
	_free(bm)
	# 신화 설명과 시그니처 설명은 같은 값을 쓴다.
	for pair: Array in [
		["greek", "hubris"],
		["daoist", "yin_yang"],
		["japanese", "kekkai"],
		["buddhist", "karma"],
	]:
		_same(Signatures.desc_args(pair[0]), Signatures.desc_args(pair[1]), pair[0] + " 설명 값")
		for sig: String in pair:
			_text(Signatures.desc_key(sig), Signatures.desc_args(sig), "시그니처")
	var strength := str(TranslationServer.translate("status.strength.name"))
	_same(
			[
				Signatures.desc_args("greek"),
				Signatures.desc_args("daoist"),
				Signatures.desc_args("japanese"),
				Signatures.desc_args("buddhist"),
			],
			[[15, strength, 1, 3, 5], [50, 25, 50], [2], [25]],
			"시그니처 설명 값"
	)
