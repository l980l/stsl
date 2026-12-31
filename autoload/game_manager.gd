  # autoload/game_manager.gd
class_name GameManagerClass
extends Node

signal state_changed(new_state: GameState)
signal gold_changed(new_gold: int)
signal relic_added(relic: Resource)
signal run_started()
signal node_entered(node_id: int)
signal run_ended(won: bool)

enum GameState { MAP, BATTLE, CARD_PICK, EVENT, SHOP, REST, GAME_OVER, CARD_UPGRADE, HERO_RECRUIT }

const CardUpgrade := preload("res://autoload/run/card_upgrade.gd")
const Difficulty := preload("res://autoload/run/difficulty.gd")
const EncounterPicker := preload("res://autoload/run/encounter_picker.gd")
const EnemyFactory := preload("res://autoload/run/enemy_factory.gd")
const EventPool := preload("res://autoload/run/event_pool.gd")
const RelicEffects := preload("res://autoload/run/relic_effects.gd")
const RunRewards := preload("res://autoload/run/run_rewards.gd")
const RelicData := preload("res://resources/relics/relics.gd")
const EnemySmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")
const MapNodeRes := preload("res://resources/map_node_resource.gd")

const STATE_SCENES := {
	GameState.MAP: "res://scenes/map/map_scene.tscn",
	GameState.BATTLE: "res://scenes/battle/battle_scene.tscn",
	GameState.CARD_PICK: "res://scenes/card_pick/card_pick_scene.tscn",
	GameState.EVENT: "res://scenes/event/event_scene.tscn",
	GameState.SHOP: "res://scenes/shop/shop_scene.tscn",
	GameState.REST: "res://scenes/rest/rest_scene.tscn",
	GameState.GAME_OVER: "res://scenes/game_over/game_over_scene.tscn",
	GameState.CARD_UPGRADE: "res://scenes/card_upgrade/card_upgrade_scene.tscn",
	GameState.HERO_RECRUIT: "res://scenes/hero_select/hero_select_scene.tscn",
}
const MAX_CHAPTERS: int = 2
const MAX_ACTS: int = 3
# 이 층부터 아직 혼자면 휴식처에서 동료를 맞을 수 있다(2026-12-25 사용자 결정).
# 봇 기록에서 혼자 1~6단계 전투는 거의 지지 않고 7단계부터 절반 가까이 졌다.
const REST_RECRUIT_FLOOR := 6
const CHAPTER_CLEAR_SCENE := "res://scenes/chapter_clear/chapter_clear_scene.tscn"

var current_state: GameState = GameState.MAP
var current_floor: int = 0
var current_chapter: int = 1
var current_act: int = 1
var difficulty: int = 0  # 이번 판의 난이도. 0은 기본
var gold: int = 0
var relics: Array = []
var run_won: bool = false
# "점점 강해지는" 렐릭용 런 누적 카운터
var battles_completed: int = 0
var enemies_killed_this_run: int = 0
var last_battle_enemies: Array[String] = []  # 마지막 전투 상대의 이름 키. 패배 결과 화면이 보여 준다
var act_mythologies: Array[String] = []
var encounters := EncounterPicker.new()

# 스토리 오버레이 transient 가드 (비저장 — 게임 실행 단위)
var _awakening_shown_run: bool = false  # 런당 각성 라인 1회
var _realm_intro_act: int = -1  # act 변경 시 신역 진입 라인 1회
var _story_last_idx: Dictionary = {}  # surface → 마지막 에버그린 인덱스 (직전 반복 회피)

# ── Plan 04: 런 스테이트 ──────────────────────────────
var run_map: Array = []  # Array[MapNodeResource]
var available_node_ids: Array = []  # 현재 클릭 가능한 노드 ID 목록
var current_node_id: int = -1
var pending_enemies: Array = []  # 다음 배틀 적 데이터
var card_rewards: Array = []  # 다음 카드 보상 목록
var pending_event: Resource = null  # 현재 이벤트 데이터 (EventResource)
# 이벤트가 트리거한 전투 — 승리 시 자동 적용할 추가 보상 (Dictionary 또는 빈 값)
# {effect_type: int, value: int, card_id: String}
var pending_event_battle_reward: Dictionary = {}
var card_rewards_pick_count: int = 1  # 카드픽 화면에서 선택 가능한 카드 수
var pending_boss_upgrade: bool = false  # 보스 후 카드 강화 대기 여부
var pending_boss_recruit: bool = false  # 보스 후 영웅 영입 대기 여부 (Act1 한정)
# 1막의 두 번째 영웅은 첫 ELITE 승리나 휴식처(can_recruit_at_rest) 가운데 먼저 오는 쪽에서 한 번만 온다.
var first_elite_recruit_pending: bool = false  # 영입 화면 대기 (run 내 1회)
var first_elite_recruit_done: bool = false  # 영입 완료 여부 (run 내 1회 제한, 저장됨)
var _last_boss_enemy_id: String = ""  # 직전 보스 enemy_id (해금 훅용)
# 보상 씬 TALLY 표시용 — complete_battle에서 채워짐
var last_battle_turns: int = 0
var last_battle_damage: int = 0
var last_battle_gold: int = 0
var last_battle_toll: int = 0  # 카론에게 뱃삯으로 잃은 금화
# ─────────────────────────────────────────────────────

# 튜토리얼 상태 — 빈 문자열이면 일반 전투
var tutorial_lesson_id: String = ""
# 디버그 시범 전투(Space+1·2)로 시작한 연습 판 — 저장된 판을 덮어쓰지도 지우지도 않는다
var practice_run := false

# 테스트 주입용 (production은 항상 null) — RefCounted 테스트에서 SceneTree에
# 매니저 등록 없이 의존성 제공하기 위한 hook.
var _test_tm_override: Object = null
var _test_dm_override: Object = null
var _test_bm_override: Object = null


# SceneTree 밖에서 실행되는 단위 테스트에서도 root 경로 조회 오류를 내지 않는 autoload 접근.
func _get_autoload(manager_name: String) -> Node:
	var ml := Engine.get_main_loop()
	if ml and ml.root:
		return ml.root.get_node_or_null(manager_name)
	return null


func _get_tm() -> Object:
	return _test_tm_override if _test_tm_override else _get_autoload("TeamManager")


func _get_dm() -> Object:
	return _test_dm_override if _test_dm_override else _get_autoload("DeckManager")


func _get_bm() -> Object:
	return _test_bm_override if _test_bm_override else _get_autoload("BattleManager")


func change_state(new_state: GameState) -> void:
	current_state = new_state
	state_changed.emit(new_state)


func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit(gold)


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


func add_relic(relic: Resource) -> void:
	relics.append(relic)
	relic_added.emit(relic)
	# 도감 — 렐릭 획득(보유) 기록
	if relic != null and relic.relic_name != "":
		var pm := _get_autoload("ProgressManager")
		if pm != null:
			pm.discover_relic(relic.relic_name)
	# PASSIVE 렐릭은 즉시 1회 적용 (영구 효과). trigger_relics(PASSIVE) 호출은
	# 기존 보유 PASSIVE 렐릭까지 재적용하므로 방금 추가한 relic만 직접 호출.
	if relic.trigger == RelicResource.TriggerType.PASSIVE:
		RelicEffects.apply(relic, relic.value, {}, _relic_scope())


func has_relic(relic_name: String) -> bool:
	for r in relics:
		if r.relic_name == relic_name:
			return true
	return false


func reset() -> void:
	current_state = GameState.MAP
	current_floor = 0
	current_act = 1
	difficulty = 0
	gold = 0
	# 튜토리얼 상태 누수 방지 (런 시작 시 항상 비튜토리얼로 출발)
	tutorial_lesson_id = ""
	practice_run = false
	relics.clear()
	battles_completed = 0
	enemies_killed_this_run = 0
	encounters.clear()
	run_map.clear()
	available_node_ids.clear()
	current_node_id = -1
	pending_enemies.clear()
	card_rewards.clear()
	pending_event = null
	pending_event_battle_reward = {}
	run_won = false
	card_rewards_pick_count = 1
	pending_boss_upgrade = false
	pending_boss_recruit = false
	first_elite_recruit_pending = false
	first_elite_recruit_done = false
	_shuffle_mythologies()


# ── Plan 04: 런 관리 ──────────────────────────────────

func start_run(initial_hero_id: String = "napoleon", chapter: int = 1, practice := false) -> void:
	current_chapter = chapter
	reset()
	practice_run = practice
	var progress := _get_autoload("ProgressManager")
	if progress and not practice:
		difficulty = progress.difficulty_selected

	var tm := _get_tm()
	if tm:
		tm.clear()
	var dm := _get_dm()
	if dm:
		dm.clear()

	# 초기 영웅 생성 및 추가
	var hero := _make_hero_by_id(initial_hero_id)
	if tm:
		tm.add_hero(hero)

	# 초기 덱 생성
	add_starter_deck(hero)

	# 맵 생성
	_generate_map()
	# 스토리: 런(각성) 카운트 증가 + 오버레이 가드 리셋
	var _pm: Variant = _get_autoload("ProgressManager")
	if _pm and not practice:
		_pm.increment_run_count()
	_awakening_shown_run = false
	_realm_intro_act = -1
	run_started.emit()


func _make_hero_by_id(hero_id: String) -> Resource:
	return HeroRegistry.make_hero(hero_id)


# 튜토리얼 레슨 시작 — 영웅·덱·적은 레슨 파일이 정한다 (scenes/tutorial/lessons.gd).
func start_tutorial(lesson_id: String) -> void:
	var lessons: GDScript = load("res://scenes/tutorial/lessons.gd")
	if not lessons.has(lesson_id):
		return
	var lesson: GDScript = lessons.script_of(lesson_id)
	reset()
	var tm := _get_tm()
	if tm:
		tm.clear()
	var dm := _get_dm()
	if dm:
		dm.clear()
	var decks: Dictionary = lesson.decks()
	for hero_id: String in decks:
		if tm:
			tm.add_hero(_make_hero_by_id(hero_id))
		if dm:
			for card in decks[hero_id]:
				dm.add_card_to_deck(card)
	pending_enemies = [lesson.enemy()]
	act_mythologies = [lesson.mythology()]
	tutorial_lesson_id = lesson_id
	_go(GameState.BATTLE)


# 스토리 라인 i18n 키 선택 — 풀 하이브리드(포화 없음):
#   awakening 첫 런 → .first / 4런+ 낮은 확률 → .deepN / 그 외 → 에버그린 .eN 랜덤(직전 반복 회피)
func pick_story_key(surface: String) -> String:
	var pm: Variant = _get_autoload("ProgressManager")
	var rc: int = pm.run_count if pm else 1
	if surface == "awakening" and rc <= 1:
		return "story.awakening.first"
	var deep_n: int = {"awakening": 2, "reanchor": 2}.get(surface, 0)
	if deep_n > 0 and rc >= 4 and randf() < 0.18:
		return "story.%s.deep%d" % [surface, randi() % deep_n + 1]
	var ever_n: int = {"awakening": 6, "reanchor": 6, "cyclewin": 5}.get(surface, 1)
	var idx: int = randi() % ever_n
	if ever_n > 1 and idx == int(_story_last_idx.get(surface, -1)):
		idx = (idx + 1) % ever_n
	_story_last_idx[surface] = idx
	return "story.%s.e%d" % [surface, idx + 1]


# 각성 문장은 1막에서 런당 한 번만 보여 준다. 보여 줄 차례면 true.
func claim_awakening_line() -> bool:
	if current_act != 1 or _awakening_shown_run:
		return false
	_awakening_shown_run = true
	return true


# 신역 진입 문장은 막이 바뀔 때 한 번만 보여 준다. 보여 줄 차례면 true.
func claim_realm_intro() -> bool:
	if current_act == _realm_intro_act:
		return false
	_realm_intro_act = current_act
	return true


# act_mythologies[i] 는 i+1막의 신화다.
func _shuffle_mythologies() -> void:
	act_mythologies = EnemyFactory.chapter_mythologies(current_chapter)
	act_mythologies.shuffle()


func _generate_map() -> void:
	run_map = MapGenerator.generate(current_act)
	available_node_ids = []
	for node in run_map:
		if node.floor_num == 0:
			available_node_ids.append(node.node_id)


func _party() -> Array:
	var tm := _get_tm()
	return tm.heroes if tm != null else []


# 상태를 바꾸고 그 상태의 화면으로 옮긴다.
func _go(state: GameState) -> void:
	change_state(state)
	request_scene(STATE_SCENES[state])


func enter_node(node_id: int) -> void:
	if node_id not in available_node_ids:
		return
	var node: Resource = run_map[node_id]
	node.visited = true
	current_node_id = node_id
	current_floor = node.floor_num
	node_entered.emit(node_id)

	match node.room_type:
		MapNodeRes.RoomType.BATTLE, MapNodeRes.RoomType.ELITE, MapNodeRes.RoomType.BOSS:
			pending_enemies = _make_enemies_for_node(node)
			_last_boss_enemy_id = ""
			if node.room_type == MapNodeRes.RoomType.BOSS and pending_enemies.size() > 0:
				_last_boss_enemy_id = pending_enemies[0].enemy_name
			_go(GameState.BATTLE)
		MapNodeRes.RoomType.REST:
			_go(GameState.REST)
		MapNodeRes.RoomType.EVENT:
			pending_event = _get_random_event()
			_go(GameState.EVENT)
		MapNodeRes.RoomType.SHOP:
			_go(GameState.SHOP)
		MapNodeRes.RoomType.SECRET:
			_resolve_secret_room()


func complete_battle(won: bool) -> void:
	last_battle_enemies.clear()
	for enemy in pending_enemies:
		last_battle_enemies.append(enemy.enemy_name)
	pending_enemies.clear()
	var bm := _get_bm()
	if bm:  # 진 전투에서 쓰러뜨린 적도 결과 화면에 센다
		enemies_killed_this_run += _count_kills(bm)
	if not won:
		_lose_run()
		return
	# BattleManager 통계 캡처 (씬 전환 전)
	last_battle_turns = int(bm.turn_count) if bm else 0
	last_battle_damage = int(bm.damage_taken_this_battle) if bm else 0
	last_battle_gold = 0
	last_battle_toll = _toll_lost(bm) if bm else 0
	# 런 카운터 누적 — "점점 강해지는" 렐릭용
	battles_completed += 1
	# 이벤트 트리거 전투의 추가 보상 (있다면) — 카드 보상 전에 즉시 적용
	_apply_event_battle_reward()
	card_rewards = _generate_card_rewards()
	if current_node_id >= 0 and current_node_id < run_map.size():
		_grant_room_reward(run_map[current_node_id].room_type)
	_go(GameState.CARD_PICK)


func _count_kills(bm: Object) -> int:
	var kills := 0
	for i in range(bm._enemy_alive.size()):
		if not bm._enemy_alive[i] and not bm._mech_is_gone(i):  # 떠난 적은 처치가 아니다
			kills += 1
	return kills


# 룸 타입별 카드 보상 수량, 골드, 유물
func _grant_room_reward(room_type: int) -> void:
	card_rewards_pick_count = 1
	match room_type:
		MapNodeRes.RoomType.ELITE:
			card_rewards_pick_count = 2
			_grant_battle_gold(randi_range(20, 25))
			_on_elite_defeated()
		MapNodeRes.RoomType.BOSS:
			card_rewards_pick_count = 2
			_grant_battle_gold(40)
			_grant_random_relic()
			_record_boss_kill()
		MapNodeRes.RoomType.SECRET:
			# 비밀 전투 보상: 기본 카드 픽 + 유물 1개
			_grant_random_relic()
		_:
			_grant_battle_gold(randi_range(10, 15))


func _grant_battle_gold(amount: int) -> void:
	last_battle_gold = amount
	add_gold(amount)


func _grant_random_relic() -> void:
	var relic := get_random_relic()
	if relic:
		add_relic(relic)


func _on_elite_defeated() -> void:
	var pm := _get_autoload("ProgressManager")
	if pm:
		pm.increment_flag("elite_kills_total")
		pm.check_unlock_conditions()
	# 첫 ELITE 클리어 — Act1 안에서 두 번째 영웅 영입 trigger (run 내 1회).
	# team 이 이미 3인이거나 풀이 비면 skip.
	if first_elite_recruit_done or current_act != 1:
		return
	if not _recruit_hero_pool().is_empty():
		first_elite_recruit_pending = true


func _record_boss_kill() -> void:
	var pm := _get_autoload("ProgressManager")
	if pm and _last_boss_enemy_id != "":
		pm.set_flag("kill_boss:" + _last_boss_enemy_id)
		pm.check_unlock_conditions()


func _lose_run() -> void:
	run_won = false
	run_ended.emit(false)
	var saves := _get_autoload("SaveManager")
	if saves:
		saves.clear_save()
	_go(GameState.GAME_OVER)


# 뱃삯 장치가 전투 끝에 적어 둔 값. 다음 전투를 준비하면 지워지므로 전투를 마칠 때 읽는다.
func _toll_lost(bm: Object) -> int:
	var lost := 0
	for i in range(bm.get_enemy_count()):
		if bm.mech_has(i, "ferry_toll"):
			lost += int(bm.mech_state(i, "ferry_toll").get("loss", 0))
	return lost


func complete_card_pick() -> void:
	card_rewards.clear()
	# current_node_id 유효성 검증 (디버그 메뉴 진입 등으로 -1인 경우 run_map[-1]이
	# 마지막 노드=보스를 가리켜 act 종료가 잘못 발동하는 버그 방지)
	if current_node_id < 0 or current_node_id >= run_map.size():
		_go(GameState.MAP)
		return
	var node: Resource = run_map[current_node_id]
	_advance_nodes_from(current_node_id)
	if node.room_type == MapNodeRes.RoomType.BOSS:
		# 보스 승리: 카드 강화 1회 후 게임 오버(승)
		pending_boss_upgrade = true
		_go(GameState.CARD_UPGRADE)
		return
	# 첫 ELITE 클리어 후 카드 픽 완료 → 영웅 영입 진입 (run 내 1회).
	# flag clear 는 complete_hero_recruit 에서 처리 (hero_select_scene UI 분기용).
	if first_elite_recruit_pending and not first_elite_recruit_done:
		_go(GameState.HERO_RECRUIT)
		return
	_go(GameState.MAP)


func complete_shop() -> void:
	_advance_nodes_from(current_node_id)
	_go(GameState.MAP)


func recruit_random_hero() -> void:
	var pool := _recruit_hero_pool()
	if pool.is_empty():
		return
	var hero: Resource = pool[randi() % pool.size()]
	var tm := _get_tm()
	if tm:
		tm.add_hero(hero)
	add_starter_deck(hero)


func complete_event() -> void:
	pending_event = null
	if current_node_id >= 0 and current_node_id < run_map.size():
		_advance_nodes_from(current_node_id)
	_go(GameState.MAP)


# 이벤트 선택지 → 전투 트리거. tier 0=일반, 1=엘리트.
# pending_event는 null로 정리 (이벤트 화면은 이미 닫혔음). 보상은 complete_battle 후 적용.
func start_event_battle(tier: int, reward: Dictionary) -> void:
	pending_event = null
	pending_event_battle_reward = reward
	pending_enemies = _make_elite_enemies() if tier >= 1 else _make_normal_enemies()
	EnemyFactory.scale_for_act(pending_enemies, current_act, difficulty)
	_last_boss_enemy_id = ""
	_go(GameState.BATTLE)


func _apply_event_battle_reward() -> void:
	if pending_event_battle_reward.is_empty():
		return
	var ChoiceRes: GDScript = load("res://resources/event_choice_resource.gd")
	var etype: int = int(pending_event_battle_reward.get("effect_type", ChoiceRes.EffectType.NONE))
	var value: int = int(pending_event_battle_reward.get("value", 0))
	var card_id: String = String(pending_event_battle_reward.get("card_id", ""))
	pending_event_battle_reward = {}
	match etype:
		ChoiceRes.EffectType.GOLD:
			add_gold(value)
		ChoiceRes.EffectType.HEAL:
			var tm: Object = _get_tm()
			if tm:
				for hero in tm.heroes:
					tm.heal(hero.hero_id, value)
		ChoiceRes.EffectType.ADD_RELIC:
			_grant_random_relic()
		ChoiceRes.EffectType.ADD_CARD:
			if card_id != "" and ResourceLoader.exists(card_id):
				var card_res: Resource = load(card_id)
				var dm: Object = _get_dm()
				if card_res and dm:
					dm.add_card_to_deck(card_res)
		ChoiceRes.EffectType.DRAW_UP:
			for _i in range(value):
				add_relic(RelicData.sacred_scroll())
		ChoiceRes.EffectType.REMOVE_CARD:
			var dm_rm: Object = _get_dm()
			if dm_rm:
				dm_rm.remove_random_card()
		_:
			pass


func complete_rest() -> void:
	_advance_nodes_from(current_node_id)
	_go(GameState.MAP)


## 엘리트를 늦게 만나는 지도에서 혼자 보스까지 가지 않게, 1막 휴식처가 동료를 내준다.
func can_recruit_at_rest() -> bool:
	if current_act != 1 or current_floor < REST_RECRUIT_FLOOR or first_elite_recruit_done:
		return false
	var tm := _get_tm()
	return tm != null and tm.heroes.size() == 1 and not _recruit_hero_pool().is_empty()


## 회복·강화 대신 고른다. 영웅을 고르면 complete_hero_recruit 가 지도로 돌려보낸다.
func recruit_at_rest() -> void:
	if not can_recruit_at_rest():
		complete_rest()
		return
	_advance_nodes_from(current_node_id)
	first_elite_recruit_pending = true
	_go(GameState.HERO_RECRUIT)


# ── 비밀룸 ─────────────────────────────────────────────

## 4가지 보상 중 랜덤 1개 지급
## 0: 레어 카드 보상  1: 유물 즉시 지급  2: 골드  3: 비밀 전투
func _resolve_secret_room() -> void:
	var roll := randi() % 4
	match roll:
		0:
			# 카드 보상 — 현재 풀에서 3장 추출 후 카드픽 화면으로 이동
			card_rewards = _generate_card_rewards()
			card_rewards_pick_count = 1
			last_battle_toll = 0  # 전투가 없었다 — 지난 뱃삯 문구를 다시 띄우지 않는다
			_go(GameState.CARD_PICK)
		1:
			# 유물 즉시 지급 — 비밀룸은 랜덤 유물 바로 획득
			_grant_random_relic()
			_advance_nodes_from(current_node_id)
			_go(GameState.MAP)
		2:
			# 골드 100~150
			add_gold(randi_range(100, 150))
			_advance_nodes_from(current_node_id)
			_go(GameState.MAP)
		3:
			# 비밀 전투 — 엘리트급 적 1마리, 승리 시 유물 보너스 보장
			pending_enemies = _make_elite_enemies()
			EnemyFactory.scale_for_act(pending_enemies, current_act, difficulty)
			_last_boss_enemy_id = ""
			_go(GameState.BATTLE)


func enter_card_upgrade() -> void:
	_advance_nodes_from(current_node_id)
	_go(GameState.CARD_UPGRADE)


func complete_card_upgrade() -> void:
	if pending_boss_upgrade:
		pending_boss_upgrade = false
		# 보스 영입 — Act1 한정 (Act2·Act3 보스 클리어 후 영입 trigger X).
		# Act1 보스 = 챕터의 마지막 영웅 영입 기회.
		var pool := _recruit_hero_pool()
		if not pool.is_empty() and current_act == 1:
			pending_boss_recruit = true
			_go(GameState.HERO_RECRUIT)
			return
		if current_act < MAX_ACTS:
			start_next_act()
		else:
			win_run()
		return
	_go(GameState.MAP)


func complete_hero_recruit(hero_id: String) -> void:
	# 두 trigger 모두 처리: pending_boss_recruit (Act1 보스 후) / first_elite_recruit_pending (Act1 첫 ELITE
	# 후)
	var was_boss_recruit: bool = pending_boss_recruit
	var was_first_elite_recruit: bool = first_elite_recruit_pending
	pending_boss_recruit = false
	if was_first_elite_recruit:
		first_elite_recruit_pending = false
		first_elite_recruit_done = true
	var tm := _get_tm()
	if tm:
		for h in tm.heroes:
			if h.hero_id == hero_id:
				return
	var hero: Resource = _make_hero_by_id(hero_id)
	if tm:
		tm.add_hero(hero)
	add_starter_deck(hero)
	# 영입 후 다음 흐름: 보스 영입이면 다음 Act 진입, 첫 ELITE 영입이면 맵으로 복귀.
	if was_boss_recruit:
		if current_act < MAX_ACTS:
			start_next_act()
		else:
			win_run()
	else:
		# 첫 ELITE 영입 — Act 진행 중이므로 맵 복귀
		_go(GameState.MAP)


func start_next_act() -> void:
	current_act += 1
	current_floor = 0
	current_node_id = -1
	pending_boss_upgrade = false
	pending_boss_recruit = false
	first_elite_recruit_pending = false
	# first_elite_recruit_done 는 reset 유지 (런 전체에 1회 — Act 진행 후에도 다시 trigger X)
	_generate_map()
	_go(GameState.MAP)


func win_run() -> void:
	run_won = true
	run_ended.emit(true)
	var _sm: Variant = _get_autoload("SaveManager")
	if _sm:
		_sm.clear_save()
	var _pm: Variant = _get_autoload("ProgressManager")
	if _pm:
		_pm.mark_chapter_cleared(current_chapter, difficulty)
		_pm.check_unlock_conditions()
	change_state(GameState.GAME_OVER)
	request_scene(CHAPTER_CLEAR_SCENE)


func upgrade_card(card: Resource) -> void:
	CardUpgrade.apply(card)


func generate_shop_inventory() -> Dictionary:
	return RunRewards.shop_inventory(_party(), relics)


func _advance_nodes_from(node_id: int) -> void:
	var node: Resource = run_map[node_id]
	available_node_ids = node.connections.duplicate()


func _make_normal_enemies() -> Array:
	# 이벤트 전투·단위 테스트처럼 런 초기화 없이 호출되는 경로도 안전하게 처리.
	if current_act < 1 or act_mythologies.size() < current_act:
		_shuffle_mythologies()
	if act_mythologies.size() < current_act:
		push_warning("일반 적 생성용 신화 풀이 비어 있습니다")
		return []
	var myth: String = act_mythologies[current_act - 1]
	var normals: GDScript = EnemyFactory.MYTHOLOGIES[myth]["normals"]
	var packs: Array = normals.encounters()
	var variants: Array = normals.encounter_variants()
	var pack := _pick_weighted_encounter(packs, current_floor, "normal:" + myth, variants)
	return EnemyFactory.make_normals(myth, pack)


func _pick_weighted_encounter(
	packs: Array, floor_idx: int, scope: String = "normal:generic", variants: Array = []
) -> Array:
	return encounters.pick_for_floor(packs, floor_idx, _party().size() == 1, scope, variants)


func _make_enemies_for_node(node: Resource) -> Array:
	var enemies: Array
	match node.room_type:
		MapNodeRes.RoomType.BATTLE:
			enemies = _make_normal_enemies()
		MapNodeRes.RoomType.ELITE:
			enemies = _make_elite_enemies()
		MapNodeRes.RoomType.BOSS:
			enemies = _make_boss_enemies()
		_:
			enemies = []
	EnemyFactory.scale_for_act(enemies, current_act, difficulty)
	if CombatScale.enabled():
		for i in range(enemies.size()):
			enemies[i] = EnemySmallNumbers.convert(enemies[i])
	return enemies


func _make_elite_enemies() -> Array:
	var myth: String = act_mythologies[current_act - 1]
	var elites: Array = EnemyFactory.MYTHOLOGIES[myth]["acts"][current_act - 1].elites()
	if elites.is_empty():
		push_warning("신화 %s Act %d 엘리트 없음 — 일반 전투로 대체" % [myth, current_act])
		return _make_normal_enemies()
	var packs: Array = []
	var weights: Array[float] = []
	for elite_name: String in elites:
		packs.append([elite_name])
		weights.append(1.0)
	var chosen: String = encounters.pick_fresh(packs, weights, "elite:" + myth)[0]
	return EnemyFactory.make_elite(myth, current_act, chosen, _living_hero_count())


# 팀이 없으면(단위 테스트) 0.
func _living_hero_count() -> int:
	var tm := _get_tm()
	return tm.get_living_heroes().size() if tm != null else 0


func _make_boss_enemies() -> Array:
	var myth: String = act_mythologies[current_act - 1]
	return EnemyFactory.make_boss(myth, current_act, _living_hero_count())


func _generate_card_rewards() -> Array:
	return RunRewards.card_choices(_party())


func _recruit_hero_pool() -> Array:
	var tm := _get_tm()
	if tm == null:
		return []
	if tm.heroes.size() >= 3:
		return []
	var existing := []
	for h in tm.heroes:
		existing.append(h.hero_id)
	var pm: Variant = _get_autoload("ProgressManager")
	var pool := []
	for hid in HeroRegistry.all_hero_ids():
		if hid in existing:
			continue
		if pm and not pm.is_hero_unlocked(hid):
			continue
		pool.append(HeroRegistry.make_hero(hid))
	return pool


func add_starter_deck(hero: Resource) -> void:
	var dm := _get_dm()
	if dm == null:
		return
	for card: Resource in CardCatalog.starter_deck_of(hero.hero_id):
		dm.add_card_to_deck(card)


func _get_random_event() -> Resource:
	var myth: String = act_mythologies[current_act - 1]
	return EventPool.pick(myth, current_act, _party().size() >= 3)


# 지금 신화와 막에서 나올 수 있는 이벤트
func current_event_pool() -> Array:
	return EventPool.build(act_mythologies[current_act - 1], current_act)


func to_dict() -> Dictionary:
	return {
		"current_chapter": current_chapter,
		"current_act": current_act,
		"difficulty": difficulty,
		"current_floor": current_floor,
		"act_mythologies": act_mythologies.duplicate(),
		"encounter_history": encounters.to_dict(),
		"gold": gold,
		"battles_completed": battles_completed,
		"enemies_killed_this_run": enemies_killed_this_run,
		"current_node_id": current_node_id,
		"first_elite_recruit_done": first_elite_recruit_done,
		"available_node_ids": available_node_ids.duplicate(),
		"run_map": run_map.map(func(node: Resource) -> Dictionary: return node.to_dict()),
	}


func from_dict(data: Dictionary) -> void:
	tutorial_lesson_id = ""
	practice_run = false
	current_chapter = data.get("current_chapter", 1)
	current_act = data.get("current_act", 1)
	difficulty = Difficulty.clamp_level(int(data.get("difficulty", 0)))
	current_floor = data.get("current_floor", 0)
	act_mythologies.clear()
	var saved_myths: Variant = data.get("act_mythologies", [])
	if saved_myths is Array:
		for myth in saved_myths:
			if EnemyFactory.MYTHOLOGIES.has(str(myth)) and act_mythologies.size() < MAX_ACTS:
				act_mythologies.append(str(myth))
	if act_mythologies.size() < current_act:
		# Historical saves did not contain the mythology order or encounter log.
		_shuffle_mythologies()
	encounters.from_dict(data.get("encounter_history", {}))
	gold = data.get("gold", 0)
	battles_completed = data.get("battles_completed", 0)
	enemies_killed_this_run = data.get("enemies_killed_this_run", 0)
	current_node_id = data.get("current_node_id", -1)
	first_elite_recruit_pending = false
	first_elite_recruit_done = data.get("first_elite_recruit_done", false)
	available_node_ids = data.get("available_node_ids", [])
	run_map.clear()
	for nd in data.get("run_map", []):
		run_map.append(MapNodeRes.from_dict(nd))


func request_scene(path: String) -> void:
	if is_inside_tree():
		# 맵으로 돌아갈 때 저장
		if path == STATE_SCENES[GameState.MAP] and not run_map.is_empty():
			var _sm: Variant = _get_autoload("SaveManager")
			if _sm:
				_sm.save()
		var _st := _get_autoload("SceneTransition")
		if _st:
			_st.go(path)


# ── 릴릭 시스템 ─────────────────────────────────

func get_random_relic() -> Resource:
	return RunRewards.random_relic(_party(), relics)


func get_random_cursed_relic() -> Resource:
	return RunRewards.random_cursed_relic(relics)


func trigger_relics(trigger: int, context: Dictionary = {}) -> void:
	# 본인 영웅 차례 한정 (PLAYER_TURN_START/END) — owner_hero_id 가 있는 렐릭은 그 영웅 차례에만 발동
	var ctx_hero: String = context.get("hero_id", "")
	for relic in relics:
		# 메인 효과
		if relic.trigger == trigger:
			if ctx_hero != "" and relic.owner_hero_id != "" and relic.owner_hero_id != ctx_hero:
				continue
			var effective_value: int = relic.value
			if relic.owner_hero_id == "" or _is_hero_alive(relic.owner_hero_id):
				if relic.owner_hero_id != "":
					effective_value = relic.bonus_value
				RelicEffects.apply(relic, effective_value, context, _relic_scope())
		# 패널티 효과 (저주 렐릭)
		if relic.is_cursed and relic.penalty_trigger == trigger and relic.penalty_value > 0:
			if is_inside_tree():
				RelicEffects.apply_penalty(relic, _relic_scope())


func _relic_scope() -> RelicEffects.Scope:
	var scope := RelicEffects.Scope.new()
	scope.team = _get_tm()
	scope.deck = _get_dm()
	scope.battle = _get_bm()
	scope.battles_won = battles_completed
	scope.kills = enemies_killed_this_run
	return scope


func _is_hero_alive(hero_id: String) -> bool:
	if not is_inside_tree():
		return false
	var tm := _get_tm()
	return tm != null and tm.is_alive(hero_id)
