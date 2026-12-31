# scenes/tutorial/tutorial_coach.gd
# 튜토리얼 진행자. 레슨의 단계를 차례로 보여 주고, 단계마다 쓸 수 있는 카드와 차례 종료를 정한다.
# battle_scene 이 레슨 전투를 시작할 때 자식으로 붙인다. 겉모습은 tutorial_guide.gd 가 맡는다.
#
# 단계 하나(Dictionary):
#   say     번역 키, 또는 (coach) -> 번역 키. 플레이어가 방금 한 일에 맞춰 말을 고를 때 함수를 쓴다
#   values  (coach) -> Dictionary. 말 속의 {이름} 자리에 넣을 지금 전투의 값
#   look    짚어 줄 곳 이름 배열 (_rect_of 참고)
#   do      넘어가는 조건
#     read      화면을 누른다
#     hover     look 에 마우스를 올려 설명을 본 뒤 누른다
#     play      cards 가운데 times 장(기본 1)을 쓴다. 다른 카드는 잠긴다
#     end_turn  차례를 끝낸다. 카드는 잠긴다
#     turn      카드를 마음대로 쓰고 차례를 끝낸다
#     win       이길 때까지 마음대로 싸운다
extends Node

signal step_shown(index: int)

const Lessons := preload("res://scenes/tutorial/lessons.gd")
const Guide := preload("res://scenes/tutorial/tutorial_guide.gd")
const Result := preload("res://scenes/tutorial/tutorial_result.gd")
const ConfirmPopup := preload("res://scenes/ui/confirm_popup.gd")
const SELECT_SCENE := "res://scenes/tutorial/tutorial_select_scene.tscn"

const SETTLE := 0.5  # 차례가 바뀌거나 카드를 쓴 뒤 카메라가 자리를 잡을 때까지
const HOVER_TIME := 0.7
const WIN_PAUSE := 1.5

var battle: Node = null
var lesson_id := ""
var lesson: GDScript
var steps: Array = []
var index := -1
var guide: Guide

# 말에 넣을 기록
var played: Array[String] = []  # 이번 레슨에서 쓴 카드 이름
var last_turn: Array[String] = []  # 직전 내 차례에 쓴 카드 이름
var last_turn_damage := 0
var dealt := 0  # 이번 차례에 카드로 준 피해
var dealt_base := 0  # 상태 효과가 없었다면 주었을 피해

var _this_turn: Array[String] = []
var _enemy_hit := 0
var _decks: Dictionary = {}
var _hands: Dictionary = {}
var _names: Array = []
var _done := 0  # play 단계에서 쓴 장수
var _hovered := 0.0
var _shown := false
var _wait := SETTLE
var _camera_moving := false
var _placed_view := Transform2D.IDENTITY  # 말 상자를 놓을 때의 카메라 자리와 배율
var _turn_over := false
var _over := false


static func attach(to: Node, id: String) -> Node:
	var coach: Node = new()
	coach.battle = to
	coach.lesson_id = id
	to.add_child(coach)
	return coach


func _ready() -> void:
	lesson = Lessons.script_of(lesson_id)
	steps = lesson.steps()
	_hands = lesson.hands().duplicate(true)
	for hero in TeamManager.heroes:
		var cards: Array = DeckManager.get_full_deck().filter(
				func(c: Resource) -> bool: return c.owner_id == hero.hero_id
		)
		_decks[hero.hero_id] = cards
		_names.append_array(cards.map(func(c: Resource) -> String: return c.card_name))
		_deal_next(hero.hero_id)

	guide = Guide.new()
	add_child(guide)
	guide.focus = focus_rects
	guide.avoid = _keep_clear
	guide.drag_path = _drag_path
	guide.clicked.connect(_on_clicked)
	guide.missed.connect(guide.nudge)
	guide.exit_requested.connect(_on_exit)
	LocaleManager.locale_changed.connect(func(_l: String) -> void: _refresh_text())

	# 전투 화면이 먼저 연결해 두었으므로, 손패와 단추가 다시 그려진 뒤에 불린다.
	BattleManager.player_turn_started.connect(_on_turn_started)
	BattleManager.enemy_turn_started.connect(_on_enemy_turn_started)
	BattleManager.turn_ended.connect(_on_turn_ended)
	BattleManager.card_effects_resolved.connect(_on_card_resolved)
	BattleManager.enemy_damaged.connect(_on_enemy_damaged)
	DeckManager.card_played.connect(_on_card_played)
	_go(0)


# ── 단계 진행 ──

func step() -> Dictionary:
	return steps[index] if index >= 0 and index < steps.size() else {}


func mode() -> String:
	return "" if _over else step().get("do", "")


func is_free() -> bool:
	return mode() in ["turn", "win"]


func _go(to: int) -> void:
	index = to
	_done = 0
	_hovered = 0.0
	_shown = false
	_wait = SETTLE
	guide.hide_step()
	refresh_battle()


func _advance() -> void:
	if index + 1 < steps.size():
		_go(index + 1)


func _process(delta: float) -> void:
	if _over:
		return
	var calm := _is_calm()
	guide.set_exit(calm, tr("tutorial.exit"))
	if not BattleManager.is_player_turn:
		if _shown:
			_shown = false
			guide.hide_step()
		_wait = SETTLE
		return
	guide.quiet = not calm or battle.drag.card != null
	if not calm:
		return
	# 카메라가 움직이는 동안에는 체력과 예고의 자리가 달라지므로, 멈춘 뒤에 말 상자를 놓는다.
	_camera_moving = battle.camera.is_moving()
	# 멈춘 자리를 견준다. 움직이는 중인지만 보면 한 프레임 안에 끝난 움직임을 놓친다.
	if _shown and not _camera_moving and _camera_view() != _placed_view:
		_placed_view = _camera_view()
		guide.place_again()
	if not _shown:
		if _camera_moving:
			return
		_wait -= delta
		if _wait <= 0.0:
			_show()
		return
	if mode() == "hover" and _hovered < HOVER_TIME:
		var on: bool = focus_rects().any(
				func(r: Rect2) -> bool: return r.grow(6.0).has_point(guide.mouse_at)
		)
		_hovered = _hovered + delta if on else 0.0
		if _hovered >= HOVER_TIME:
			guide.wait = Guide.Wait.CLICK
			guide.set_note(_note())


func _is_calm() -> bool:
	return (
			BattleManager.is_battle_active
			and BattleManager.is_player_turn
			and not BattleManager.tutorial_effect_pending
	)


func _show() -> void:
	_shown = true
	_placed_view = _camera_view()
	var how: int = {
		"read": Guide.Wait.CLICK,
		"hover": Guide.Wait.HOVER,
		"turn": Guide.Wait.FREE,
		"win": Guide.Wait.FREE,
	}.get(mode(), Guide.Wait.ACT)
	guide.show_step(_text(), _progress(), _note(), how)
	step_shown.emit(index)


func _camera_view() -> Transform2D:
	return Transform2D(0.0, battle.camera.zoom, 0.0, battle.camera.position)


func _refresh_text() -> void:
	if _shown and not _over:
		guide.set_text(_text(), _progress(), _note())


func _text() -> String:
	var say: Variant = step()["say"]
	var out := tr(say.call(self) if say is Callable else say)
	if step().has("values"):
		var values: Dictionary = step()["values"].call(self)
		for key: String in values:
			out = out.replace("{%s}" % key, str(values[key]))
	return out


func _progress() -> String:
	return "%d / %d" % [index + 1, steps.size()]


func _note() -> String:
	match mode():
		"read":
			return tr("tutorial.note.click")
		"hover":
			return tr("tutorial.note.click" if _hovered >= HOVER_TIME else "tutorial.note.hover")
		"play":
			var times: int = step().get("times", 1)
			return tr("tutorial.note.drag") + ("  %d / %d" % [_done, times] if times > 1 else "")
		"end_turn":
			return tr("tutorial.note.end_turn")
	return tr("tutorial.note.free")


func _on_clicked() -> void:
	if (
			_shown
			and _is_calm()
			and (mode() == "read" or (mode() == "hover" and _hovered >= HOVER_TIME))
	):
		_advance()


func _on_turn_started() -> void:
	_this_turn = []
	dealt = 0
	dealt_base = 0
	if _turn_over:
		_turn_over = false
		if mode() in ["end_turn", "turn"]:
			_advance()
	refresh_battle()


func _on_turn_ended(actor: String) -> void:
	if not actor.begins_with("hero:"):
		return
	_turn_over = true
	last_turn = _this_turn
	last_turn_damage = dealt
	_deal_next(actor.substr(5))


func _on_enemy_turn_started() -> void:
	_enemy_hit = intent_damage()


func _on_card_played(card: Resource) -> void:
	played.append(card.card_name)
	_this_turn.append(card.card_name)
	dealt_base += _damage_of(card, -1)
	refresh_battle()


func _on_enemy_damaged(_i: int, amount: int, _type: String, _crit: bool) -> void:
	if BattleManager.is_player_turn:
		dealt += amount


# 카드의 연출과 효과가 모두 끝난 뒤에만 다음으로 넘어간다.
func _on_card_resolved(_card: Resource) -> void:
	if _over:
		return
	if mode() == "play":
		_done += 1
		if _done >= int(step().get("times", 1)):
			_advance()
			return
	_refresh_text()
	refresh_battle()


# 그 영웅의 다음 차례 손패를 뽑을 더미 맨 위에 올려 둔다.
func _deal_next(hero_id: String) -> void:
	var queue: Array = _hands.get(hero_id, [])
	if not queue.is_empty():
		DeckManager.stack_draw(hero_id, queue.pop_front())


# ── 카드와 차례 종료 잠그기 ──

func can_play(card: Resource) -> bool:
	return (
			_is_calm()
			and card.card_name in _allowed()
			and DeckManager.can_play(card)
			and TeamManager.is_alive(card.owner_id)
	)


func _allowed() -> Array:
	if is_free():
		return _names
	return step().get("cards", []) if mode() == "play" else []


func refresh_battle() -> void:
	if _over:
		return
	BattleManager.tutorial_allowed_cards = _allowed()
	BattleManager.tutorial_allow_end_turn = mode() == "end_turn" or is_free()
	for node in battle._card_buttons:
		if is_instance_valid(node) and node.has_meta("_card_res"):
			battle.hand.apply_state(node, node.get_meta("_card_res"))
	battle.end_turn_btn.set_enabled(_is_calm() and BattleManager.tutorial_allow_end_turn)
	battle.deck_btn.set_enabled(false)


## hand_view.apply_state 가 카드마다 부른다. 써야 할 카드만 밝히는 단계면 직접 꾸미고 true 를 돌려준다.
func style_card(node: Control, card: Resource) -> bool:
	if _over or mode() != "play":
		node.modulate = Color.WHITE
		return false
	if can_play(card):
		node.set_owner_dead(false)
		node.set_disabled(false)
		node.modulate = Color.WHITE
		node.set_glow_color(SacredPalette.BRASS_400)
		node.start_glow_pulse(SacredPalette.BRASS_300, SacredPalette.BONE_100, 1.1)
		node.show_glow(1.6)
	else:
		node.set_disabled(true)
		node.stop_glow_pulse()
		node.hide_glow()
		if not BattleManager.tutorial_effect_pending:
			node.modulate = Color(0.4, 0.4, 0.48, 0.95)
	return true


# ── 짚어 줄 곳 ──

func focus_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var names: Array = step().get("look", [])
	if mode() == "play":
		out = _playable_rects()
		var to := _drop_rect()
		if to.has_area():
			out.append(to)
		return out
	if mode() == "end_turn":
		names = ["end_turn"] + names
	elif is_free() and not battle._card_buttons.is_empty() and _playable_rects().is_empty():
		names = ["end_turn"]  # 더 쓸 카드가 없다
	for n: String in names:
		if n == "heroes.hp":
			out.append_array(_heroes_hp())
		else:
			out.append(_rect_of(n))
	return out.filter(func(r: Rect2) -> bool: return r.has_area())


func _heroes_hp() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for entry: Dictionary in battle._hero_nodes:
		if entry["hero_id"] != "":
			out.append(
					_union(
							[entry["hp_bar"], entry["hp_lbl"], entry["name_lbl"]]
									+ entry["status_box"].get_children()
					)
			)
	return out


func _rect_of(target: String) -> Rect2:
	var foe: Dictionary = battle._enemy_nodes[0]
	var me := _hero_entry()
	match target:
		"hero.hp":
			return _union([me["hp_bar"], me["hp_lbl"]])
		"enemy.hp":
			return _union([foe["hp_bar"], foe["hp_lbl"]])
		"enemy.intent":
			return _union(
					[foe["intent_lbl"]]
							if foe["intent_lbl"].visible
							else foe["intent_box"].get_children()
			)
		"enemy.status":
			return _union(foe["status_box"].get_children())
		"enemy.emblem":
			return _union([foe["sig_icon"]])
		"hand":
			return _union(battle._card_buttons)
		"energy":
			return _union(battle.energy.get_children())
		"end_turn":
			return _union([battle.end_turn_btn])
		"queue":
			return _union(
					battle.turn_queue.slots.map(func(s: Dictionary) -> Control: return s["root"])
			)
		"synergy":
			return _union(battle.relics.get_children())
	push_error("tutorial: unknown target " + target)
	return Rect2()


func _hero_entry() -> Dictionary:
	var hid: String = BattleManager.get_current_hero_id()
	for entry: Dictionary in battle._hero_nodes:
		if entry["hero_id"] == hid:
			return entry
	return battle._hero_nodes[0]


func _playable_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node in battle._card_buttons:
		if is_instance_valid(node) and can_play(node.get_meta("_card_res", null)):
			out.append(_rect(node))
	if out.size() > 1:  # 나란한 카드는 한 칸으로 묶는다
		var all := out[0]
		for r in out:
			all = all.merge(r)
		out = [all]
	return out


# 지금 쓸 카드를 놓을 적. 적이 화면 밖이면 오른쪽 위 목록의 이름을 가리킨다 (카드를 집으면 카메라가 물러나 적이 보인다).
func _drop_rect() -> Rect2:
	for node in battle._card_buttons:
		if is_instance_valid(node) and can_play(node.get_meta("_card_res", null)):
			if battle.drag.CardTargeting.target_type(
					node.get_meta("_card_res"), battle.board
			) == "enemy":
				var foe: Dictionary = battle._enemy_nodes[0]
				var body := _enemy_body()
				return (
						body
						if body.get_center().x < 1880.0
						else _union([foe["hp_bar"], foe["hp_lbl"], foe["name_lbl"]])
				)
			return Rect2()
	return Rect2()


func _enemy_body() -> Rect2:
	var node: Node2D = battle._enemy_char_nodes[0]
	if not is_instance_valid(node) or node.get("pixel") == null:
		return _rect(battle._enemy_nodes[0]["panel"])
	var box: Rect2 = node.pixel.box()
	# get_viewport_transform() 은 창 확대 비율까지 곱해 1920×1080 이 아닌 창에서 어긋난다.
	return (node.get_canvas_transform() * Transform2D(0.0, node.global_position)) * box


func _drag_path() -> Array:
	if mode() != "play" or not _shown:
		return []
	for node in battle._card_buttons:
		if is_instance_valid(node) and can_play(node.get_meta("_card_res", null)):
			var from := _rect(node).get_center()
			var to := _drop_rect()
			var goal := to.get_center() if to.has_area() else Vector2(from.x, 600.0)
			return [from, goal.clamp(Vector2(60, 60), Vector2(1860, 1000))]
	return []


func _keep_clear() -> Array:
	var foe: Dictionary = battle._enemy_nodes[0]
	var out: Array = _heroes_hp() + [
		_union(
				[foe["hp_bar"], foe["hp_lbl"], foe["name_lbl"], foe["sig_icon"]]
						+ foe["status_box"].get_children()
		),
		_rect_of("enemy.intent"), _rect_of("hand"), _rect_of("energy"), _rect_of("end_turn"),
		_rect_of("queue"), Rect2(660, 0, 600, 72), Rect2(1760, 0, 160, 60),
	]
	if mode() == "hover":  # 마우스 오른쪽 아래에 뜨는 설명
		for r in focus_rects():
			out.append(
					Rect2(
							minf(r.position.x + 8.0, 1500.0),
							r.position.y + 24.0,
							r.size.x + 410.0,
							230.0
					)
			)
	elif mode() == "play":
		out.append(_enemy_body())
		out.append(Rect2(24, 560, 420, 200))  # 카드를 집으면 뜨는 설명
		var path := _drag_path()
		for i in range(1, 6 if path.size() == 2 else 0):
			out.append(
					Rect2(
							(path[0] as Vector2).lerp(path[1], i / 6.0) - Vector2(50, 100),
							Vector2(100, 130)
					)
			)
	return out.filter(func(r: Rect2) -> bool: return r.has_area())


static func _rect(node: Control) -> Rect2:
	return node.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, node.size)


static func _union(nodes: Array) -> Rect2:
	var out := Rect2()
	for node: Variant in nodes:
		if (
				node == null
				or not is_instance_valid(node)
				or not (node is Control)
				or node.is_queued_for_deletion()
				or not node.is_visible_in_tree()
		):
			continue
		var r := _rect(node)
		out = r if not out.has_area() else out.merge(r)
	return out


# ── 레슨의 말에 넣을 값 ──

func _card_named(name: String) -> Resource:
	for cards: Array in _decks.values():
		for c: Resource in cards:
			if c.card_name == name:
				return c
	return null


func _damage_of(card: Resource, target: int) -> int:
	var total := 0
	for e: Resource in card.effects:
		if e.effect_type == EffectResource.EffectType.DAMAGE:
			total += BattleManager.estimate_effect_damage(e, card.owner_id, target, card)
	return total


func card_title(name: String) -> String:
	return tr(name)


func hero_title(hero_id: String) -> String:
	return tr(TeamManager.get_hero(hero_id).hero_name)


## 카드에 적힌 숫자 (공격이면 피해, 아니면 방어)
func card_value(name: String) -> int:
	var card := _card_named(name)
	var damage := _damage_of(card, -1)
	if damage > 0:
		return damage
	for e: Resource in card.effects:
		if e.effect_type == EffectResource.EffectType.BLOCK:
			return e.value
	return 0


## 지금 이 적에게 쓰면 들어갈 피해
func card_damage(name: String) -> int:
	return _damage_of(_card_named(name), 0)


func max_energy() -> int:
	return DeckManager.MAX_ENERGY


## 지금 손패와 에너지로 이번 차례에 적을 쓰러뜨릴 수 있나
func can_finish() -> bool:
	var hand: Array = DeckManager.get_hand(BattleManager.get_current_hero_id()).duplicate()
	hand.sort_custom(
			func(a: Resource, b: Resource) -> bool: return _damage_of(a, 0) > _damage_of(b, 0)
	)
	var energy: int = DeckManager.current_energy
	var total := 0
	for card: Resource in hand:
		if card.cost <= energy and _damage_of(card, 0) > 0:
			energy -= card.cost
			total += _damage_of(card, 0)
	return total >= enemy_hp()


func enemy_hp() -> int:
	return BattleManager.get_enemy_hp(0)


func intent_damage() -> int:
	return _attack_sum(BattleManager.get_enemy_current_intents(0))


## 적이 힘을 모으고 있을 때, 다 모으면 날아올 피해
func charged_damage() -> int:
	for it: Resource in BattleManager.get_enemy_current_intents(0):
		if it.action_type == IntentResource.ActionType.CHARGE_UP:
			return _attack_sum(it.payoff_intents)
	return intent_damage()


func _attack_sum(intents: Array) -> int:
	var total := 0
	for it: Resource in intents:
		if it.action_type == IntentResource.ActionType.ATTACK:
			total += BattleManager.get_intent_display_damage(0, it)
	return total


func last_enemy_hit() -> int:
	return _enemy_hit


func ward_up() -> bool:
	return BattleManager.mech_state(0, "sig_japanese").get("ward", 0) == 1


# ── 끝 ──

## battle_scene 이 이겼을 때 부른다.
func finish() -> void:
	_close_down()
	ProgressManager.complete_tutorial(lesson_id)
	await get_tree().create_timer(WIN_PAUSE).timeout
	if is_inside_tree():
		Result.open(self, lesson_id, leave.bind(SELECT_SCENE), _start_next)


## battle_scene 이 졌을 때 부른다.
func fail() -> void:
	_close_down()
	# 전투가 이미 끝나 돌아갈 곳이 없다. ESC 로 닫아도 갇히지 않게 레슨 선택으로 보낸다.
	ConfirmPopup.open(self, tr("tutorial.defeat.message"),
		[tr("tutorial.exit"), leave.bind(SELECT_SCENE)],
		[tr("tutorial.defeat.retry"), _start.bind(lesson_id)],
		leave.bind(SELECT_SCENE))


func _close_down() -> void:
	_over = true
	guide.hide_step()
	guide.quiet = true
	guide.set_exit(false, tr("tutorial.exit"))


func _on_exit() -> void:
	if _is_calm():
		_close_down()
		leave(SELECT_SCENE)


func leave(to: String) -> void:
	BattleManager.clear()
	GameManager.reset()
	TeamManager.clear()
	DeckManager.clear()
	SceneTransition.go(to)


func _start(id: String) -> void:
	BattleManager.clear()
	GameManager.start_tutorial(id)


# 다음 레슨. 마지막이면 새 게임으로 — 하던 판이 있으면 지우지 않도록 메뉴로 간다.
func _start_next() -> void:
	var next: String = Lessons.next_of(lesson_id)
	if next != "":
		_start(next)
	elif SaveManager.has_save():
		leave("res://scenes/main_menu/main_menu_scene.tscn")
	else:
		leave("res://scenes/chapter_select/chapter_select_scene.tscn")
