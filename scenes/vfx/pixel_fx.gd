# scenes/vfx/pixel_fx.gd
# 전투 이펙트를 도트로 보이게 하는 겹. battle_scene 의 화면 픽셀화 노드 밑에 붙는다.
# 이펙트 노드는 원래 자리에 그대로 두고 (시간·시그널·카메라 추적이 바뀌지 않는다) 그리는 곳만 투명한 화면(SubViewport)으로 옮긴 뒤,
# 1초에 STEP_FPS 번만 점 크기로 줄여 다시 보여 준다. 끄면(PixelSprite.enabled = false) 옮기지 않으므로 옛 이펙트가 그대로 나온다.
extends Node2D

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _SHADER := preload("res://assets/shaders/pixel_fx.gdshader")
const STEP_FPS := 15.0
const Z_FRONT := 1150  # battle_scene._Z_VFX
const _Z_OVER := 1160  # 화면을 읽는 조각보다 나중에 붙은 것 (흑백 화면 위의 붉은 불티)
const _MARGIN := 16  # 화면 흔들림에도 가장자리가 비지 않게
const _VIEW := Vector2i(1920 + _MARGIN * 2, 1080 + _MARGIN * 2)
const _MAX_GROUND := 3  # 발밑 겹은 캐릭터 줄마다 따로, 이만큼까지

var _layers: Array[Layer] = []
var _fx: Dictionary = {}  # 이펙트 → {"layer", "proxies": {겹: 대신 그릴 부모}, "moved": {자식: true}}
var _left := 0.0
var _ui_root: Node  # 카드가 있는 CanvasLayer


# 한 겹: 원래 크기로 그리는 화면(src) → 점으로 줄이는 화면(dots) → 월드에 놓이는 그림(show)
class Layer:
	var src: SubViewport
	var dots: SubViewport
	var mat: ShaderMaterial
	var show: Sprite2D
	var z := 0
	var ui := false  # 카드 위 겹 — 카메라를 따라가지 않는다
	var used := false


func setup(ui_root: Node) -> void:
	_ui_root = ui_root


func _ready() -> void:
	process_priority = 1000  # 이펙트가 모두 움직인 다음


func _exit_tree() -> void:
	release_all()


# 이펙트를 맡는다. 노드를 만든 함수가 z 와 발 위치를 다 정한 뒤, 화면을 그리기 전에 자리를 정한다.
func adopt(fx: CanvasItem) -> void:
	if PixelSprite.enabled:
		_adopt.call_deferred(fx)


func _adopt(fx: Variant) -> void:
	if not is_instance_valid(fx) or not fx.is_inside_tree() or _fx.has(fx) or not is_inside_tree():
		return
	var ui: bool = fx.get_canvas_layer_node() != null
	var layer := layer_for(fx.z_index, ui)
	RenderingServer.canvas_item_set_parent(fx.get_canvas_item(), layer.src.find_world_2d().canvas)
	_fx[fx] = {"layer": layer, "ui": ui, "proxies": {}, "moved": {}, "at": fx.position}
	_route_children(fx)
	_left = 0.0  # 새 이펙트는 기다리지 않고 바로 보인다
	_step()


func release_all() -> void:
	for fx in _fx.keys():
		if is_instance_valid(fx) and fx.is_inside_tree():
			for child in _fx[fx]["moved"]:
				if is_instance_valid(child):
					RenderingServer.canvas_item_set_parent(
							child.get_canvas_item(), fx.get_canvas_item()
					)
			var parent: Node = fx.get_parent()
			RenderingServer.canvas_item_set_parent(
					fx.get_canvas_item(),
					parent.get_canvas_item() if parent is CanvasItem else fx.get_canvas()
			)
		_free_proxies(_fx[fx])
	_fx.clear()
	for layer in _layers:
		_sleep(layer)


func _process(delta: float) -> void:
	if _fx.is_empty():
		return
	if not PixelSprite.enabled:
		release_all()
		return
	for fx in _fx.keys():
		if is_instance_valid(fx) and fx.is_inside_tree():
			_route_children(fx)
			if fx.position != _fx[fx]["at"]:  # 달려가는 몸에 실린 이펙트는 몸과 같은 순간에 옮긴다
				_fx[fx]["at"] = fx.position
				_left = 0.0
		else:
			_free_proxies(_fx[fx])
			_fx.erase(fx)
	_left -= delta / maxf(Engine.time_scale, 0.01)
	if _left <= 0.0 or _fx.is_empty():
		_step()


func _step() -> void:
	_left = maxf(_left + 1.0 / STEP_FPS, 0.0)
	for layer in _layers:
		layer.used = false
	for fx in _fx:
		_fx[fx]["layer"].used = true
		for layer in _fx[fx]["proxies"]:
			if layer != null:
				layer.used = true
	for layer in _layers:
		if not layer.used:
			_sleep(layer)
			continue
		# 보이는 곳의 왼쪽 위. 점 격자에 맞춰 두어 카메라가 움직여도 점이 흐르지 않는다.
		var top_left := Vector2.ZERO
		if not layer.ui:
			top_left = (
					get_canvas_transform().affine_inverse() * (get_viewport_rect().size * 0.5)
					- get_viewport_rect().size * 0.5
			)
		var cell := ((top_left - Vector2.ONE * _MARGIN) / PixelSprite.DOT).floor()
		layer.src.canvas_transform = Transform2D(0.0, -cell * PixelSprite.DOT)
		layer.src.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		layer.dots.render_target_update_mode = SubViewport.UPDATE_ONCE
		layer.mat.set_shader_parameter("phase", cell.posmod(4.0))
		layer.show.position = cell * PixelSprite.DOT
		layer.show.visible = true


func _sleep(layer: Layer) -> void:
	layer.show.visible = false
	layer.src.render_target_update_mode = SubViewport.UPDATE_DISABLED
	layer.dots.render_target_update_mode = SubViewport.UPDATE_DISABLED


# 발밑 고리처럼 캐릭터 뒤에 깔리는 조각은 그 높이의 겹으로, 화면을 읽는 조각(반격의 흑백)은 원래 화면에 남긴다.
func _route_children(fx: CanvasItem) -> void:
	var rec: Dictionary = _fx[fx]
	var over := false
	for child in fx.get_children():
		if not child is CanvasItem:
			continue
		var reads := _reads_screen(child)
		over = over or reads
		if not rec["moved"].has(child):
			if reads:
				RenderingServer.canvas_item_set_parent(child.get_canvas_item(), _proxy(rec, null))
				rec["moved"][child] = true
			elif not child.z_as_relative and child.z_index < Z_FRONT - 100:
				RenderingServer.canvas_item_set_parent(
						child.get_canvas_item(), _proxy(rec, layer_for(child.z_index, rec["ui"]))
				)
				rec["moved"][child] = true
			elif over:
				RenderingServer.canvas_item_set_parent(
						child.get_canvas_item(), _proxy(rec, layer_for(_Z_OVER, rec["ui"]))
				)
				rec["moved"][child] = true
	for layer in rec["proxies"]:
		var ci: RID = rec["proxies"][layer]
		RenderingServer.canvas_item_set_transform(ci, fx.transform)
		RenderingServer.canvas_item_set_modulate(ci, fx.modulate)
		RenderingServer.canvas_item_set_visible(ci, fx.visible)


# 옮긴 조각이 이펙트의 위치·색을 계속 물려받게 하는 빈 부모
func _proxy(rec: Dictionary, layer: Layer) -> RID:
	if not rec["proxies"].has(layer):
		var ci := RenderingServer.canvas_item_create()
		if layer == null:
			RenderingServer.canvas_item_set_parent(ci, get_canvas_item())
			RenderingServer.canvas_item_set_z_index(ci, Z_FRONT + 1)
			RenderingServer.canvas_item_set_z_as_relative_to_parent(ci, false)
		else:
			RenderingServer.canvas_item_set_parent(ci, layer.src.find_world_2d().canvas)
		rec["proxies"][layer] = ci
	return rec["proxies"][layer]


func _free_proxies(rec: Dictionary) -> void:
	for layer in rec["proxies"]:
		RenderingServer.free_rid(rec["proxies"][layer])
	rec["proxies"].clear()


func _reads_screen(node: CanvasItem) -> bool:
	return (
			node.material is ShaderMaterial
			and node.material.shader.code.contains("hint_screen_texture")
	)


func layer_for(z: int, ui: bool) -> Layer:
	if not ui and z >= Z_FRONT - 100:
		z = _Z_OVER if z == _Z_OVER else Z_FRONT
	var ground: Array[Layer] = []
	var idle: Layer = null
	for layer in _layers:
		if layer.ui != ui:
			continue
		if layer.z == z:
			return layer
		if layer.z < Z_FRONT and not ui:
			ground.append(layer)
			if not layer.show.visible:
				idle = layer
	if z < Z_FRONT and ground.size() >= _MAX_GROUND:
		if idle == null:  # 다 쓰는 중이면 가장 가까운 줄의 겹에 함께 그린다
			ground.sort_custom(
					func(a: Layer, b: Layer) -> bool: return absi(a.z - z) < absi(b.z - z)
			)
			return ground[0]
		idle.z = z
		idle.show.z_index = z
		return idle
	return _make_layer(z, ui)


func _make_layer(z: int, ui: bool) -> Layer:
	var layer := Layer.new()
	layer.z = z
	layer.ui = ui
	layer.dots = SubViewport.new()
	layer.dots.size = _VIEW / int(PixelSprite.DOT)
	layer.src = SubViewport.new()
	layer.src.size = _VIEW
	for vp: SubViewport in [layer.src, layer.dots]:
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.own_world_3d = true  # 전투의 WorldEnvironment(빛 번짐·색 보정)가 여기까지 걸리면 투명도가 네 단계로 뭉개진다
		vp.gui_disable_input = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	layer.dots.add_child(layer.src)  # 안쪽 화면이 먼저 그려진다
	add_child(layer.dots)
	var rect := ColorRect.new()
	rect.size = Vector2(layer.dots.size)
	layer.mat = ShaderMaterial.new()
	layer.mat.shader = _SHADER
	layer.mat.set_shader_parameter("fx_tex", layer.src.get_texture())
	rect.material = layer.mat
	layer.dots.add_child(rect)
	layer.show = Sprite2D.new()
	layer.show.centered = false
	layer.show.texture = layer.dots.get_texture()
	layer.show.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.show.scale = Vector2.ONE * PixelSprite.DOT
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	layer.show.material = blend
	layer.show.z_as_relative = false
	layer.show.z_index = z
	layer.show.visible = false
	if ui:
		_ui_root.add_child(layer.show)
	else:
		add_child(layer.show)
	_layers.append(layer)
	return layer
