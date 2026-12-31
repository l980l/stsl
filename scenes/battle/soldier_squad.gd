# scenes/battle/soldier_squad.gd
# 영웅의 병사들을 무대에 올리고 내린다: 함께 걸어 나와 줄지어 서고, 차례로 쏘고, 다 쏘면 함께 돌아간다.
# 보여 주기만 한다 — 피해와 난수는 BattleManager 가 정한다.
extends Node

const Soldier := preload("res://characters/summons/soldier/soldier.gd")
const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const GroundShadow := preload("res://scenes/battle/board/ground_shadow.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const _Fx := preload("res://scenes/vfx/gpu_particle_helpers.gd")
const MARCH := 0.55  # 나오고 들어가는 시간(초, 애니메이션 속도 1배). BattleManager.SOLDIER_MARCH_TIME 과 같다
const LINGER := 0.45  # 마지막 발사 동작 뒤 돌아서기까지
const _FOOT := 96.0  # 영웅 노드에서 발밑까지
const _STAGGER := 0.07  # 한꺼번에 쏘라는 명령(일제 사격 카드)일 때 병사마다 어긋나는 시간

var _board: BattleBoard
var _squads := {}  # 영웅 id → {자리 번호: Soldier}

# 같은 프레임에 여럿이 쏘면 일제 사격 카드다.
var _last_fire := {}


func setup(board: BattleBoard) -> void:
	_board = board


# 자리 번호 → 발밑 위치. 한 줄에 여섯, 앞뒤로 번갈아 서서 겹쳐 보이지 않는다.
# 말과 대포는 넓어서 간격을 더 둔다.
static func slot(area: Vector2, index: int, hero_id: String) -> Vector2:
	var pitch: float = 115.0 if hero_id == "napoleon" else 138.0
	return area + Vector2(56.0 + index * pitch, 128.0 - (index % 2) * 34.0)


static func _speed() -> float:
	return maxf(GameSettings.anim_speed_multiplier, 0.01)


func _home(hero_id: String) -> Variant:
	var hero: Variant = _board.hero_chars.get(hero_id)
	return hero.position + Vector2(0.0, _FOOT) if is_instance_valid(hero) else null


# 걸어 나오는 중이거나 쏠 발이 남았는지. 그동안은 효과가 없어도 카메라가 영웅에게 돌아가지 않는다.
func busy() -> bool:
	return _squads.values().any(func(squad: Dictionary) -> bool:
		return squad.values().any(
				func(s: Variant) -> bool: return is_instance_valid(
						s
				) and not s.leaving and (s.pending > 0 or s.clock < s.ready_at + 0.1)
		))


func deploy(hero_id: String, count: int) -> void:
	for i in count:
		_soldier(hero_id, i)


# 소환 카드: 새 병사가 빛기둥 자리에서 나타나 잠시 섰다가 영웅에게 간다.
func summon(hero_id: String, first: int, count: int) -> void:
	for i in range(first, first + count):
		_soldier(hero_id, i, true)


func _soldier(hero_id: String, index: int, at_slots := false) -> Node2D:
	var squad: Dictionary = _squads.get_or_add(hero_id, {})
	var old: Variant = squad.get(index)
	if is_instance_valid(old) and not old.leaving:
		return old
	var home: Variant = _home(hero_id)
	if home == null:
		return null
	var s: Node2D = Soldier.new()
	s.name = "Soldier_%s_%d" % [hero_id, index]
	_board.stage.add_child(s)
	s.setup(hero_id)
	GroundShadow.add(s, Vector2.ZERO, Vector2(38.0, 8.0), 0.4, -1)
	var to := slot(_board.soldier_area_pos(), index, hero_id)
	s.come(to if at_slots else home, to, MARCH / _speed())
	squad[index] = s
	return s


# 이 발을 쏘기까지 걸리는 시간(초)을 돌려준다. 앞에 밀린 발이 있으면 길다.
func fire(hero_id: String, index: int, aim: float, begin: Callable) -> float:
	var s := _soldier(hero_id, index)
	if s == null:
		return 0.0
	s.fire(begin.bind(s), aim, index * _STAGGER if _all_at_once(hero_id) else 0.0)
	return s.busy_until - s.clock


func _all_at_once(hero_id: String) -> bool:
	var f := Engine.get_process_frames()
	var same: bool = _last_fire.get(hero_id, -1) == f
	_last_fire[hero_id] = f
	return same


func _process(_delta: float) -> void:
	for hero_id: String in _squads.keys():
		var squad: Dictionary = _squads[hero_id]
		for i: int in squad.keys():
			if not is_instance_valid(squad[i]) or squad[i].leaving:
				squad.erase(i)
		if squad.is_empty():
			_squads.erase(hero_id)
			continue
		if squad.values().all(
				func(s: Node2D) -> bool: return s.clock > s.done_at + LINGER / _speed()
		):
			var home: Variant = _home(hero_id)
			for s: Node2D in squad.values():
				s.leave(home if home != null else s.position, MARCH / _speed())


# 대포 포구의 불꽃과 연기 (총과 화살은 날아가는 효과에 이미 들어 있다)
func cannon_blast(at: Vector2) -> void:
	var amount: float = GameSettings.particle_count_scale()
	for look: Dictionary in [
		{"count": 14, "lifetime": 1.6, "color": Color(
				0.85, 0.85, 0.87
		), "speed_min": 40.0, "speed_max": 170.0, "spread": 35.0,
			"gravity": -18.0, "damping": 3.0, "size_min": 12.0, "size_max": 26.0, "additive": false,
			"start_alpha": 0.6, "mid_alpha": 0.3, "end_alpha": 0.0},
		{"count": 12, "lifetime": 0.22, "color": Color(
				1.0, 0.75, 0.3
		), "speed_min": 80.0, "speed_max": 420.0, "spread": 14.0,
			"gravity": 0.0, "damping": 3.0, "size_min": 10.0, "size_max": 22.0, "start_alpha": 1.0,
			"mid_alpha": 0.8, "end_alpha": 0.0},
	]:
		look["count"] = maxi(1, roundi(look["count"] * amount))
		look["direction"] = Vector2(1.0, -0.4)  # 포신이 들린 만큼
		var fx: Node2D = _Fx.make_emitter(look)
		fx.position = at
		fx.z_index = Layout.Z_VFX
		_board.stage.add_child(fx)
		get_tree().create_timer(2.5).timeout.connect(fx.queue_free)
