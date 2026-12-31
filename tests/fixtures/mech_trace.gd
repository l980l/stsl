extends RefCounted
# 고정 시드로 실제 조우를 정해진 카드 순서로 돌리고 영웅 차례마다 전투 상태를 한 줄씩 적는다.
# 장치를 붙이기 전과 후의 기록을 비교해 "전투가 한 군데도 안 바뀌었다"를 확인하는 데 쓴다.
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Hero := preload("res://resources/hero_resource.gd")
const CardCatalog := preload("res://resources/card_catalog.gd")
const DIR := "res://resources/enemies/%s/%s_%s.gd"
const HEROES := ["genghis_khan", "yi_sun_sin", "cleopatra"]
const TURN_LIMIT := 45

# [신화, 파일, 팩토리들, 시드]
const CASES := [
	["greek", "normals", ["cyclops", "chimera_cub", "hydra_head"], 11],
	["egyptian", "normals", ["clay_soldier", "clay_soldier", "sand_ifrit"], 12],
	["norse", "normals", ["draugr", "berserker"], 13],
	["buddhist", "normals", ["vajrapani"], 14],
	["daoist", "normals", ["hermit_ghost"], 15],
	["japanese", "normals", ["gashadokuro"], 16],
	["greek", "act1", ["hydra"], 17],
	["greek", "act3", ["kronos"], 18],
]


static func enemies(case: Array) -> Array:
	var module: GDScript = load(DIR % [case[0], case[0], case[1]])
	var out: Array = []
	for factory: String in case[2]:
		out.append(module.call(factory, null))
	return out


# prepare(적 배열): 전투 시작 전에 적을 고칠 기회 (장치 붙이기).
static func run(case: Array, prepare: Callable = Callable()) -> PackedStringArray:
	seed(int(case[3]))
	var bm: Variant = BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	for id: String in HEROES:
		var hero := Hero.new()
		hero.hero_id = id
		hero.max_hp = 1000
		bm.team_mgr.add_hero(hero)
	for card in CardCatalog.get_all_cards():
		if card.owner_id in HEROES:
			bm.deck_mgr.add_card_to_deck(card.duplicate(true))
	var pack := enemies(case)
	for enemy in pack:
		enemy.max_hp *= 3  # 페이즈·소환·충전까지 지나가도록 오래 끈다
	if prepare.is_valid():
		prepare.call(pack)
	var log: PackedStringArray = []
	bm.enemy_damaged.connect(
			func(i: int, amount: int, kind: String, crit: bool) -> void: log.append(
					"e%d -%d %s %s" % [i, amount, kind, crit]
			)
	)
	bm.hero_damaged.connect(
			func(id: String, amount: int, kind: String, crit: bool) -> void: log.append(
					"%s -%d %s %s" % [id, amount, kind, crit]
			)
	)
	bm.enemy_died.connect(func(i: int) -> void: log.append("e%d died" % i))
	bm.status_applied.connect(
			func(target: String, kind: String, stacks: int) -> void: log.append(
					"%s %s %d" % [target, kind, stacks]
			)
	)
	bm.setup_battle(pack)
	bm.start_player_turn()
	var turns := 0
	while bm.is_battle_active and bm.is_player_turn and turns < TURN_LIMIT:
		turns += 1
		_play_hand(bm)
		log.append(_snapshot(bm))
		if bm.is_battle_active:
			bm.end_player_turn()
	log.append("end %s %d" % [bm.is_battle_active, turns])
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()
	return log


static func _play_hand(bm) -> void:
	var hid: String = bm.get_current_hero_id()
	for _guard in range(30):
		if bm._pending_discard_pick.size() > 0:
			var hand: Array = bm.deck_mgr.get_hand(bm.get_pending_discard_owner())
			if hand.is_empty():
				return
			bm.resolve_pending_discard_pick(hand[0])
			continue
		var target := -1
		for i in range(bm.get_enemy_count()):
			if bm.is_enemy_alive(i):
				target = i
				break
		if target < 0 or not bm.is_battle_active:
			return
		var played := false
		for card in bm.deck_mgr.get_hand(hid).duplicate():
			if bm.play_card(card, target, hid):
				played = true
				break
		if not played:
			return


static func _snapshot(bm) -> String:
	var hp := {}
	for hero in bm.team_mgr.heroes:
		hp[hero.hero_id] = bm.team_mgr.get_current_hp(hero.hero_id)
	var shown: Array = []
	for i in range(bm.get_enemy_count()):
		for intent in bm.get_enemy_current_intents(i):
			shown.append(bm.get_intent_display_damage(i, intent))
	return JSON.stringify(
			[
				bm.turn_count,
				bm._enemy_hp,
				bm._enemy_block,
				bm._enemy_status,
				bm._enemy_intent_index,
				bm._enemy_phase,
				hp,
				bm._hero_block,
				bm._hero_status,
				bm._turn_queue_at,
				bm._active_powers,
				shown,
			]
	)
