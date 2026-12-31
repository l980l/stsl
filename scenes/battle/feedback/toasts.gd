# scenes/battle/feedback/toasts.gd
# 화면 가운데 알림: 신화 시그니처, 몬스터 장치, 빼앗긴 카드, 건너뛴 차례, 승패.
# UI 층에 놓아 영웅을 확대해도 밀리지 않는다.
extends RefCounted

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const BattleText := preload("res://scenes/battle/chips/battle_text.gd")
const IconDisc := preload("res://scenes/battle/chips/icon_disc.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
# 알림의 윗변. 위 배너와, 확대했을 때 가운데 영웅의 이름·체력 막대 사이 빈 띠다.
const TOP := 150.0
const _GROUP := "center_toast"
const _Z := 2000  # popup 위, debug 아래
const _FADE_IN := 0.225
const _GOLD := Color(1.0, 0.85, 0.3)
const _CORAL := Color(1.0, 0.6, 0.4)
const _VICTORY_ICON := [Color(1.0, 0.89, 0.48), Color(0.88, 0.6, 0.12)]
const _VICTORY_ICON_SIZE := 92.0
const _DEFEAT_ICON := [Color(0.85, 0.23, 0.25), Color(0.62, 0.62, 0.66)]

var _board: BattleBoard


func _init(board: BattleBoard) -> void:
	_board = board


## 아이콘과 글 한 줄 — 신화 시그니처와 몬스터 장치가 같이 쓴다. 떴다가 스스로 사라진다.
func show_center(text: String, color: Color, icon: Texture2D, icon_colors: Array) -> Control:
	var toast := HBoxContainer.new()
	toast.alignment = BoxContainer.ALIGNMENT_CENTER
	toast.add_theme_constant_override("separation", 12)
	toast.modulate = Color(1, 1, 1, 0.0)  # fade(a)만, 색은 아이콘 그라데이션·라벨이 담당
	toast.z_index = _Z
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.position = Vector2(Layout.WINDOW_W / 2.0 - 200, TOP)
	toast.size = Vector2(400, 60)
	if icon != null:
		toast.add_child(IconDisc.make(icon, icon_colors, 46))
	var lbl := Label.new()
	lbl.text = text
	lbl.theme_type_variation = "TitleLabel"
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.modulate = color
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(lbl)
	lbl.set_meta("dot_color", Color.WHITE)
	BattleDots.attach_text(lbl)
	_board.add_ui(toast)
	_stack(toast)
	_fade(toast, 1.5, 0.525)
	return toast


## 몬스터 장치가 보낸 알림
func on_mechanic(_enemy_index: int, text_key: String, args: Array, icon: String) -> void:
	var toast := show_center(
			BattleText.trf(text_key, args), _GOLD, IconDisc.texture_of(icon), IconDisc.shade(_GOLD))
	toast.add_to_group("mech_toast")


## 적이 카드를 이번 전투 동안 없앴다.
func on_cards_exhausted(card_names: Array) -> void:
	var text := "%s\n%s" % [tr("battle.notify.cards_exhausted"), ", ".join(card_names)]
	var toast := _make_label(text, 26, _CORAL, Vector2(600, 80))
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var head := 0.0
	if PixelSprite.enabled:  # 글 속 ❌ 대신 도트 그림을 글 위에 놓는다
		head = 30.0
		toast.text = text.trim_prefix("❌ ")
		var mark := TextureRect.new()
		mark.texture = IconUtils.get_ui_icon("svc_remove")
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		IconUtils.place_icon(mark, Rect2(toast.size.x * 0.5 - 14.0, -30.0, 28, 28), 28.0)
		toast.add_child(mark)
	BattleDots.attach_text(toast)
	_board.add_ui(toast)
	_stack(toast, head)
	_fade(toast, 3.0, 0.6)


## 스턴 등으로 영웅 차례가 저절로 끝났다.
func show_turn_skipped(hero_id: String) -> void:
	var text := BattleText.trf("battle.toast.stunned", BattleText.hero_name(hero_id))
	var toast := _make_label(text, 28, _GOLD, Vector2(500, 50))
	BattleDots.attach_text(toast)
	_board.add_ui(toast)
	_stack(toast)
	_fade(toast, 1.2, 0.45)


## 승리 — 배너 아래 아이콘
func show_victory() -> void:
	var tex: Texture2D = IconUtils.get_toast_icon("victory")
	if tex == null:
		return
	var icon := IconDisc.make(tex, _VICTORY_ICON, int(_VICTORY_ICON_SIZE))
	icon.modulate = Color(1, 1, 1, 0.0)  # fade(a)만 — 자식(원반+글리프)에 전파
	icon.z_index = 50  # UI 층 안의 위쪽 — 암전 오버레이는 층이 달라 함께 덮는다
	icon.size = Vector2.ONE * _VICTORY_ICON_SIZE
	icon.position = Vector2(Layout.WINDOW_W / 2.0, 132.0) - icon.size * 0.5
	_board.add_ui(icon)
	var tw := _board.stage.create_tween()
	tw.tween_property(icon, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.5)
	tw.tween_property(icon, "modulate:a", 0.0, 0.5)
	tw.tween_callback(icon.queue_free)


## 패배 — 화면을 어둡게 하고 글을 띄운다. 다 뜨면 돌려준 신호가 온다.
func show_defeat() -> Signal:
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.name = "_DefeatOverlay"
	_board.stage.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	var lbl := Label.new()
	lbl.text = tr("battle.msg_defeat")
	lbl.theme_type_variation = "TitleLabel"
	lbl.add_theme_font_size_override("font_size", 72)
	lbl.add_theme_color_override("font_color", SacredPalette.BLOOD_300)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center(lbl, Rect2(-400.0, -60.0, 800.0, 120.0))
	lbl.modulate.a = 0.0
	lbl.scale = Vector2(1.2, 1.2)
	layer.add_child(lbl)
	var icon := IconDisc.make(IconUtils.get_toast_icon("defeat"), _DEFEAT_ICON, 104)
	icon.modulate = Color(1, 1, 1, 0.0)
	_center(icon, Rect2(-52.0, -168.0, 104.0, 104.0))
	layer.add_child(icon)
	var icon_tw := _board.stage.create_tween()
	icon_tw.tween_interval(0.3)
	icon_tw.tween_property(icon, "modulate:a", 0.9, 0.6)
	var tw := layer.create_tween().set_parallel(true)
	tw.tween_property(dim, "color:a", 0.88, 0.6)
	tw.tween_property(lbl, "modulate:a", 1.0, 0.5).set_delay(0.2)
	tw.tween_property(lbl, "scale", Vector2(1.0, 1.0), 0.5) \
			.set_delay(0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw.finished


# 화면 가운데를 (0, 0) 으로 본 자리
func _center(node: Control, rect: Rect2) -> void:
	node.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	node.offset_left = rect.position.x
	node.offset_top = rect.position.y
	node.offset_right = rect.end.x
	node.offset_bottom = rect.end.y


func _make_label(text: String, font_size: int, color: Color, box: Vector2) -> Label:
	var toast := Label.new()
	toast.text = text
	toast.theme_type_variation = "TitleLabel"
	toast.add_theme_font_size_override("font_size", font_size)
	toast.modulate = color
	toast.z_index = _Z
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.position = Vector2((Layout.WINDOW_W - box.x) / 2.0, TOP)
	toast.size = box
	return toast


func _fade(toast: Control, hold: float, fade_out: float) -> void:
	var tw := _board.stage.create_tween()
	tw.tween_property(toast, "modulate:a", 1.0, _FADE_IN)
	tw.tween_interval(hold)
	tw.tween_property(toast, "modulate:a", 0.0, fade_out)
	tw.tween_callback(toast.queue_free)


# 알림끼리 겹치지 않게, 떠 있는 알림을 피해 가장 위의 빈자리에 놓는다. head = 알림 위로 튀어나온 그림의 높이.
func _stack(toast: Control, head: float = 0.0) -> void:
	# 줄이 늘어난 글은 놓기 전에 높이를 맞춘다
	toast.size.y = maxf(toast.size.y, toast.get_combined_minimum_size().y)
	var y := TOP
	var moved := true
	while moved:
		moved = false
		for other: Control in _board.stage.get_tree().get_nodes_in_group(_GROUP):
			if other.is_queued_for_deletion():
				continue
			var top: float = other.position.y - float(other.get_meta("toast_head"))
			var bottom: float = other.position.y + other.size.y
			if y - head < bottom and y + toast.size.y > top:
				y = bottom + head
				moved = true
	toast.position.y = y
	toast.set_meta("toast_head", head)
	toast.add_to_group(_GROUP)
