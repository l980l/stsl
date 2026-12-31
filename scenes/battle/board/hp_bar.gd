# scenes/battle/board/hp_bar.gd
# HP 막대 하나. 채움·잃은 만큼의 흔적·방어도 덧칠·낮은 체력의 숨쉬는 빛을 스스로 그린다.
# 자식 이름(Fill, Fill/Bloom, Ghost, Shield)은 battle_dots.gd 의 도트 막대가 읽는다.
extends Control

const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const HpBarSkin := preload("res://scenes/battle/board/hp_bar_skin.gd")
const _HEIGHT := 18.0  # HP 숫자(FS_SMALL + 외곽선)가 바 안에 들어가 테두리에 걸리지 않는 높이
const _BLOOM_PAD := 8.0
const _LOW := 0.40
const _CRITICAL := 0.15
const _NOTCHES := [16.66, 33.33, 50.0, 66.66, 83.33]
const _BOSS_NOTCHES := [25.0, 50.0, 75.0]

var _skin: HpBarSkin
var _is_boss: bool
var _fill: TextureRect
var _bloom_mat: ShaderMaterial
var _ghost: ColorRect
var _shield: TextureRect
var _prev_ratio := -1.0  # 아직 그린 적이 없으면 음수
var _pulse_tween: Tween = null
var _ghost_tween: Tween = null


func _init(skin: HpBarSkin, pos: Vector2, width: float, is_boss: bool) -> void:
	_skin = skin
	_is_boss = is_boss
	position = pos
	size = Vector2(width, _HEIGHT)
	clip_contents = false
	var bg := ColorRect.new()
	bg.size = size
	bg.color = SacredPalette.INK_1000
	add_child(bg)
	_build_fill()
	_build_overlays()
	var notches: Array = _BOSS_NOTCHES if is_boss else _NOTCHES
	_build_notches(notches)
	_build_border()
	BattleDots.attach_bar(self, is_boss, notches)


## 체력과 방어도가 바뀌었을 때 부른다.
func show_health(hp: int, max_hp: int, block: int) -> void:
	var ratio: float = float(hp) / float(max_hp) if max_hp > 0 else 0.0
	_fill.size.x = size.x * ratio
	_apply_state(ratio)
	_leave_ghost(ratio)
	_apply_shield(ratio, float(block) / float(max_hp) if block > 0 and max_hp > 0 else 0.0)


func _build_fill() -> void:
	# Fill (베이스 그라데이션)
	_fill = _make_layer("Fill", _skin.gradient("boss" if _is_boss else "std_normal"))
	_fill.size = size
	add_child(_fill)
	# Bloom (Fill 자식 — fill width 따라 수축, 8px halo, show_behind_parent로 fill이 no-glow 영역 덮음)
	var bloom := ColorRect.new()
	bloom.name = "Bloom"
	bloom.color = Color.WHITE
	bloom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bloom.offset_left = -_BLOOM_PAD
	bloom.offset_top = -_BLOOM_PAD
	bloom.offset_right = _BLOOM_PAD
	bloom.offset_bottom = _BLOOM_PAD
	bloom.show_behind_parent = true
	bloom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bloom_mat = ShaderMaterial.new()
	_bloom_mat.shader = _skin.bloom_shader()
	_bloom_mat.set_shader_parameter("intensity", 0.35)
	_bloom_mat.set_shader_parameter("glow_color", Color(SacredPalette.BLOOD_400, 1.0))
	_fit_bloom(size)
	bloom.material = _bloom_mat
	_fill.add_child(bloom)
	# Highlight (Fill 위쪽 절반 — Fill 자식이라 Fill width 따라감)
	var highlight := _make_layer("Highlight", _skin.highlight())
	highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fill.add_child(highlight)


func _build_overlays() -> void:
	# Ghost (최근 데미지 트레일)
	_ghost = ColorRect.new()
	_ghost.name = "Ghost"
	_ghost.color = Color(SacredPalette.BLOOD_300, 0.35)
	_ghost.size = Vector2(0, size.y)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ghost)
	# Shield (체력 오른쪽에 붙는 본 색 줄무늬 오버레이)
	_shield = TextureRect.new()
	_shield.name = "Shield"
	_shield.texture = _skin.shield()
	_shield.stretch_mode = TextureRect.STRETCH_TILE
	_shield.size = Vector2(0, size.y)
	_shield.visible = false
	_shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shield)


func _build_notches(percents: Array) -> void:
	for percent: float in percents:
		var notch := ColorRect.new()
		notch.position = Vector2(size.x * percent / 100.0, 0)
		notch.size = Vector2(1, size.y)
		notch.color = Color(0.91, 0.78, 0.47, 0.4) if _is_boss else Color(0, 0, 0, 0.6)
		notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(notch)


func _build_border() -> void:
	var border := Panel.new()
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 바 내부(채움·노치) 위, HP 라벨(바보다 10 위) 아래.
	border.z_index = 5
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = SacredPalette.BRASS_500 if _is_boss else SacredPalette.BRASS_700
	style.set_border_width_all(1)
	border.add_theme_stylebox_override("panel", style)
	add_child(border)


func _make_layer(layer_name: String, tex: Texture2D) -> TextureRect:
	var layer := TextureRect.new()
	layer.name = layer_name
	layer.texture = tex
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_SCALE
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return layer


# 빛이 퍼지는 폭을 채움 크기에 맞춘다 (split 방지)
func _fit_bloom(fill_size: Vector2) -> void:
	_bloom_mat.set_shader_parameter("inner", Vector2(
			_BLOOM_PAD / (maxf(fill_size.x, 0.001) + _BLOOM_PAD * 2.0),
			_BLOOM_PAD / (maxf(fill_size.y, 0.001) + _BLOOM_PAD * 2.0)))


# 체력 비율에 따른 그라데이션·글로우 색·펄스
func _apply_state(ratio: float) -> void:
	if _pulse_tween != null:
		_pulse_tween.kill()
		_pulse_tween = null
	_fill.modulate = Color.WHITE
	if ratio <= 0.0:  # 사망 시 bloom 완전히 끔
		_bloom_mat.set_shader_parameter("intensity", 0.0)
		return
	_fit_bloom(_fill.size)
	var glow := SacredPalette.BLOOD_400
	if _is_boss:
		_fill.texture = _skin.gradient("boss")
	elif ratio > _LOW:
		_fill.texture = _skin.gradient("std_normal")
	elif ratio > _CRITICAL:
		_fill.texture = _skin.gradient("std_low")
	else:
		_fill.texture = _skin.gradient("std_crit")
		glow = SacredPalette.BLOOD_300
	_bloom_mat.set_shader_parameter("glow_color", Color(glow, 1.0))
	# 펄스 — bloom intensity만 (fill alpha 건드리면 하위 레이어 가로줄이 비침)
	if ratio <= _CRITICAL:
		_pulse(0.35, 1.2, 0.9)
	elif ratio <= _LOW:
		_pulse(0.30, 0.85, 1.6)
	else:  # 정상 HP — 블룸 완전히 끔 (임계치 미만에서만 브리딩)
		_bloom_mat.set_shader_parameter("intensity", 0.0)


func _pulse(low: float, high: float, period: float) -> void:
	_set_glow(low)
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_method(_set_glow, low, high, period * 0.5).set_ease(Tween.EASE_IN_OUT)
	_pulse_tween.tween_method(_set_glow, high, low, period * 0.5).set_ease(Tween.EASE_IN_OUT)


func _set_glow(intensity: float) -> void:
	_bloom_mat.set_shader_parameter("intensity", intensity)


# 잃은 체력만큼 흔적을 남겼다가 줄인다. 회복·동일이면 곧바로 숨긴다.
func _leave_ghost(ratio: float) -> void:
	var prev := ratio if _prev_ratio < 0.0 else _prev_ratio
	_prev_ratio = ratio
	if _ghost_tween != null:
		_ghost_tween.kill()
		_ghost_tween = null
	if ratio >= prev - 0.0005:
		_ghost.size.x = 0.0
		return
	_ghost.position.x = size.x * ratio
	_ghost.size.x = size.x * (prev - ratio)
	_ghost.modulate.a = 1.0
	_ghost_tween = create_tween()
	_ghost_tween.tween_interval(0.24)
	_ghost_tween.tween_property(_ghost, "size:x", 0.0, 0.88) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply_shield(hp_ratio: float, block_ratio: float) -> void:
	var share := clampf(block_ratio, 0.0, 1.0)
	_shield.visible = share > 0.001
	if not _shield.visible:
		return
	if share <= 1.0 - hp_ratio:
		# 빈 공간 안에 들어옴 — fill 끝에서 오른쪽으로
		_shield.position.x = size.x * hp_ratio
	else:
		# 넘침 — 바 오른쪽 끝에 달라붙어 fill 위로 침범
		_shield.position.x = size.x * (1.0 - share)
	_shield.size.x = size.x * share
