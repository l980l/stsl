# scenes/battle/feedback/popups.gd
# 캐릭터 머리 위로 튀어 올랐다 사라지는 글자 (피해·회복·상태 이름).
extends RefCounted

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const DEFAULT_SIZE := 36
const _Z := 1800  # 호버 카드(1700) 위, 토스트(2000) 아래
const _STACK_STEP := 32.0
const _DAMAGE := Color(1.00, 0.31, 0.31)  # rgba(255,80,80)
const _BLOCKED := Color(0.55, 0.78, 1.00)  # rgba(140,200,255)
const _HEAL := Color(0.71, 1.00, 0.35)  # rgba(180,255,90) lime
const _CRIT := Color(1.0, 0.85, 0.3)
# halo 레이어 N장 — 각 outline 점점 작게, alpha 점점 진하게 → 글자 윤곽 부드러운 글로우
const _HALO_LAYERS := [
	{"outline": 48, "alpha": 0.05},
	{"outline": 36, "alpha": 0.08},
	{"outline": 26, "alpha": 0.13},
	{"outline": 18, "alpha": 0.20},
	{"outline": 11, "alpha": 0.28},
	{"outline": 6, "alpha": 0.40},
]

var _board: BattleBoard
var _stack: Dictionary = {}  # 대상 → 떠 있는 글자 수. 겹치면 아래로 민다
var _font: Font = null
var _text_settings: Dictionary = {}  # font_size → LabelSettings
var _halo_settings: Dictionary = {}  # "크기_외곽선_색" → LabelSettings


func _init(board: BattleBoard) -> void:
	_board = board


func show_damage(pos: Vector2, amount: int, is_crit: bool, stack_key: String) -> void:
	if amount == 0:
		show_text(pos, tr("keyword.block"), _BLOCKED, DEFAULT_SIZE, stack_key)
		# 완전 차단 — 방패로 막는 소리 (방어도를 얻는 소리 "block" 과 별개)
		AudioManager.play_sfx("block_hit")
	elif is_crit and amount > 0:
		show_text(pos, "CRIT %d" % amount, _CRIT, 48, stack_key)
	else:
		show_text(pos, str(amount), _DAMAGE, DEFAULT_SIZE, stack_key)


func show_heal(pos: Vector2, amount: int, stack_key: String) -> void:
	show_text(pos, "+" + str(amount), _HEAL, DEFAULT_SIZE, stack_key)


## punch 는 커지는 시간(초), rise 는 떠오르는 높이
func show_text(
		pos: Vector2, text: String, color: Color, font_size: int, stack_key: String,
		punch := 0.15, rise := 60.0) -> void:
	var count: int = _stack.get(stack_key, 0)
	_stack[stack_key] = count + 1
	var tint := Color.WHITE.lerp(color, 0.15)  # 본 글씨는 거의 흰색 — 종류 색 15% 만 섞음
	var container := Node2D.new()
	container.z_index = _Z
	_board.stage.add_child(container)
	if not PixelSprite.enabled:
		_add_halo(container, text, font_size, color)
	var lbl := _add_text(container, text, font_size, color)
	lbl.modulate = tint * 1.4
	container.position = Vector2(pos.x + randf_range(-15.0, 15.0), pos.y + count * _STACK_STEP)
	container.scale = Vector2.ZERO
	# scale punch + 등장 하이라이트 + 부동/페이드
	var tw := _board.stage.create_tween()
	tw.tween_property(container, "scale", Vector2(1.3, 1.3), punch) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(container, "scale", Vector2(1.0, 1.0), 0.12)
	tw.chain().set_parallel(true)
	tw.tween_property(lbl, "modulate", tint, 0.18)
	tw.tween_property(container, "position:y", container.position.y - rise, 1.05)
	tw.tween_property(container, "modulate:a", 0.0, 1.05)
	tw.chain().tween_callback(_finish.bind(container, stack_key))


func _finish(container: Node2D, stack_key: String) -> void:
	container.queue_free()
	_stack[stack_key] = maxi(0, _stack.get(stack_key, 1) - 1)


func _add_text(container: Node2D, text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	if PixelSprite.enabled:
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", font_size)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		# 번지는 빛 대신 한 점 외곽선
		lbl.add_theme_color_override("font_outline_color", color.darkened(0.7))
		BattleDots.attach_text(lbl, false, true)
	else:
		lbl.label_settings = _text_style(font_size)
	container.add_child(lbl)
	lbl.reset_size()
	lbl.position = -lbl.size * lbl.scale / 2.0
	return lbl


func _add_halo(container: Node2D, text: String, font_size: int, color: Color) -> void:
	for layer: Dictionary in _HALO_LAYERS:
		var halo := Label.new()
		halo.text = text
		halo.label_settings = _halo_style(font_size, layer["outline"], color)
		halo.modulate.a = layer["alpha"]
		container.add_child(halo)
		halo.reset_size()
		halo.position = -halo.size / 2.0


# 상태 이름·방어 글자는 번역문이라 한글·한자·키릴 문자가 온다. Cinzel 에 없는 글자는 Noto 로 넘긴다.
func _popup_font() -> Font:
	if _font == null:
		_font = SacredTheme.make_font("Cinzel-Bold.ttf")
	return _font


func _text_style(font_size: int) -> LabelSettings:
	if not _text_settings.has(font_size):
		var style := LabelSettings.new()
		style.font = _popup_font()
		style.font_size = font_size
		_text_settings[font_size] = style
	return _text_settings[font_size]


# outline 만으로 글자 윤곽 글로우 (글자 자체는 투명)
func _halo_style(font_size: int, outline: int, color: Color) -> LabelSettings:
	var key := "%d_%d_%08x" % [font_size, outline, color.to_rgba32()]
	if not _halo_settings.has(key):
		var style := LabelSettings.new()
		style.font = _popup_font()
		style.font_size = font_size
		style.font_color = Color(color.r, color.g, color.b, 0.0)
		style.outline_color = color
		style.outline_size = outline
		_halo_settings[key] = style
	return _halo_settings[key]
