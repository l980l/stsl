# scenes/battle/board/ground_shadow.gd
# 발밑의 타원 그림자.
extends RefCounted

const _POINTS := 24


static func add(target: Node, pos: Vector2, radius: Vector2, alpha: float, z: int) -> Polygon2D:
	var shadow := Polygon2D.new()
	shadow.color = Color(0, 0, 0, alpha)
	var points := PackedVector2Array()
	for i in _POINTS:
		var angle: float = TAU * float(i) / _POINTS
		points.append(pos + Vector2(cos(angle), sin(angle)) * radius)
	shadow.polygon = points
	shadow.z_index = z
	target.add_child(shadow)
	return shadow


## 쓰러진 캐릭터의 그림자를 지운다. 그림자는 캐릭터의 메타에 들어 있다.
static func fade_out(char_node: Node) -> void:
	if char_node == null or not char_node.has_meta("ground_shadow"):
		return
	var shadow: Node = char_node.get_meta("ground_shadow")
	if not is_instance_valid(shadow):
		return
	var tw := shadow.create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(shadow, "modulate:a", 0.0, 0.4)
	tw.tween_callback(shadow.queue_free)
	char_node.remove_meta("ground_shadow")
