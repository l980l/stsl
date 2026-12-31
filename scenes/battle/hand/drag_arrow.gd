# scenes/battle/hand/drag_arrow.gd
# 끌고 있는 카드에서 마우스까지 흐르는 휜 화살표. 머리는 커서가 대신하므로 몸통(꺾쇠)만 그린다.
extends RefCounted

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _CHEVRON := preload("res://assets/art/ui/arrow_chevron.svg")
const _COUNT := 8
const _SPEED := 0.165  # 초당 흐르는 몫
const _Z := 1550
const _BEND := Vector2(0, -200.0)
const _LENGTH := 0.88  # 커서에 닿기 전에 끝난다

var start := Vector2.ZERO
var end := Vector2.ZERO

var _board: BattleBoard
var _chevrons: Array[Sprite2D] = []
var _flow := 0.0


func _init(board: BattleBoard) -> void:
	_board = board


func show() -> void:
	for i in range(_COUNT):
		var chevron := Sprite2D.new()
		chevron.texture = IconUtils.get_ui_icon("arrow_chevron")
		chevron.texture_filter = (
				CanvasItem.TEXTURE_FILTER_NEAREST if IconUtils.is_pixel_icon(chevron.texture)
				else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
		chevron.scale = Vector2(0.15 if i % 2 == 0 else -0.15, 0.15)
		chevron.modulate = Color(1.0, 1.0, 1.0, 0.0)
		chevron.z_index = _Z
		_board.add_ui(chevron)
		_chevrons.append(chevron)


func clear() -> void:
	for chevron: Sprite2D in _chevrons:
		chevron.queue_free()
	_chevrons.clear()
	_flow = 0.0


func is_shown() -> bool:
	return not _chevrons.is_empty()


func advance(delta: float, color: Color) -> void:
	_flow = fmod(_flow + delta * _SPEED, 1.0)
	var control := (start + end) * 0.5 + _BEND
	for i in range(_chevrons.size()):
		var share := fmod(_flow + float(i) / float(_chevrons.size()), 1.0)
		var t := share * _LENGTH
		var pos := (
				(1.0 - t) * (1.0 - t) * start + 2.0 * (1.0 - t) * t * control + t * t * end)
		var tangent := 2.0 * (1.0 - t) * (control - start) + 2.0 * t * (end - control)
		_draw_chevron(_chevrons[i], share, pos, tangent.normalized().angle(), color)


func _draw_chevron(
		chevron: Sprite2D, share: float, pos: Vector2, angle: float, color: Color) -> void:
	if PixelSprite.enabled:
		chevron.texture = BattleDots.chevron(roundi(lerpf(3.0, 11.0, share)), angle)
		chevron.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chevron.position = (pos * 0.5).round() * 2.0
		chevron.rotation = 0.0
		chevron.scale = Vector2(2, 2)
		chevron.modulate = Color(color, minf(share * 1.4, 1.0))
		return
	chevron.position = pos.round()
	chevron.rotation = angle
	chevron.scale = (
			Vector2.ONE * lerpf(0.08, 0.5, share) * _CHEVRON.get_width()
			/ chevron.texture.get_width())
	chevron.modulate = Color(color, share)
