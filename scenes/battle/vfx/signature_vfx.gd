# scenes/battle/vfx/signature_vfx.gd
# 신화 시그니처가 발동했을 때의 알림과 이펙트.
extends RefCounted

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const SignatureBadge := preload("res://scenes/battle/chips/signature_badge.gd")
const Toasts := preload("res://scenes/battle/feedback/toasts.gd")
const _SCREEN_CENTER := Vector2(Layout.WINDOW_W / 2.0, Layout.WINDOW_H / 2.0)

# 같은 시그니처는 한 턴에 한 번만 알린다 (다중 적 동시 발동 시 중복 방지)
var shown_this_turn: Dictionary = {}

var _board: BattleBoard
var _effects: EffectSpawner
var _toasts: Toasts


func _init(board: BattleBoard, effects: EffectSpawner, toasts: Toasts) -> void:
	_board = board
	_effects = effects
	_toasts = toasts


func on_fired(enemy_index: int, signature: String, target_hero_id: String = "") -> void:
	if shown_this_turn.has(signature):
		return
	shown_this_turn[signature] = true
	_toasts.show_center(
			tr("battle.signature.%s.toast" % signature), SignatureBadge.COLORS[signature],
			IconUtils.get_signature_icon(signature), SignatureBadge.gradient(signature))
	play(enemy_index, signature, target_hero_id)


func play(enemy_index: int, signature: String, target_hero_id: String) -> void:
	var caster := _board.enemy_char(enemy_index)
	var at := _SCREEN_CENTER
	var foot := at + Vector2(0.0, 60.0)
	if caster != null:
		at = caster.global_position
		foot = BattleBoard.foot_pos(caster)
	match signature:
		"ragnarok":
			_play_ragnarok()
		"karma":
			_play_karma(at, foot)
		"egyptian_curse":
			_play_curse(target_hero_id)
		"kekkai":
			var fx := _effects.make("kekkai", foot)
			fx.lead = fx.BARRIER_DELAY  # 공격을 막은 그 순간에 결계가 서 있어야 한다
			fx.play(at, at)
		_:  # 그리스 휴브리스(황금 고리와 번개), 도교 음양(머리 위 태극)
			_effects.play(signature, at, at, foot)


# 북유럽 — 살아있는 모든 적에게 불티
func _play_ragnarok() -> void:
	var kind := "ragnarok"
	for i in range(_board.enemy_chars.size()):
		var enemy := _board.enemy_char(i)
		if enemy != null and BattleManager.is_enemy_alive(i):
			_effects.play_at(kind, enemy)
			kind = "ragnarok_quiet"


# 불교 — 시체(적)에서 모든 영웅에게 가는 여러 빛줄기
func _play_karma(at: Vector2, foot: Vector2) -> void:
	var heroes := _board.living_hero_positions()
	if heroes.is_empty():
		heroes = [_board.first_living_hero_pos()]
	var fx := _effects.make("karma", foot)
	fx.set_hero_positions(heroes)
	fx.lead = fx.BEAMS_DELAY  # 피해는 이미 들어갔다. 모으는 동작을 건너뛰고 빛줄기부터 보인다
	fx.play(at, heroes[0])


# 이집트 — 취약에 걸린 그 영웅의 머리 위 (모르면 첫 영웅)
func _play_curse(target_hero_id: String) -> void:
	var hero := _board.unit_node(target_hero_id)
	if hero != null:
		_effects.play_at("egyptian_curse", hero)
	elif _board.first_living_hero_pos() != Vector2.ZERO:
		var at := _board.first_living_hero_pos()
		_effects.play("egyptian_curse", at, at, _board.first_living_hero_foot())
