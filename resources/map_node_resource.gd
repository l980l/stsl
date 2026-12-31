# resources/map_node_resource.gd
class_name MapNodeResource
extends Resource

enum RoomType { BATTLE, ELITE, REST, SHOP, BOSS, EVENT, SECRET }

@export var node_id: int = 0
@export var floor_num: int = 0  # 0 = 첫째 층, 14 = 보스 층 (MapGenerator.FLOORS)
@export var column: int = 0  # 0..6 (MapGenerator.COLS)
@export var room_type: RoomType = RoomType.BATTLE
@export var connections: Array = []  # 다음 층 연결 node_id 목록 (Array[int])
@export var parents: Array = []  # 이전 층 연결 node_id 목록 (Array[int]) — 알고리즘/검증용
@export var visited: bool = false


func to_dict() -> Dictionary:
	return {
		"node_id": node_id,
		"floor_num": floor_num,
		"column": column,
		"room_type": room_type,
		"connections": connections.duplicate(),
		"parents": parents.duplicate(),
		"visited": visited,
	}


static func from_dict(data: Dictionary) -> MapNodeResource:
	var node := MapNodeResource.new()
	node.node_id = data["node_id"]
	node.floor_num = data["floor_num"]
	node.column = data["column"]
	node.room_type = data["room_type"]
	node.connections = data["connections"].duplicate()
	node.parents = data.get("parents", []).duplicate()
	node.visited = data["visited"]
	return node
