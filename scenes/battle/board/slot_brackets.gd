# scenes/battle/board/slot_brackets.gd
# 칸 모서리 표시. 카드로 겨눌 수 있는 칸이면 깜빡인다.
# 픽셀 캐릭터는 몸 크기에 맞추고 겨눌 때만 보인다.
extends RefCounted

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _HALF_BEAT := 0.35
const _TWEEN_KEYS := ["_bloom_tween_c", "_bloom_tween_p", "_bloom_tween_s"]


static func attach(panel: ColorRect) -> void:
	var host := Control.new()
	host.size = panel.size
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(host)
	SacredTheme.add_corner_brackets(host, SacredPalette.BRASS_500, 16, 2, 1)
	panel.set_meta("brackets", host)


## 그림에 맞춰 놓는다. body 는 픽셀 캐릭터의 몸, 일러스트면 slot 과 같다.
static func fit(panel: ColorRect, slot: Rect2, body: Rect2, is_pixel: bool) -> void:
	var host: Control = panel.get_meta("brackets")
	var around := body.grow(9.0) if is_pixel else slot
	host.position = around.position - slot.position
	host.size = around.size  # 크기가 바뀌면 모서리가 다시 놓인다 (SacredTheme.add_corner_brackets)
	host.visible = not is_pixel
	host.set_meta("target_only", is_pixel)


static func start_glow(panel: ColorRect, color: Color) -> void:
	var host: Control = panel.get_meta("brackets")
	host.visible = true
	var center := host.size * 0.5
	for bracket in _corners(host):
		var dir := ((bracket.position + bracket.size * 0.5) - center).normalized()
		var home := bracket.position
		bracket.pivot_offset = bracket.size * 0.5
		bracket.set_meta("_bloom_orig_pos", home)
		# 색 깜빡임: 원래 brass 색 ↔ 타겟 색
		_swing(bracket, "_bloom_tween_c", "modulate", color, Color.WHITE)
		if PixelSprite.enabled:
			_spread_in_dots(bracket, home, Vector2(signf(dir.x), signf(dir.y)) * 2.0)
			continue
		# 간격 진동: 코너 바깥으로 5px 왕복
		_swing(bracket, "_bloom_tween_p", "position", home + dir * 5.0, home, true)
		# 두께 진동: H-bar는 y축, V-bar는 x축으로 scale
		var fat := Vector2(1.0, 3.0) if bracket.size.x > bracket.size.y else Vector2(3.0, 1.0)
		_swing(bracket, "_bloom_tween_s", "scale", fat, Vector2.ONE, true)


static func stop_glow(panel: ColorRect) -> void:
	var host: Control = panel.get_meta("brackets")
	host.visible = not host.get_meta("target_only", false)
	for bracket in _corners(host):
		for key: String in _TWEEN_KEYS:
			if bracket.has_meta(key):
				(bracket.get_meta(key) as Tween).kill()
				bracket.remove_meta(key)
		bracket.modulate = Color.WHITE
		bracket.scale = Vector2.ONE
		if bracket.has_meta("_bloom_orig_pos"):
			bracket.position = bracket.get_meta("_bloom_orig_pos")
			bracket.remove_meta("_bloom_orig_pos")


static func _corners(host: Control) -> Array[ColorRect]:
	var out: Array[ColorRect] = []
	for child in host.get_children():
		if child.get_meta("_corner_bracket", false):
			out.append(child)
	return out


static func _swing(
		bracket: ColorRect, key: String, property: String, far: Variant, near: Variant,
		eased := false) -> void:
	var tw := bracket.create_tween().set_loops()
	for goal: Variant in [far, near]:
		var step := tw.tween_property(bracket, property, goal, _HALF_BEAT)
		step.set_trans(Tween.TRANS_SINE)
		if eased:
			step.set_ease(Tween.EASE_IN_OUT)
	bracket.set_meta(key, tw)


# 두 점씩 끊어 벌린다. 굵기는 그대로
static func _spread_in_dots(bracket: ColorRect, home: Vector2, side: Vector2) -> void:
	var tw := bracket.create_tween().set_loops()
	for step: float in [1.0, 2.0, 3.0, 2.0, 1.0, 0.0]:
		tw.tween_property(bracket, "position", home + side * step, 0.0)
		tw.tween_interval(_HALF_BEAT * 2.0 / 6.0)
	bracket.set_meta("_bloom_tween_p", tw)
