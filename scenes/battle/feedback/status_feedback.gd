# scenes/battle/feedback/status_feedback.gd
# 상태이상이 걸리거나 바뀐 순간의 반응. 날아가는 이펙트는 card_vfx / intent_vfx 가 이미 띄웠고,
# 여기서는 닿는 순간의 글자·색·동작과 머리 위에 남는 것을 맡는다.
extends RefCounted

signal card_damage_changed  # 카드에 적힌 피해량을 다시 계산해야 한다

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const HitFeedback := preload("res://scenes/battle/feedback/hit_feedback.gd")
const Popups := preload("res://scenes/battle/feedback/popups.gd")
const StatusAuras := preload("res://scenes/battle/vfx/status_auras.gd")
const UnitMotion := preload("res://scenes/battle/vfx/unit_motion.gd")
const UnitPanels := preload("res://scenes/battle/board/unit_panels.gd")
# 상태가 걸리는 순간의 몸동작. 나머지(병사 수 등)는 동작이 없다.
const _MOTIONS := {
	"strength": "buff", "morale": "buff", "speed_bonus": "buff", "counter_block": "buff",
	"counter_pending": "buff", "double_action": "buff",
	"weak": "debuff", "vulnerable": "debuff", "poison": "debuff", "charm": "debuff",
	"enthrall": "debuff", "taunt": "debuff", "speed_penalty": "debuff", "stun": "debuff",
	"heal_block": "debuff", "silence": "debuff",
}
# 글자가 뜨는 상태의 색 (VFX HTML 톤 — 채도 낮춤 + 밝기 ↑). 이름은 status.<상태>.name
const _COLORS := {
	"weak": Color(0.561, 0.702, 0.612),  # #8fb39c  약화 VFX 색 (병든 sage)
	"vulnerable": Color(0.851, 0.290, 0.314),  # #d94a50  취약 VFX 색 (핏빛 적)
	"poison": Color(0.71, 1.00, 0.35),  # rgba(180,255,90)  라임
	"strength": Color(1.00, 0.92, 0.62),  # rgba(255,235,160) 따뜻한 골드
	"charm": Color(1.00, 0.60, 0.85),  # rgba(255,153,217) 로즈핑크
	"enthrall": Color(1.00, 0.30, 0.34),  # rgba(255,77,87) 붉은 적색 — 매혹 폭주
	"taunt": Color(1.00, 0.62, 0.32),  # rgba(255,158,82)  코랄
	"morale": Color(1.00, 0.95, 0.65),  # rgba(255,242,166) 옅은 골드
	"counter_block": Color(0.60, 0.85, 1.00),  # rgba(153,217,255) 부드러운 하늘
	"speed_bonus": Color(0.55, 0.88, 1.00),  # rgba(140,225,255) 부드러운 청록 (가속)
	"speed_penalty": Color(0.65, 0.72, 0.85),  # rgba(166,184,217) 차분한 청회 (둔화)
	"stun": Color(1.00, 0.85, 0.45),  # rgba(255,217,115) 부드러운 황금
	"tokens": Color(0.85, 0.78, 1.00),  # rgba(217,199,255) 부드러운 라일락 (소환)
	"counter_pending": Color(1.00, 0.85, 0.30),  # rgba(255,217,77)  황금 — 카운터 대기
	"double_action": Color(1.00, 0.82, 0.40),  # rgba(255,209,102) 풍부한 골드 — 2회 행동
	"heal_block": Color(1.00, 0.45, 0.55),  # rgba(255,115,140) 강한 핑크 — 회복 차단
	"silence": Color(0.65, 0.70, 0.90),  # rgba(166,179,230) 차분한 보라 — 침묵
}
# 강력 CC — 새로 걸리거나 늘 때만 머리 위에 크게 한 번 더 뜬다 (상태 이름 + "!").
const _STRONG_CC := ["taunt", "silence", "heal_block"]
const _BIG_SIZE := 64
const _NAME_SIZE := 32
const _DAMAGE_STATUSES := ["weak", "vulnerable", "strength"]

var _board: BattleBoard
var _panels: UnitPanels
var _effects: EffectSpawner
var _auras: StatusAuras
var _hits: HitFeedback
var _popups: Popups
var _strong_cc_stacks: Dictionary = {}  # "대상:상태" → 지난번 중첩


func _init(
		board: BattleBoard, panels: UnitPanels, effects: EffectSpawner, auras: StatusAuras,
		hits: HitFeedback, popups: Popups) -> void:
	_board = board
	_panels = panels
	_effects = effects
	_auras = auras
	_hits = hits
	_popups = popups


func on_status_applied(target: String, status: String, stacks: int) -> void:
	var node := _board.unit_node(target)
	var is_enemy := target.begins_with("enemy_")
	if stacks > 0 and _MOTIONS.has(status) and not BattleManager.status_dropping:
		UnitMotion.play(node, _MOTIONS[status])
	if is_enemy:
		var index := target.trim_prefix("enemy_").to_int()
		_panels.refresh_enemy_status(index)
		_panels.update_enemy(index)  # strength/weak/counter_pool 등은 의도의 수치도 바꾼다
	else:
		_panels.refresh_hero_status(target)
	if _COLORS.has(status):
		var color: Color = _COLORS[status]
		if stacks > 0:
			_show_name(target, status)
		_hits.flash(node, Color(color, 0.85), 0.45)
	if not is_enemy and status == "counter_pending" and stacks > 0 and node != null:
		_show_counter_ready(node)
	if status in _DAMAGE_STATUSES:
		card_damage_changed.emit()
	_auras.update(status, target, stacks)
	_show_strong_cc(target, status, stacks, node)


func _show_name(target: String, status: String) -> void:
	var pos := _board.popup_pos(target)
	if not pos.is_finite():
		return
	var text := tr("status.%s.name" % status)
	if status == "stun":
		_popups.show_text(pos, text + "!", _COLORS[status], _BIG_SIZE, target, 0.18, 55.0)
	else:
		_popups.show_text(pos, text, _COLORS[status], _NAME_SIZE, target, 0.18, 55.0)


# 반격 준비 — 다른 이펙트와 달리 영웅 바로 앞에 뜬다.
func _show_counter_ready(node: Node2D) -> void:
	var fx := _effects.make("counter_ready")
	fx.z_as_relative = false
	fx.z_index = node.z_index + 1
	fx.play(node.global_position, node.global_position)


func _show_strong_cc(target: String, status: String, stacks: int, node: Node2D) -> void:
	if not status in _STRONG_CC:
		return
	var key := "%s:%s" % [target, status]
	var before: int = _strong_cc_stacks.get(key, 0)
	_strong_cc_stacks[key] = stacks
	if stacks <= before or node == null:
		return  # 줄거나 그대로면 띄우지 않는다
	_popups.show_text(
			node.global_position + Vector2(0.0, -110.0), tr("status.%s.name" % status) + "!",
			_COLORS[status], _BIG_SIZE, "strong_cc:%s" % target)
