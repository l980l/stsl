# scenes/battle/vfx/unit_motion.gd
# 픽셀 캐릭터의 동작 시키기 (attack / cast / hurt / buff / debuff / death / idle). 상태가 없어 모두 static 이다.
# 일러스트 캐릭터는 그대로 있는다.
extends RefCounted

const MotionPick := preload("res://characters/motion_pick.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _HAND_SHARE := 0.6  # 무기 끝까지 거리에서 손이 있는 곳


static func play(node: Variant, anim: String) -> void:
	if is_instance_valid(node) and node.has_method("play_pixel"):
		node.play_pixel(anim)


## 캐릭터 장면에 든 AnimationPlayer 의 동작. 없으면 아무 일도 없다.
static func play_clip(node: Node2D, clip: String) -> void:
	if not node.has_node("AnimationPlayer"):
		return
	var player: AnimationPlayer = node.get_node("AnimationPlayer")
	if player.has_animation(clip):
		player.play(clip)


## 카드·적 행동의 동작을 시작하고, 무기가 닿는 순간에 맞춰 이펙트를 늦출 시간(초)을 돌려준다.
## impact 는 이펙트가 떠서 닿기까지의 시간, target 은 달려들 자리(없으면 INF).
static func act(
		node: Node2D, id: String, anim: String, element: String, impact: float, strong: bool,
		target: Vector2) -> float:
	var vfx_speed: float = GameSettings.vfx_speed_multiplier
	if node.get("pixel") == null or vfx_speed <= 0.0:
		play(node, anim)
		return 0.0
	var at := MotionPick.sync(
			id, anim, element, impact / vfx_speed, GameSettings.anim_speed_multiplier)
	var held: Dictionary = PixelSprite.SHEETS.get(id, {"anims": {}})["anims"].get(anim, {})
	if element == "projectile" and (held.has("hand") or held.has("tip")):
		# 놓는 자세는 화살이 떠날 때 release() 가 넘긴다. 먼저 놓지 않게 조금 늦춰 둔다
		at["hit"] += 0.05
	node.play_pixel(anim, at["hit"], strong, target)
	return at["wait"]


## 공격 이펙트가 나오는 자리 — 몸이 앞으로 나가면 내민 손과 무기 쪽으로 옮긴다.
static func attack_origin(node: Node2D, target_x: float) -> Vector2:
	var px: Sprite2D = node.get("pixel")
	if px == null:
		return node.global_position
	var toward := signf(target_x - node.global_position.x)
	var hand := Vector2(toward * px.reach(toward) * _HAND_SHARE, 0.0)
	return node.global_position + px.rushed() + hand


## 기다리는 사이 다음 카드의 동작이 시작됐으면 그 손에는 투사체를 쥐여 주지 않는다 (null).
static func still_acting(node: Node2D, take: int) -> Node2D:
	if is_instance_valid(node) and node.get("pixel") != null and node.pixel.take == take:
		return node
	return null
