# scenes/battle/vfx/effect_spawner.gd
# 이펙트 공장. 표(effect_catalog.gd)의 이름을 받아 무대에 띄우고, 떠 있는 수를 센다.
# 이펙트는 모두 전투 장면의 직접 자식이다 — 카메라와 화면 픽셀화가 그대로 걸린다.
extends Node

signal all_finished

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const Catalog := preload("res://scenes/battle/vfx/effect_catalog.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const _BUFF_LOOKS := ["heal", "block", "speed", "morale", "sacrifice", "purge"]
const _SHAKE_STEPS := 8
const _SHAKE_STEP_TIME := 0.045
const _SHAKE_SIZE := 6.0
const _CARD_FX_Z := 1600  # 카드 (1500+i) 위에 표시

var active_count := 0

var _board: BattleBoard
var _pixel_fx: Node2D = null
var _shake_tween: Tween = null
var _shake_home := Vector2.ZERO


func _init(board: BattleBoard) -> void:
	_board = board


## 이 뒤로 무대에 들어오고 나가는 이펙트를 센다. 임팩트 시점이 아니라 노드가 완전히 사라지는 때가 끝이다.
func track(pixel_fx: Node2D) -> void:
	_pixel_fx = pixel_fx
	_board.stage.child_entered_tree.connect(_on_stage_child_entered)
	_board.stage.child_exiting_tree.connect(_on_stage_child_exiting)


## 표에 있는 이펙트를 만들기만 한다. 값을 더 맞춘 뒤 부르는 쪽이 fx.play() 한다.
## resolves 가 false 면 이미 계산이 끝난 일에 뒤따르는 연출이라 BattleManager 에 알리지 않는다.
func make(kind: String, foot := Vector2.ZERO, resolves := true) -> Node2D:
	var spec: Dictionary = Catalog.EFFECTS[kind]
	var fx := _add(spec["script"], foot)
	fx.z_index += spec.get("z", 0)
	fx.modulate = spec.get("tint", Color.WHITE)
	_connect_impact(
			fx, spec.get("sfx", ""), spec.get("shake", false),
			resolves and spec.get("resolve", false))
	if spec.has("start"):
		AudioManager.play_sfx(spec["start"])
	return fx


## from 에서 to 로 띄운다. foot 은 바닥 무늬를 놓을 발밑.
func play(kind: String, from: Vector2, to: Vector2, foot := Vector2.ZERO) -> Node2D:
	var fx := make(kind, foot)
	fx.play(from, to)
	return fx


## 한 사람에게 뜨는 이펙트
func play_at(kind: String, node: Node2D) -> Node2D:
	return play(kind, node.global_position, node.global_position, BattleBoard.foot_pos(node))


## 몸에 거는 연출. 적에게 달려가 있으면 몸을 따라다닌다.
func play_on_body(look: String, node: Node2D, holy := false) -> void:
	if node == null:
		return
	if look in _BUFF_LOOKS:
		ride(play_at(look, node), node)
	elif look == "power":
		ride(play_at("holy_buff" if holy else "warrior_buff", node), node)


func ride(fx: Node2D, node: Node2D) -> void:
	if node.get("pixel") != null:
		node.pixel.ride(fx)


## 계산이 끝난 뒤의 연출. 닿는 순간 on_impact 를 부른다.
func play_then(kind: String, node: Node2D, on_impact: Callable) -> void:
	var at := node.global_position
	var fx := make(kind, BattleBoard.foot_pos(node), false)
	fx.screen_effect.connect(on_impact)
	fx.play(at, at)


## 공격 이펙트. shooter 는 투사체를 손에 쥔 픽셀 캐릭터 (없으면 null).
func fire(element: String, from: Vector2, to: Vector2, foot: Vector2, shooter: Node2D) -> void:
	if not Catalog.has_beam(element):
		return
	var spec: Dictionary = Catalog.BEAMS[element]
	var fx := _add(spec["script"], foot)
	var holder: Node2D = shooter if shooter != null and shooter.get("pixel") != null else null
	_connect_launch(fx)
	if element == "projectile" and holder != null:
		fx.connect("launched", holder.pixel.release.bind(fx))  # 놓는 자세도 그 순간에
	_connect_impact(fx, _impact_sfx(spec), true, true)
	if "at_mouth" in fx and holder != null:
		fx.at_mouth = holder.pixel.hand().is_finite()
	fx.play(from, to)
	if holder != null:
		holder.pixel.carry(fx)
		holder.pixel.veil(fx)


## 병사의 발. 닿는 순간 on_impact 를 부른다.
func fire_shot(element: String, from: Vector2, to: Vector2, on_impact: Callable) -> Node2D:
	var spec: Dictionary = Catalog.BEAMS[element]
	var fx := _add(spec["script"], Vector2.ZERO)
	_connect_launch(fx)
	_connect_impact(fx, _impact_sfx(spec), true, true)
	fx.screen_effect.connect(on_impact)
	fx.play(from, to)
	return fx


## 상태이상을 거는 이펙트
func afflict(
		status: String, from: Vector2, to: Vector2, foot: Vector2, shooter: Node2D = null) -> void:
	var spec := Catalog.status_beam(status)
	if spec.is_empty():
		return
	var fx := _add(spec["script"], foot)
	_connect_impact(fx, spec["sfx"], true, true)
	fx.play(from, to)
	carry(fx, shooter)


## 카드·의도와 무관하게 거는 상태이상. 닿는 순간 on_impact 가 상태를 걸어 글자가 함께 뜬다.
func afflict_then(status: String, from: Vector2, target: Node2D, on_impact: Callable) -> void:
	var spec := Catalog.status_beam(status)
	if spec.is_empty():
		return
	var fx := _add(spec["script"], BattleBoard.foot_pos(target))
	_connect_impact(fx, spec["sfx"], true, false)
	fx.screen_effect.connect(on_impact)
	fx.play(from, target.global_position)


## 투사체와 주문은 시전자의 손(활은 화살촉)에서 나간다.
func carry(fx: Node2D, shooter: Node2D) -> void:
	if shooter != null and shooter.get("pixel") != null:
		shooter.pixel.carry(fx)


## 맞은 자리의 입자. slash 는 베기 방향으로 피 분출을 더한다.
func burst(pos: Vector2, element: String, flipped: bool) -> void:
	var is_slash := element == "slash"
	var scene := Catalog.SLASH_PARTICLE if is_slash else Catalog.DEFAULT_PARTICLE
	var fx: Node2D = scene.instantiate()
	if "autostart" in fx:
		fx.autostart = false
	if "repeat" in fx:
		fx.repeat = false
	_board.stage.add_child(fx)
	fx.z_index = Layout.Z_VFX
	fx.global_position = pos
	fx.scale.x = -1.0 if flipped else 1.0
	var angle := randf_range(0.0, TAU)
	if is_slash:
		fx.rotation = angle
	_pixel_fx.adopt(fx)  # 애드온 스크립트라 _on_stage_child_entered 가 못 알아본다
	fx.burst()
	AudioManager.play_sfx("impact_" + (element if element != "" else "default"))
	if is_slash:
		_add(Catalog.BloodSpray, Vector2.ZERO).play(pos, pos, angle)


## 소멸하는 카드 위에 불길·재·글자 도장을 겹친다. 부채꼴 회전과 확대를 그대로 따른다.
func burn_card(card_node: Control) -> void:
	var card_xf := card_node.get_global_transform_with_canvas()
	var pivot := card_node.pivot_offset
	if pivot == Vector2.ZERO:
		pivot = card_node.size * 0.5
	var fx: Node2D = Catalog.CardExhaust.new()
	_board.add_ui(fx)  # CanvasLayer (카드와 같은 좌표계)
	_pixel_fx.adopt(fx)
	fx.z_index = _CARD_FX_Z
	fx.position = card_xf * pivot
	fx.rotation = card_xf.get_rotation()
	fx.set_card_size(card_node.size * card_xf.get_scale())
	AudioManager.play_sfx("card_exhaust")
	# 자리는 fx 의 position/rotation 이 정하므로 제자리에서 재생한다
	fx.play(Vector2.ZERO, Vector2.ZERO)


## 보스 국면 전환 — 모으는 동안 0.1초마다 약하게 흔들린다 (긴장감).
func play_boss_phase(node: Node2D) -> void:
	play_at("boss_phase", node)
	for i in range(4):
		await get_tree().create_timer(0.1).timeout
		if is_inside_tree():
			shake()


func shake() -> void:
	var stage := _board.stage
	if _shake_tween != null:
		_shake_tween.kill()
		stage.position = _shake_home
	_shake_home = stage.position
	_shake_tween = stage.create_tween()
	for i in range(_SHAKE_STEPS):
		var size := _SHAKE_SIZE * (1.0 - float(i) / _SHAKE_STEPS)
		var jitter := Vector2(randf_range(-size, size), randf_range(-size, size))
		_shake_tween.tween_property(stage, "position", _shake_home + jitter, _SHAKE_STEP_TIME)
	_shake_tween.tween_property(stage, "position", _shake_home, _SHAKE_STEP_TIME)


## 맞는 자리를 조금 흔들어 두 발 이상이 같은 점에 겹치지 않게 한다.
static func jitter() -> Vector2:
	return Vector2(randf_range(-20.0, 20.0), randf_range(-30.0, 30.0))


func _add(script: GDScript, foot: Vector2) -> Node2D:
	var fx: Node2D = script.new()
	_board.stage.add_child(fx)
	fx.z_index = Layout.Z_VFX
	fx.position = Vector2.ZERO
	# 바닥 무늬를 가진 이펙트만 발 위치를 쓴다
	if foot != Vector2.ZERO and fx.has_method("set_ground_anchor"):
		fx.set_ground_anchor(foot)
	return fx


# 이펙트가 정한 닿는 순간(screen_effect)에 피해 계산·흔들림·소리를 맞춘다.
func _connect_impact(fx: Node2D, sfx: String, shakes: bool, resolves: bool) -> void:
	if resolves:
		fx.screen_effect.connect(BattleManager.vfx_impact_resolved.emit, CONNECT_ONE_SHOT)
	if shakes:
		fx.screen_effect.connect(shake)
	if sfx != "":
		fx.screen_effect.connect(AudioManager.play_sfx.bind(sfx))


# 발사 소리는 이펙트에 딸려 있다 (SFX_LAUNCH). 활은 조준이 끝나고 화살이 떠날 때 난다.
func _connect_launch(fx: Node2D) -> void:
	var script: GDScript = fx.get_script()
	var sfx: String = script.SFX_LAUNCH if "SFX_LAUNCH" in script else ""
	if sfx == "":
		return
	if fx.has_signal("launched"):
		fx.connect("launched", AudioManager.play_sfx.bind(sfx))
	else:
		AudioManager.play_sfx(sfx)


static func _impact_sfx(spec: Dictionary) -> String:
	var script: GDScript = spec["script"]
	return script.SFX_IMPACT if "SFX_IMPACT" in script else spec["sfx"]


static func _is_effect(node: Node) -> bool:
	var script: Script = node.get_script()
	return script != null and script.resource_path.contains("scenes/vfx/")


func _on_stage_child_entered(node: Node) -> void:
	if _is_effect(node):
		active_count += 1
		_pixel_fx.adopt(node)


func _on_stage_child_exiting(node: Node) -> void:
	if not _is_effect(node):
		return
	active_count = maxi(0, active_count - 1)
	if active_count == 0:
		all_finished.emit()
