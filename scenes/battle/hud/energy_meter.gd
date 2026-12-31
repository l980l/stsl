# scenes/battle/hud/energy_meter.gd
# 지금 차례인 영웅의 에너지. 손패 구분선 높이에 맞춘다.
extends HBoxContainer

const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const CENTER_X := Layout.WINDOW_W - 110  # 덱 보기·턴 종료 단추도 이 줄에 맞춘다
const TOP := Layout.BOTTOM_Y - 26
const HEIGHT := 38
const _WIDTH := 216
const _ICON_SIZE := 29.0

var _icon := TextureRect.new()
var _label := Label.new()


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 17)
	position = Vector2(CENTER_X - _WIDTH / 2.0, TOP)
	size = Vector2(_WIDTH, HEIGHT)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_label.theme_type_variation = "EyebrowLabel"
	_label.add_theme_font_size_override("font_size", 26)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.text = "0/3"
	add_child(_label)
	BattleDots.attach_text(_label, true)
	refresh_look()


func show_energy(amount: int, separator: String = " / ") -> void:
	_label.text = str(amount) + separator + str(DeckManager.MAX_ENERGY)


## 픽셀 그림은 스스로 금색이라 색을 입히지 않는다.
func refresh_look() -> void:
	_icon.texture = IconUtils.get_energy_icon()
	_icon.texture_filter = IconUtils.icon_filter(_icon.texture)
	IconUtils.fit_icon(_icon, _ICON_SIZE)
	_icon.modulate = (
			Color.WHITE if IconUtils.is_pixel_icon(_icon.texture) else SacredPalette.BRASS_300)
