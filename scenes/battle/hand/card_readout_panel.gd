# scenes/battle/hand/card_readout_panel.gd
# 올려 두거나 끌고 있는 카드가 실제로 얼마의 효과를 내는지 보여 주는 왼쪽 상자.
extends PanelContainer

const CardReadout := preload("res://scenes/battle/battle_card_readout.gd")

var card: Resource = null
var target := -1  # 겨누고 있는 적 번호. 없으면 -1
var locked := false  # 버릴 카드를 고르는 동안에는 띄우지 않는다
var body := Label.new()

var _title := Label.new()


func _init() -> void:
	name = "CardDecisionReadout"
	position = Vector2(24, 560)
	custom_minimum_size = Vector2(420, 0)
	size = Vector2(420, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", _make_style())
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 6)
	add_child(stack)
	_title.add_theme_font_size_override("font_size", 24)
	_title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.64))
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_title)
	body.add_theme_font_size_override("font_size", 21)
	body.add_theme_color_override("font_color", Color(0.94, 0.94, 0.96))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(body)
	hide()


func show_card(new_card: Resource, new_target: int = -1) -> void:
	if not _can_show(new_card):
		clear()
		return
	card = new_card
	target = new_target
	var info := CardReadout.describe(card, BattleManager, DeckManager, target)
	_title.text = tr("battle.readout.title") % tr(card.card_name)
	body.text = "\n".join(info.lines)
	show()


func clear() -> void:
	card = null
	target = -1
	hide()


## 손패나 상태가 바뀌었을 때 떠 있는 내용을 다시 계산한다.
func refresh() -> void:
	if card != null:
		show_card(card, target)


## 카드를 냈거나 차례가 넘어갔으면 닫는다.
func clear_if_stale() -> void:
	if card != null and not _can_show(card):
		clear()


func _can_show(shown: Resource) -> bool:
	return (
			shown != null
			and BattleManager.is_player_turn
			and BattleManager.is_battle_active
			and not locked
			and DeckManager.get_hand(shown.owner_id).has(shown))


func _make_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.047, 0.09, 1.0)
	style.border_color = SacredPalette.BRASS_500
	style.set_border_width_all(1)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style
