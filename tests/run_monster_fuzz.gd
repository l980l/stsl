extends SceneTree
# 무작위 전투 검사: 여섯 신화의 일반 조우·변형·엘리트(호위 포함)·보스를 고정 시드의 무작위 카드로 끝까지 돌린다.
# 조우마다 여럿이 한 판(인원은 1~3명을 돌아가며), 혼자서 한 판 — 혼자일 때 의도 숫자와 실제 피해를 견준다.
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Packs := preload("res://resources/enemies/escort_packs.gd")
const Counters := preload("res://resources/enemies/elite_counters.gd")
const Monsters := preload("res://resources/monster_catalog.gd")
const SEED := 20261226
const TURN_LIMIT := 400
const TEAMS := [
	["musashi", "cleopatra", "yi_sun_sin"],
	["cleopatra", "genghis_khan"],
	["napoleon", "genghis_khan", "joan_of_arc"],
	["musashi", "joan_of_arc"],
]
const SOLO := ["musashi", "genghis_khan", "joan_of_arc", "napoleon", "cleopatra", "yi_sun_sin"]
const RULES := {
	"end": "%d차례 안에 끝난다" % TURN_LIMIT, "slots": "적이 6마리를 넘지 않는다", "signal": "승패 신호가 한 번만",
	"dead_turn": "죽은 영웅의 차례가 없다", "stolen": "빼앗긴 카드가 모두 돌아온다", "number": "의도 숫자가 실제 피해와 같다",
}

var passed := 0
var failed := 0
var fights := 0
var compared := 0


# 적 차례마다 그 직전에 보인 의도 숫자와, 그 적이 영웅에게 보낸 피해(영웅 쪽 배율·방어 앞)를 적는다.
class Watched extends "res://autoload/battle_manager.gd":
	var hits: Array = []
	var wrong: Array = []
	var compared: int = 0

	func _deal_damage_to_hero(
			hero_id: String,
			incoming_amount: float,
			damage_type: String = "",
			is_crit: bool = false,
			from_enemy_index: int = -1,
			action_block: Dictionary = {},
			leave_alive: bool = false
	) -> void:
		if from_enemy_index >= 0:
			hits.append([from_enemy_index, int(incoming_amount)])
		super(
				hero_id,
				incoming_amount,
				damage_type,
				is_crit,
				from_enemy_index,
				action_block,
				leave_alive
		)

	func _run_one_enemy_turn(i: int, legacy: bool = false) -> void:
		var shown := _shown(i)
		hits.clear()
		await super(i, legacy)
		# 전투가 그 차례에 끝났으면 뒤의 공격이 나가지 않았을 수 있다.
		if shown.has(-1) or not is_battle_active or not _enemy_alive[i]:
			return
		compared += 1
		var dealt: Array = hits.filter(
				func(hit: Array) -> bool: return hit[0] == i
		).map(func(hit: Array) -> int: return hit[1])
		if dealt != shown:
			wrong.append("%s 표시 %s 실제 %s" % [_enemies[i].enemy_name, shown, dealt])

	# 이번 차례에 나갈 공격의 숫자들. 견줄 수 없는 차례면 [-1].
	func _shown(i: int) -> Array:
		if not is_battle_active or not _enemy_alive[i]:
			return [-1]
		var status: Dictionary = _enemy_status[i]
		# 행동하지 않거나, 차례 시작의 독으로 달라지거나, 두 번 행동하는 차례
		for key: String in ["stun", "enthrall", "poison_dmg", "double_action"]:
			if status.get(key, 0) > 0:
				return [-1]
		if int(mech_state(i, "doom").get("left", 9)) <= 1:  # 의도와 따로 알리는 선고 피해
			return [-1]
		var out: Array = []
		for intent: Resource in get_enemy_current_intents(i):
			var info: Dictionary = mech_intent_info(i, intent)
			# 흉내(MIMIC)는 내가 준 피해의 비율이라 원래 숫자를 적지 않는다.
			if info.get("hidden", false) or intent.action_type == IntentRes.ActionType.MIMIC:
				return [-1]
			if intent.action_type == IntentRes.ActionType.ATTACK:
				out.append(int(info.get("number", get_intent_display_damage(i, intent))))
		return out


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: monster fuzz " + label)


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var start := Time.get_ticks_msec()
	var at := 0
	for myth: String in Monsters.MYTH_ORDER:
		var normals: GDScript = Monsters._NORMALS[myth]
		var packs: Array = normals.encounters() + normals.encounter_variants().map(
				func(v: Dictionary) -> Array: return v["pack"]
		)
		for pack: Array in packs:
			for team: Array in [TEAMS[at % TEAMS.size()], [SOLO[at % SOLO.size()]]]:
				_fight(
						"%s %s" % [myth, "+".join(pack)],
						pack.map(func(id: String) -> Resource: return normals.call(id, null)),
						team
				)
			at += 1
		for act: GDScript in Monsters._ACTS[myth]:
			for main: String in act.elites() + [act.boss()]:
				for team: Array in [TEAMS[at % TEAMS.size()], [SOLO[at % SOLO.size()]]]:
					var boss: Resource = act.call(main, null)
					if main != act.boss():
						Counters.fit_party(boss, team.size())
					_fight(
							"%s %s" % [myth, main],
							[boss] + Packs.build(act, normals, main, boss, team.size()),
							team
					)
				at += 1
	_check(compared > 500, "의도 숫자를 견준 차례가 충분하다 — %d" % compared)
	print(
			"무작위 전투 %d판, 의도 비교 %d차례, %.1f초" % [
				fights,
				compared,
				(Time.get_ticks_msec() - start) / 1000.0,
			]
	)
	print("Monster fuzz: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func _battle(enemies: Array, ids: Array) -> Object:
	var bm := Watched.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for id: String in ids:
		var hero := Hero.new()
		hero.hero_id = id
		# 일찍 지는 판과 뒤 페이즈까지 가는 판
		hero.max_hp = [80, 300].pick_random() * (3 if ids.size() == 1 else 1)
		bm.team_mgr.add_hero(hero)
		var cards: GDScript = load("res://resources/cards/cards_%s.gd" % id)
		var extra: Array = cards.pool()
		extra.shuffle()
		for card: Resource in cards.starter_deck() + extra.slice(0, 14):
			bm.deck_mgr.add_card_to_deck(card)
	bm.setup_battle(enemies)
	return bm


# 화면이 하듯 모든 표시를 읽는다. 읽기만으로 오류가 나거나 상태가 바뀌면 안 된다.
func _read(bm: Object) -> void:
	for i in range(bm.get_enemy_count()):
		bm.mech_enemy_readouts(i)
		if bm.is_enemy_alive(i):
			for intent: Resource in bm.get_enemy_current_intents(i):
				bm.mech_intent_info(i, intent)
				bm.get_intent_display_damage(i, intent)
	for hero: Resource in bm.team_mgr.heroes:
		bm.mech_hero_readouts(hero.hero_id)


func _answer_discard(bm: Object) -> void:
	while not bm._pending_discard_pick.is_empty():
		var hand: Array = bm.deck_mgr.get_hand(bm.get_pending_discard_owner())
		bm.resolve_pending_discard_pick(null if hand.is_empty() else hand[0])


func _fight(title: String, enemies: Array, team: Array) -> void:
	seed(hash([SEED, title, team]))
	fights += 1
	var bm := _battle(enemies, team)
	var ends: Array = []
	var stolen: Dictionary = {}
	var broken: Dictionary = {}  # RULES 의 이름 → 자세한 내용
	bm.battle_won.connect(func() -> void: ends.append("won"))
	bm.battle_lost.connect(func() -> void: ends.append("lost"))
	bm.mech_changed.connect(func(_who: String) -> void: _read(bm))
	bm.turn_started.connect(func(_actor: String) -> void:
		for card: Resource in bm._enemy_stolen_cards:
			stolen[card] = true)
	bm.start_player_turn()
	var turns := 0
	while bm.is_battle_active and turns < TURN_LIMIT:
		turns += 1
		var id: String = bm.get_current_hero_id()
		if not bm.is_player_turn or not bm.team_mgr.is_alive(id):
			broken["dead_turn"] = "%s(%s)" % [id, bm._current_actor_id]
			break
		_play_turn(bm, id)
	if bm.is_battle_active:
		broken["end"] = "%d차례, 적 체력 %s" % [turns, bm._enemy_hp]
	elif ends.size() != 1:
		broken["signal"] = str(ends)
	else:
		var deck: Array = bm.deck_mgr.get_full_deck()
		var lost: Array = stolen.keys().filter(
				func(card: Resource) -> bool: return card not in deck
		)
		if not lost.is_empty() or not bm._enemy_stolen_cards.is_empty():
			broken["stolen"] = "%d장" % (lost.size() + bm._enemy_stolen_cards.size())
	if bm.get_enemy_count() > BM.MECH_MAX_ENEMIES:
		broken["slots"] = "%d마리" % bm.get_enemy_count()
	if team.size() == 1:
		compared += bm.compared
		if not bm.wrong.is_empty():
			broken["number"] = "%d번, 처음 %s" % [bm.wrong.size(), bm.wrong[0]]
	for rule: String in RULES:
		_check(
				not broken.has(rule),
				"%s %s: %s — %s" % [title, team, RULES[rule], broken.get(rule, "")]
		)
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _play_turn(bm: Object, id: String) -> void:
	_read(bm)
	var hand: Array = bm.deck_mgr.get_hand(id).duplicate()
	hand.shuffle()
	for card: Resource in hand:
		var living: Array = range(bm.get_enemy_count()).filter(
				func(i: int) -> bool: return bm.is_enemy_alive(i)
		)
		if not bm.is_battle_active or living.is_empty():
			return
		bm.play_card(card, living.pick_random(), id)
		_answer_discard(bm)
	if not bm.is_battle_active:
		return
	for i in range(bm.get_enemy_count()):
		if bm.is_enemy_alive(i) and randf() < 0.08:
			var status: String = ["stun", "enthrall", "weak", "vulnerable", "poison"].pick_random()
			# 씬 트리 밖에서는 기절이 2 이상이면 기존 타이머가 오류를 낸다.
			if status not in ["stun", "enthrall"] or bm._enemy_status[i].get(status, 0) == 0:
				bm._apply_status_to_enemy(i, status, 1 if status in ["stun", "enthrall"] else 2)
	if randf() < 0.05:
		bm._apply_status_to_hero(id, "counter_pending", 1)
	if bm.is_player_turn:
		bm.end_player_turn()
