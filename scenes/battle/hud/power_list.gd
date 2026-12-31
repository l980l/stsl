# scenes/battle/hud/power_list.gd
# 왼쪽 아래에 쌓이는 지속 강화 카드의 효과.
extends VBoxContainer

const StatusChips := preload("res://scenes/battle/chips/status_chips.gd")

var _chips: StatusChips


func _init(chips: StatusChips) -> void:
	_chips = chips
	position = Vector2(16, 858)
	custom_minimum_size = Vector2(200, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh() -> void:
	for child: Node in get_children():
		child.queue_free()
	var powers: Dictionary = BattleManager.get_all_active_powers()
	for key: String in powers:
		var power: Dictionary = powers[key]
		add_child(_chips.make_power(
				key.get_slice(":", 0), power.get("value", 0), power.get("owner_id", ""),
				power.get("params", {})))
