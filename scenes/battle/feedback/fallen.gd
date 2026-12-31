# scenes/battle/feedback/fallen.gd
# 쓰러짐과 부활의 연출. 쓰러진 몸은 회색으로 남는다.
extends RefCounted

signal kill_shown(pos: Vector2)  # 킬캠이 비출 자리

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const GroundShadow := preload("res://scenes/battle/board/ground_shadow.gd")
const StatusAuras := preload("res://scenes/battle/vfx/status_auras.gd")
const UnitMotion := preload("res://scenes/battle/vfx/unit_motion.gd")
const UnitPanels := preload("res://scenes/battle/board/unit_panels.gd")
const UnitSlot := preload("res://scenes/battle/board/unit_slot.gd")
const _GRAY_TIME := 0.6
const _DEAD_PANEL := Color(0.4, 0.4, 0.4)

var _board: BattleBoard
var _panels: UnitPanels
var _effects: EffectSpawner
var _auras: StatusAuras


func _init(
		board: BattleBoard, panels: UnitPanels, effects: EffectSpawner,
		auras: StatusAuras) -> void:
	_board = board
	_panels = panels
	_effects = effects
	_auras = auras


func show_enemy_death(index: int) -> void:
	AudioManager.play_sfx("enemy_death")
	_panels.update_enemy(index)
	_auras.clear("enemy_%d" % index)
	var node := _board.enemy_char(index)
	if node == null:
		return
	var enemy: Resource = BattleManager.get_enemy(index)
	var is_boss: bool = enemy != null and enemy.grade == EnemyResource.Grade.BOSS
	_fall(node, "boss_death" if is_boss else "death")


func show_hero_death(hero_id: String) -> void:
	AudioManager.play_sfx("hero_death")
	_panels.update_hero(hero_id)
	_auras.clear(hero_id)
	var panel := _hero_entry(hero_id).get("panel") as ColorRect
	if panel != null:  # 흰 섬광 → 회색
		panel.modulate = Color(1.5, 1.5, 1.5)
		var tw := panel.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(panel, "modulate", _DEAD_PANEL, 0.5)
	var node := _board.unit_node(hero_id)
	if node != null:
		_fall(node, "death")


func show_hero_revived(hero_id: String) -> void:
	var node := _board.unit_node(hero_id)
	var entry := _hero_entry(hero_id)
	if not entry.is_empty():
		UnitSlot.set_shown(entry, true)
		entry["panel"].modulate = Color(1.0, 1.0, 1.0)  # 사망 시 회색화 복원
		if node != null and node.has_method("clear_grayscale"):
			node.clear_grayscale()
			UnitMotion.play(node, "idle")
		_panels.update_hero(hero_id)
	if node == null:
		return
	node.visible = true
	node.modulate = Color(1, 1, 1)
	_effects.play_at("revive", node)
	if node.has_node("AnimationPlayer"):
		(node.get_node("AnimationPlayer") as AnimationPlayer).stop()
		UnitMotion.play_clip(node, "idle")


# AnimationPlayer 의 'death' 는 그림을 안 보이게 만들어 쓰지 않는다. 이펙트와 함께 서서히 회색으로 바꿔 남긴다.
func _fall(node: Node2D, effect: String) -> void:
	GroundShadow.fade_out(node)
	_effects.play_at(effect, node)
	UnitMotion.play(node, "death")
	if node.has_method("set_dead_grayscale"):
		node.set_dead_grayscale(_GRAY_TIME)
	kill_shown.emit(node.global_position)


func _hero_entry(hero_id: String) -> Dictionary:
	for entry: Dictionary in _board.hero_slots:
		if entry["hero_id"] == hero_id:
			return entry
	return {}
