# scenes/battle/chips/icon_disc.gd
# 행동 칩·알림·신화 문양이 함께 쓰는 동그란 아이콘.
extends RefCounted

const _GRADIENT_SHADER := preload("res://assets/shaders/intent_gradient.gdshader")


# 아이콘 = 어두운 원반(별도 노드, 셰이더 무관 → 어느 배경에서나 가시성) + 그라데이션 글리프(셰이더). sz×sz Control.
static func make(tex: Texture2D, grad: Array, sz: int) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(sz, sz)
	box.size = Vector2(sz, sz)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if IconUtils.is_pixel_icon(tex):  # 픽셀 아이콘은 스스로 외곽선과 색이 있어 원반·그라데이션을 입히지 않는다
		var px := TextureRect.new()
		px.texture = tex
		px.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		px.mouse_filter = Control.MOUSE_FILTER_IGNORE
		IconUtils.fit_icon(px, sz)
		px.size = px.custom_minimum_size
		px.position = ((box.size - px.size) * 0.5).round()
		box.add_child(px)
		return box
	var disc := TextureRect.new()
	disc.texture = IconUtils.get_intent_named("disc")
	disc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	disc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	disc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	disc.modulate = Color(0.08, 0.07, 0.05, 0.82)  # 어두운 잉크 배경
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(disc)
	var ic := TextureRect.new()
	ic.texture = tex
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if grad.size() == 2:
		var mat := ShaderMaterial.new()
		mat.shader = _GRADIENT_SHADER
		mat.set_shader_parameter("grad_top", grad[0])
		mat.set_shader_parameter("grad_bot", grad[1])
		ic.material = mat
	box.add_child(ic)
	return box


## 한 가지 색으로 만든 위아래 그라데이션 (밝게 → 어둡게)
static func shade(color: Color) -> Array:
	return [color.lightened(0.22), color.darkened(0.45)]


## "status:vulnerable" / "intent:warning" / "signature:hubris" / "ui:clock" → 기존 아이콘. 없으면 null
static func texture_of(spec: String) -> Texture2D:
	var icon_name := spec.get_slice(":", 1)
	match spec.get_slice(":", 0):
		"status":
			return IconUtils.get_status_icon(icon_name)
		"intent":
			return IconUtils.get_intent_named(icon_name)
		"signature":
			return IconUtils.get_signature_icon(icon_name)
		"ui":
			return IconUtils.get_ui_icon(icon_name)
	return null
