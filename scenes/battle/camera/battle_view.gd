# scenes/battle/camera/battle_view.gd
# 지금 무엇을 보여 줄지 정하는 상태 기계. 영웅 차례에는 다가가고, 드래그·이펙트·적 차례에는 전체를 보여 준다.
extends Node

enum State { WIDE, HERO_FOCUS, DRAGGING, EFFECTS }

const BattleCamera := preload("res://scenes/battle/camera/battle_camera.gd")
const CardVfx := preload("res://scenes/battle/vfx/card_vfx.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const EnemySidebar := preload("res://scenes/battle/camera/enemy_sidebar.gd")
const SoldierSquad := preload("res://scenes/battle/soldier_squad.gd")

var state := State.WIDE

var _camera: BattleCamera
var _sidebar: EnemySidebar
var _effects: EffectSpawner
var _cards: CardVfx
var _soldiers: SoldierSquad


func _init(
		camera: BattleCamera, sidebar: EnemySidebar, effects: EffectSpawner, cards: CardVfx,
		soldiers: SoldierSquad) -> void:
	_camera = camera
	_sidebar = sidebar
	_effects = effects
	_cards = cards
	_soldiers = soldiers


func on_hero_turn_started() -> void:
	# 차례 직전 병사의 발이 아직 날고 있으면 전체를 보여 주다가 끝난 뒤 다가간다
	if _effects.active_count > 0 or _soldiers.busy():
		state = State.EFFECTS
		_return_when_done()
	else:
		_enter(State.HERO_FOCUS)


func on_enemy_turn_started() -> void:
	_enter(State.WIDE)


## 이펙트가 끝나기 전에 새로 끌기 시작해도 드래그가 먼저다 — 끝나도 영웅에게 돌아가지 않는다.
func on_drag_started() -> void:
	_enter(State.DRAGGING)


## 드래그가 끝났다. 카드를 썼으면 이미 EFFECTS 라 그대로 있고, 취소했으면 영웅에게 돌아간다.
func on_drag_ended() -> void:
	if state == State.DRAGGING:
		_enter_turn_view()


func on_card_played() -> void:
	state = State.EFFECTS  # 끌 때 이미 물러나 있다
	_check_after(0.5)  # 이펙트가 아예 없는 카드(지속 강화 등)를 위해


## 병사와 적이 함께 보이게 물러난다. 이펙트가 끝나면 스스로 돌아온다.
func on_soldiers_called() -> void:
	if state == State.HERO_FOCUS:
		_enter(State.EFFECTS)


func on_effects_finished() -> void:
	if state == State.EFFECTS:
		_return_when_done()


## 설정의 영웅 확대를 켜고 끌 때 바로 보인다.
func on_zoom_setting_changed(enabled: bool) -> void:
	if not enabled:
		_show_wide()
	elif BattleManager.get_current_hero_id() != "" and state == State.HERO_FOCUS:
		_show_hero()


func _enter(new_state: State) -> void:
	state = new_state
	if state == State.HERO_FOCUS:
		_show_hero()
	else:
		_show_wide()


func _enter_turn_view() -> void:
	_enter(State.HERO_FOCUS if BattleManager.get_current_hero_id() != "" else State.WIDE)


func _show_hero() -> void:
	_camera.focus_hero(BattleManager.get_current_hero_id())
	if GameSettings.hero_zoom_enabled:
		_sidebar.open()
	else:
		_sidebar.close()


func _show_wide() -> void:
	_camera.zoom_out()
	_sidebar.close()


func _return_when_done() -> void:
	if _effects.active_count > 0:
		return  # 마지막 이펙트가 끝날 때 다시 온다
	# 영웅의 무기가 아직 닿지 않았거나 병사가 아직 쏘지 않았으면 조금 뒤 다시 본다 (그동안은 이펙트가 없다)
	if _cards.motions_waiting > 0 or _soldiers.busy():
		_check_after(0.2)
	else:
		_enter_turn_view()


func _check_after(seconds: float) -> void:
	get_tree().create_timer(seconds).timeout.connect(on_effects_finished, CONNECT_ONE_SHOT)
