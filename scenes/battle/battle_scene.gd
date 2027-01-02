# scenes/battle/battle_scene.gd
# 전투 화면의 중재자. 부품을 만들어 놓고 BattleManager·DeckManager·TeamManager 의 신호를 이어 준다.
# 보이는 일은 부품이 한다:
#   board/     칸·캐릭터·체력          chips/  의도·상태 칩과 글
#   vfx/       이펙트                  feedback/  숫자·알림·피격·쓰러짐
#   camera/    카메라와 적 목록        hud/  배너·에너지·유물·차례·덱 보기
#   hand/      손패·드래그·버리기      debug/  디버그 도구
extends Node2D

const ActorStage := preload("res://scenes/battle/board/actor_stage.gd")
const BattleBackdrop := preload("res://scenes/battle/battle_backdrop.gd")
const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const BattleCamera := preload("res://scenes/battle/camera/battle_camera.gd")
const BattleDebugTools := preload("res://scenes/battle/debug/battle_debug_tools.gd")
const BattleDeckViewer := preload("res://scenes/battle/hud/battle_deck_viewer.gd")
const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const BattleText := preload("res://scenes/battle/chips/battle_text.gd")
const BattleView := preload("res://scenes/battle/camera/battle_view.gd")
const BrassRule := preload("res://scenes/battle/hud/brass_rule.gd")
const CardDrag := preload("res://scenes/battle/hand/card_drag.gd")
const CardReadoutPanel := preload("res://scenes/battle/hand/card_readout_panel.gd")
const CardSceneV2 := preload("res://scenes/card/card_scene_v2.gd")
const CardVfx := preload("res://scenes/battle/vfx/card_vfx.gd")
const DiscardPick := preload("res://scenes/battle/hand/discard_pick.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const EnemySidebar := preload("res://scenes/battle/camera/enemy_sidebar.gd")
const EnergyMeter := preload("res://scenes/battle/hud/energy_meter.gd")
const Fallen := preload("res://scenes/battle/feedback/fallen.gd")
const HandView := preload("res://scenes/battle/hand/hand_view.gd")
const HitFeedback := preload("res://scenes/battle/feedback/hit_feedback.gd")
const HudButton := preload("res://scenes/battle/hud/hud_button.gd")
const IntentVfx := preload("res://scenes/battle/vfx/intent_vfx.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const PixelPass := preload("res://scenes/battle/vfx/pixel_pass.gd")
const Popups := preload("res://scenes/battle/feedback/popups.gd")
const PowerList := preload("res://scenes/battle/hud/power_list.gd")
const ReactionVfx := preload("res://scenes/battle/vfx/reaction_vfx.gd")
const RelicBar := preload("res://scenes/battle/hud/relic_bar.gd")
const SignatureVfx := preload("res://scenes/battle/vfx/signature_vfx.gd")
const SoldierShots := preload("res://scenes/battle/vfx/soldier_shots.gd")
const SoldierSquad := preload("res://scenes/battle/soldier_squad.gd")
const StatusAuras := preload("res://scenes/battle/vfx/status_auras.gd")
const StatusFeedback := preload("res://scenes/battle/feedback/status_feedback.gd")
const TestBattle := preload("res://scenes/battle/debug/test_battle.gd")
const Toasts := preload("res://scenes/battle/feedback/toasts.gd")
const TurnBanner := preload("res://scenes/battle/hud/turn_banner.gd")
const TurnQueue := preload("res://scenes/battle/hud/turn_queue.gd")
const TutorialCoach := preload("res://scenes/tutorial/tutorial_coach.gd")
const UnitMotion := preload("res://scenes/battle/vfx/unit_motion.gd")
const UnitPanels := preload("res://scenes/battle/board/unit_panels.gd")
const UnitSlot := preload("res://scenes/battle/board/unit_slot.gd")
const _SLASH_PARTICLE := preload("res://scenes/vfx/slash_particle.tscn")
const _BLOCK_PARTICLE := preload("res://scenes/vfx/block_particle.tscn")
const _BUTTON_GAP := 10  # 에너지와 위아래 단추 사이
const _BOSS_OUTRO := 4.5  # 보스가 쓰러지는 연출 전체
const _OUTRO := 1.5

var board := BattleBoard.new(self)
var panels := UnitPanels.new(board)
var actors := ActorStage.new(board, panels)
var backdrop: BattleBackdrop
# UI 층
var banner: TurnBanner
var energy: EnergyMeter
var deck_btn: HudButton
var end_turn_btn: HudButton
var relics: RelicBar
var powers: PowerList
var turn_queue: TurnQueue
# 손패
var readout: CardReadoutPanel
var hand: HandView
var drag: CardDrag
var pick: DiscardPick
# 카메라
var camera: BattleCamera
var sidebar: EnemySidebar
var view: BattleView
# 이펙트와 반응
var pixel_pass: PixelPass
var effects: EffectSpawner
var card_vfx: CardVfx
var intent_vfx: IntentVfx
var reactions: ReactionVfx
var shots: SoldierShots
var signatures: SignatureVfx
var auras: StatusAuras
var popups: Popups
var toasts: Toasts
var hits: HitFeedback
var fallen: Fallen
var status_feedback: StatusFeedback

var _soldiers: SoldierSquad
var _tutorial: Node = null  # 튜토리얼 레슨일 때만 있다 (scenes/tutorial/tutorial_coach.gd)
var _debug_tools: BattleDebugTools = null  # 디버그 빌드에만 있다
var _deck_viewer: BattleDeckViewer = null
var _last_hero_id := ""  # 적 차례에 덱을 열면 마지막 차례 영웅의 탭을 보여 준다
var _bgm_boss_id := ""
var _lose_played := false
# 튜토리얼·테스트·녹화 도구가 읽는 칸과 캐릭터, 손패 (부품의 것 그대로)
var _hero_nodes: Array:
	get:
		return board.hero_slots
var _enemy_nodes: Array:
	get:
		return board.enemy_slots
var _hero_char_nodes: Dictionary:
	get:
		return board.hero_chars
var _enemy_char_nodes: Array:
	get:
		return board.enemy_chars
var _card_buttons: Array:
	get:
		return hand.cards


func _ready() -> void:
	var profile_started := Time.get_ticks_usec()
	# y-sort: 캐릭터·전경 모두 같은 좌표계 — y 큰(아래) 노드가 위로 자동 정렬
	y_sort_enabled = true
	_build_scenery()
	_build_hud()
	_build_hand()
	actors.build_hero_slots()
	actors.apply_ui_z()
	_profile_cpu_span("battle.build_ui", profile_started)
	var actors_started := Time.get_ticks_usec()
	_build_view()
	_build_vfx()
	BattleManager.team_mgr = TeamManager
	BattleManager.deck_mgr = DeckManager
	_connect_signals()
	_start_battle()
	_profile_cpu_span("battle.setup_actors", actors_started)
	_warm_up()
	_play_battle_bgm()
	LocaleManager.locale_changed.connect(_on_locale_changed)
	if OS.is_debug_build():
		_add_debug_tools()
	_profile_cpu_span("battle.ready", profile_started)


func _process(delta: float) -> void:
	if _deck_viewer != null:
		readout.clear()
	else:
		readout.clear_if_stale()
	drag.advance(delta)
	sidebar.update()
	pixel_pass.update()


func _input(event: InputEvent) -> void:
	if drag.handle_input(event):
		return
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
		if _deck_viewer != null:
			_deck_viewer.close()


func open_deck_viewer() -> void:
	if _deck_viewer != null:
		return
	var hero_id: String = BattleManager.get_current_hero_id()
	_deck_viewer = BattleDeckViewer.new(hero_id if hero_id != "" else _last_hero_id)
	_deck_viewer.closing.connect(_on_deck_viewer_closing)
	add_child(_deck_viewer)


## 디버그 Shift+J — 픽셀 그림과 옛 일러스트를 그 자리에서 바꿔 본다.
func refresh_pixel_look() -> void:
	banner.refresh_look()
	backdrop.rebuild()
	actors.refresh_art()
	panels.update_all_heroes()
	relics.refresh()
	energy.refresh_look()
	deck_btn.refresh_look()
	end_turn_btn.refresh_look()
	hand.refresh_look()
	_on_active_powers_changed()
	for corner: String in ["SettingsButton", "CodexButton"]:
		if has_node(corner):
			get_node(corner).refresh_pixel_look()
	turn_queue.refresh()


## 배경 물건의 자리·z 상자 (DebugManager 의 단축키)
func toggle_bg_debug() -> void:
	_debug_tools.toggle_background_boxes()


## 설정과 상관없이 킬캠을 튼다 (DebugManager 의 Shift+K)
func debug_play_kill_cam(target_pos: Vector2) -> void:
	camera.force_kill_cam(target_pos)


func _build_scenery() -> void:
	board.ui_layer = CanvasLayer.new()
	board.ui_layer.layer = 5  # 캐릭터/배경 위, SettingsOverlay(10) 아래
	add_child(board.ui_layer)
	var started := Time.get_ticks_usec()
	backdrop = BattleBackdrop.new()
	backdrop.build(self)
	_profile_cpu_span("battle.background", started)


# UI 는 모두 CanvasLayer 에 놓아 카메라가 움직여도 그대로 있다. 캐릭터를 따라다니는 칸만 장면에 둔다.
func _build_hud() -> void:
	var center_x: float = EnergyMeter.CENTER_X
	var deck_top: float = EnergyMeter.TOP - _BUTTON_GAP - HudButton.SIZE
	var end_turn_top: float = EnergyMeter.TOP + EnergyMeter.HEIGHT + _BUTTON_GAP
	banner = TurnBanner.new()
	energy = EnergyMeter.new()
	deck_btn = HudButton.new("icons/deck-fan", center_x, deck_top)
	deck_btn.pressed.connect(open_deck_viewer)
	end_turn_btn = HudButton.new("icons/end-turn-skip", center_x, end_turn_top)
	end_turn_btn.pressed.connect(_on_end_turn_pressed)
	end_turn_btn.set_enabled(false)
	relics = RelicBar.new()
	powers = PowerList.new(panels.statuses)
	turn_queue = TurnQueue.new()
	readout = CardReadoutPanel.new()
	for part: Control in [
		banner, end_turn_btn, deck_btn,
		BrassRule.make_line(Vector2(60, Layout.BOTTOM_Y - 10), Layout.WINDOW_W - 320, 0.45),
		BrassRule.make_diamond(Vector2(0, Layout.BOTTOM_Y - 17), Layout.WINDOW_W),
		relics, powers, turn_queue, energy, readout,
	]:
		part.z_index = Layout.Z_UI
		board.ui_layer.add_child(part)
	relics.refresh()
	turn_queue.refresh()


func _build_hand() -> void:
	hand = HandView.new(board, readout)
	drag = CardDrag.new(board, hand, readout)
	pick = DiscardPick.new(board, hand)
	_add_parts([hand, drag, pick])
	panels.hero_changed.connect(hand.refresh_hp_costs)
	hand.card_clicked.connect(pick.on_card_clicked)
	hand.drag_started.connect(drag.on_drag_started)
	hand.drag_moved.connect(drag.on_drag_moved)
	hand.drag_released.connect(drag.on_drag_released)
	drag.message_changed.connect(banner.message.set_text)
	pick.opened.connect(_set_picking.bind(true))
	pick.closed.connect(_set_picking.bind(false))


func _build_view() -> void:
	camera = BattleCamera.new(board)
	add_child(camera)
	pixel_pass = PixelPass.new(board.ui_layer)
	add_child(pixel_pass)


func _build_vfx() -> void:
	_soldiers = SoldierSquad.new()
	add_child(_soldiers)
	_soldiers.setup(board)
	effects = EffectSpawner.new(board)
	popups = Popups.new(board)
	toasts = Toasts.new(board)
	hits = HitFeedback.new(board, effects, popups)
	auras = StatusAuras.new(board, effects)
	card_vfx = CardVfx.new(board, effects, _soldiers)
	intent_vfx = IntentVfx.new(board, effects)
	reactions = ReactionVfx.new(board, effects)
	signatures = SignatureVfx.new(board, effects, toasts)
	shots = SoldierShots.new(board, panels, effects, _soldiers, hits)
	fallen = Fallen.new(board, panels, effects, auras)
	status_feedback = StatusFeedback.new(board, panels, effects, auras, hits, popups)
	sidebar = EnemySidebar.new(board, camera)
	view = BattleView.new(camera, sidebar, effects, card_vfx, _soldiers)
	_add_parts([effects, card_vfx, intent_vfx, shots, sidebar, view])
	drag.started.connect(view.on_drag_started)
	drag.ended.connect(view.on_drag_ended)
	shots.aiming.connect(view.on_soldiers_called)
	fallen.kill_shown.connect(camera.play_kill_cam)
	status_feedback.card_damage_changed.connect(hand.refresh_damage)


# 부품은 화면의 자식 차례를 흐트러뜨리지 않게 안쪽(internal) 자식으로 둔다.
func _add_parts(parts: Array[Node]) -> void:
	for part: Node in parts:
		add_child(part, false, INTERNAL_MODE_BACK)


func _add_debug_tools() -> void:
	_debug_tools = BattleDebugTools.new(board, actors)
	_debug_tools.message_changed.connect(banner.message.set_text)
	actors.enemy_pressed.connect(_debug_tools.pick_enemy)
	_add_parts([_debug_tools])


# 한 신호에 여럿이 붙으면 붙은 차례대로 불린다 — 순서를 바꾸지 않는다.
func _connect_signals() -> void:
	DeckManager.hand_changed.connect(hand.refresh)
	DeckManager.energy_changed.connect(_on_energy_changed)
	DeckManager.card_played.connect(_on_card_played)
	BattleManager.player_turn_started.connect(_on_player_turn_started)
	BattleManager.enemy_turn_started.connect(_on_enemy_turn_started)
	BattleManager.turn_queue_changed.connect(turn_queue.refresh.unbind(1))
	effects.track(pixel_pass.fx)
	effects.all_finished.connect(view.on_effects_finished)
	GameSettings.hero_zoom_enabled_changed.connect(view.on_zoom_setting_changed)
	BattleManager.turn_ended.connect(turn_queue.refresh.unbind(1))
	BattleManager.enemy_died.connect(turn_queue.refresh.unbind(1))
	BattleManager.enemy_spawned.connect(turn_queue.refresh.unbind(1))
	BattleManager.hero_damaged.connect(_on_hero_damaged)
	BattleManager.hero_block_gained.connect(panels.update_hero.unbind(1))
	BattleManager.hero_block_vfx.connect(reactions.on_hero_block)
	BattleManager.synergy_effect_vfx.connect(reactions.on_synergy_effect)
	BattleManager.synergy_counter_vfx.connect(reactions.on_synergy_counter)
	BattleManager.synergy_ally_vfx.connect(reactions.on_synergy_ally)
	BattleManager.synergy_drain_vfx.connect(reactions.on_synergy_drain)
	BattleManager.enemy_damaged.connect(_on_enemy_damaged)
	BattleManager.token_squad_called.connect(_on_token_squad_called)
	BattleManager.token_attack_fired.connect(shots.on_attack_fired)
	TeamManager.hero_healed.connect(_on_hero_healed)
	BattleManager.enemy_died.connect(_on_enemy_died)
	BattleManager.battle_won.connect(_on_battle_won)
	BattleManager.battle_lost.connect(_on_battle_lost)
	TeamManager.hero_died.connect(_on_hero_died)
	TeamManager.hero_revived.connect(fallen.show_hero_revived)
	BattleManager.status_applied.connect(status_feedback.on_status_applied)
	BattleManager.card_grew.connect(_on_card_grew)
	BattleManager.morale_changed.connect(panels.update_hero.unbind(1))
	BattleManager.active_powers_changed.connect(_on_active_powers_changed)
	BattleManager.enemy_counter_changed.connect(panels.refresh_enemy_status)
	BattleManager.mech_changed.connect(panels.refresh_mechanics)
	BattleManager.mech_toast.connect(toasts.on_mechanic)
	BattleManager.card_pick_requested.connect(pick.on_requested)
	BattleManager.boss_phase_changed.connect(_on_boss_phase_changed)
	BattleManager.enemy_spawned.connect(actors.add_enemy)
	BattleManager.intent_vfx_charge_start.connect(intent_vfx.on_intent_charge)
	BattleManager.passive_buff_applied.connect(intent_vfx.on_passive_buff)
	BattleManager.hero_turn_skipped.connect(_on_hero_turn_skipped)
	BattleManager.card_vfx_charge_start.connect(card_vfx.on_card_charge)
	BattleManager.poison_tick_applied.connect(reactions.on_poison_tick)
	BattleManager.signature_fired.connect(signatures.on_fired)
	BattleManager.counter_triggered.connect(reactions.on_counter_triggered)
	BattleManager.cards_exhausted_by_enemy.connect(toasts.on_cards_exhausted)
	BattleManager.pending_damage_changed.connect(_on_pending_damage_changed)


func _start_battle() -> void:
	BattleManager.turn_interval = 0.4  # GameSettings.turn_interval_multiplier 가 곱해진다
	var lesson: String = GameManager.tutorial_lesson_id
	if GameManager.pending_enemies.is_empty():
		TestBattle.setup()  # GameManager 없이 단독 실행 시 폴백
	else:
		BattleManager.setup_battle(GameManager.pending_enemies, lesson != "")
	var heroes_started := Time.get_ticks_usec()
	actors.setup_heroes()
	_profile_cpu_span("battle.heroes", heroes_started)
	var enemies_started := Time.get_ticks_usec()
	actors.setup_enemies()
	_profile_cpu_span("battle.enemies", enemies_started)
	if lesson != "":
		_tutorial = TutorialCoach.attach(self, lesson)
		hand.tutorial = _tutorial
	banner.message.text = tr("battle.msg_intro")
	await get_tree().create_timer(1.0).timeout
	banner.message.text = ""
	BattleManager.start_player_turn()


# 전투 중에 처음 쓰느라 멈추지 않게 입자 셰이더와 글꼴, 카드 그림을 미리 준비한다.
func _warm_up() -> void:
	GpuParticleHelpers.warm_up()
	BattleDots.warm_fonts()
	for scene: PackedScene in [_SLASH_PARTICLE, _BLOCK_PARTICLE]:
		scene.instantiate().free()
	_warm_card_art()


# 덱의 카드 그림을 한 프레임에 하나씩 미리 읽는다. 뽑을 때 읽으면 새 손패가 깔리는 순간 멈춘다.
func _warm_card_art() -> void:
	for hero_id: String in DeckManager.hero_ids():
		for pile: String in ["hand", "draw", "discard"]:
			var cards: Array = DeckManager.pile_of(hero_id, pile)
			for card: Resource in cards.duplicate():
				if hero_id not in DeckManager.hero_ids():  # 튜토리얼에서 바로 나갔다
					return
				if card.art != null or CardSceneV2.has_art(card):
					continue
				await get_tree().process_frame
				if not is_inside_tree():
					return
				CardSceneV2.resolve_card_art(card)


func _profile_cpu_span(stage: String, started_usec: int) -> void:
	if OS.get_environment("STSL_PROFILE_CPU") == "1":
		print("[stsl_cpu] ", JSON.stringify({
			"stage": stage, "ms": (Time.get_ticks_usec() - started_usec) / 1000.0,
			"chapter": GameManager.current_chapter, "act": GameManager.current_act,
			"floor": GameManager.current_floor,
		}))


func _play_battle_bgm() -> void:
	var enemies: Array = GameManager.pending_enemies
	if not enemies.is_empty() and enemies[0].grade == EnemyResource.Grade.BOSS:
		_bgm_boss_id = enemies[0].enemy_name.split(".")[-1]
		AudioManager.play_bgm_dynamic("boss", _bgm_boss_id, 0)
		return
	# F6 단독 실행이면 막의 신화가 아직 비어 있다
	var act_index: int = GameManager.current_act - 1
	if act_index >= 0 and act_index < GameManager.act_mythologies.size():
		AudioManager.play_bgm_dynamic("battle", GameManager.act_mythologies[act_index])


# 버릴 카드를 고르는 동안에는 카드를 끌거나 효과 상자를 띄우지 않는다.
func _set_picking(picking: bool) -> void:
	readout.locked = picking
	drag.enabled = not picking


func _on_deck_viewer_closing() -> void:
	_deck_viewer = null


func _on_end_turn_pressed() -> void:
	if pick.in_progress or not BattleManager.is_battle_active or not BattleManager.is_player_turn:
		return
	if (
			BattleManager.tutorial_active
			and (BattleManager.tutorial_effect_pending or not BattleManager.tutorial_allow_end_turn)
	):
		return
	banner.message.text = ""
	end_turn_btn.set_enabled(false)
	BattleManager.end_player_turn()


func _on_player_turn_started() -> void:
	AudioManager.play_sfx("card_draw")
	end_turn_btn.set_enabled(true)
	var hero_id: String = BattleManager.get_current_hero_id()
	banner.message.text = BattleText.turn_message()
	energy.show_energy(DeckManager.get_energy(hero_id), "/")
	hand.refresh()
	turn_queue.refresh()
	for entry: Dictionary in board.hero_slots:
		if entry["hero_id"] != "":
			panels.update_hero(entry["hero_id"])
	for i in range(board.enemy_slots.size()):
		var entry: Dictionary = board.enemy_slots[i]
		if entry["panel"].visible:
			panels.update_enemy(i)
			if BattleManager.is_enemy_alive(i):
				entry["btn"].disabled = false
	relics.refresh()
	if hero_id != "":
		_last_hero_id = hero_id
		view.on_hero_turn_started()


func _on_enemy_turn_started() -> void:
	end_turn_btn.set_enabled(false)
	banner.message.text = BattleText.turn_message()
	signatures.shown_this_turn.clear()
	hand.refresh()
	turn_queue.refresh()
	for entry: Dictionary in board.enemy_slots:
		if entry["panel"].visible:
			entry["btn"].disabled = true
	view.on_enemy_turn_started()


func _on_energy_changed(new_energy: int) -> void:
	readout.refresh()
	energy.show_energy(new_energy)
	hand.refresh_states()


# 이펙트와 픽셀 동작은 card_vfx 가 BattleManager.card_vfx_charge_start 를 받아 함께 시작한다.
func _on_card_played(card: Resource) -> void:
	panels.update_all_heroes.call_deferred()
	view.on_card_played()
	# DeckManager 가 카드를 소멸시키는 조건과 같다
	if card.is_exhaust or card.card_type == CardResource.CardType.POWER:
		var button := hand.node_of(card)
		if button != null:
			effects.burn_card(button)
	var node := board.unit_node(card.owner_id)
	if card.play_animation != "" and node != null and node.has_node("AnimationPlayer"):
		var player: AnimationPlayer = node.get_node("AnimationPlayer")
		player.speed_scale = GameSettings.anim_speed_multiplier
		UnitMotion.play_clip(node, card.play_animation)


# 학살의 칸처럼 카드가 여정 동안 자랐을 때: 낸 영웅 머리 위에 "카드 이름 +2"를 띄운다.
func _on_card_grew(card: Resource, amount: int) -> void:
	var node := board.unit_node(card.owner_id)
	if node != null:
		popups.show_text(
				node.global_position + Vector2(0.0, -110.0),
				"%s +%d" % [tr(card.card_name), amount], Color(1.0, 0.85, 0.45),
				Popups.DEFAULT_SIZE, "card_grew:%s" % card.owner_id)


func _on_active_powers_changed() -> void:
	powers.refresh()
	hand.refresh_damage()  # 모두의 힘(strength_player)은 카드 피해량도 바꾼다


func _on_token_squad_called(hero_id: String, count: int) -> void:
	view.on_soldiers_called()
	_soldiers.deploy(hero_id, count)


func _on_pending_damage_changed(enemy_index: int) -> void:
	if enemy_index >= 0 and enemy_index < board.enemy_slots.size():
		panels.update_enemy(enemy_index)


# 카드나 의도가 겉모습을 따로 정했으면(hit_look, intent_look) 맞은 반응도 그것을 따른다.
func _on_hero_damaged(
		hero_id: String, amount: int, element: String = "", is_crit: bool = false) -> void:
	panels.update_hero(hero_id)
	var look: String = BattleManager.intent_look if BattleManager.intent_look != "" else element
	hits.show_hit(hero_id, amount, look, is_crit)


func _on_enemy_damaged(
		index: int, amount: int, element: String = "", is_crit: bool = false) -> void:
	if shots.take_damage_signal(index, amount, element, is_crit):
		return  # 병사의 발 — 명중할 때 보여 준다
	panels.update_enemy(index)
	var look: String = BattleManager.hit_look if BattleManager.hit_look != "" else element
	hits.show_hit("enemy_%d" % index, amount, look, is_crit)


func _on_hero_healed(hero_id: String, amount: int) -> void:
	panels.update_hero(hero_id)
	var pos := board.popup_pos(hero_id)
	if pos.is_finite():
		popups.show_heal(pos, amount, hero_id)


func _on_enemy_died(index: int) -> void:
	shots.run_or_hold_death(index, fallen.show_enemy_death.bind(index))


func _on_hero_died(hero_id: String) -> void:
	fallen.show_hero_death(hero_id)
	hand.mark_owner_dead(hero_id)


# 스턴 등으로 영웅 차례가 저절로 끝남 — 머리 위 별과 알림
func _on_hero_turn_skipped(hero_id: String) -> void:
	var node := board.unit_node(hero_id)
	if node != null:
		effects.play("stun", node.global_position, node.global_position)
	toasts.show_turn_skipped(hero_id)


# 국면마다 그림이 다른 적(_p{N}.png)은 그림도 바꾼다. 없으면 swap_to_phase 가 스스로 무시한다.
func _on_boss_phase_changed(enemy_index: int, new_phase: int) -> void:
	var node := board.enemy_char(enemy_index)
	if node == null:
		return
	var enemy: Resource = BattleManager.get_enemy(enemy_index)
	if enemy != null and enemy.grade == EnemyResource.Grade.BOSS:
		if new_phase >= 1 and _bgm_boss_id != "":
			AudioManager.play_bgm_dynamic("boss", _bgm_boss_id, new_phase)
		effects.play_boss_phase(node)
	else:  # 일반 몬스터의 광폭화
		effects.play("monster_phase", node.global_position, BattleBoard.foot_pos(node))
	if node.has_method("swap_to_phase"):
		node.swap_to_phase(new_phase)
		UnitSlot.fit_to_art(board.enemy_slots[enemy_index], node)


# 카드와 의도 글은 스스로 바뀐다. 나머지를 한 차례 기다리지 않고 바꾼다.
func _on_locale_changed(_locale: String) -> void:
	actors.refresh_names()
	turn_queue.refresh()
	panels.update_all_enemies()
	panels.update_all_heroes()
	if BattleManager.get_current_actor_id() != "":
		banner.message.text = BattleText.turn_message()


func _on_battle_won() -> void:
	banner.message.text = tr("battle.msg_victory")
	toasts.show_victory()
	_stop_player_input()
	if _tutorial != null:  # 보상 화면 대신 배운 것을 정리해 보여 준다
		_tutorial.finish()
		return
	_disable_enemy_buttons()
	while not board.shots_flying.is_empty():  # 날아가는 발이 다 맞고 적이 쓰러진 뒤부터 센다
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var has_boss := range(BattleManager.get_enemy_count()).any(_is_boss)
	await get_tree().create_timer(_BOSS_OUTRO if has_boss else _OUTRO).timeout
	if not is_inside_tree():
		return
	_drop_card()  # 기다리는 사이 다시 집었을 수 있다
	GameManager.complete_battle(true)


func _on_battle_lost() -> void:
	if _lose_played:
		return
	_lose_played = true
	_stop_player_input()
	if _tutorial != null:  # 결과 화면 대신 다시 할지 묻는다
		_tutorial.fail()
		return
	AudioManager.play_sfx("battle_lost")
	_disable_enemy_buttons()
	# 영웅이 쓰러지는 모습을 보인 뒤 어두워지고, 글이 잠시 머문 뒤 결과 화면으로 넘어간다
	var fall := 0.9 / GameSettings.anim_speed_multiplier  # 무릎을 꿇고 바닥에 눕기까지
	await get_tree().create_tween().tween_interval(fall).finished
	await toasts.show_defeat()
	await get_tree().create_tween().tween_interval(1.0).finished
	GameManager.complete_battle(false)


func _is_boss(enemy_index: int) -> bool:
	var enemy: Resource = BattleManager.get_enemy(enemy_index)
	return enemy != null and enemy.grade == EnemyResource.Grade.BOSS


func _stop_player_input() -> void:
	end_turn_btn.set_enabled(false)
	_drop_card()


# 끄는 동안 바뀐 마우스 모양이 다음 화면에 남지 않게 한다.
func _drop_card() -> void:
	if drag.card != null:
		drag.cancel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _disable_enemy_buttons() -> void:
	for entry: Dictionary in board.enemy_slots:
		entry["btn"].disabled = true
