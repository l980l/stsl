# scenes/battle/vfx/soldier_shots.gd
# 병사의 발사와 명중. 피해 계산은 쏘는 순간 끝나므로, 맞을 때까지 체력 표시·피격 연출·쓰러짐을 붙들어 둔다.
extends Node

signal aiming  # 병사가 겨눈다 — 병사와 적이 함께 보여야 한다

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const Catalog := preload("res://scenes/battle/vfx/effect_catalog.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const HitFeedback := preload("res://scenes/battle/feedback/hit_feedback.gd")
const SoldierSquad := preload("res://scenes/battle/soldier_squad.gd")
const UnitMotion := preload("res://scenes/battle/vfx/unit_motion.gd")
const UnitPanels := preload("res://scenes/battle/board/unit_panels.gd")
# 병사가 사라지는 등으로 명중 신호가 오지 않을 때, 쏠 차례가 지나고 기다리는 시간
const _TIMEOUT := 6.0
# 영웅별 병사의 무기: 나폴레옹 총탄 / 이순신 함포 / 칭기즈칸 화살
const _WEAPONS := {"yi_sun_sin": "explosive", "genghis_khan": "projectile"}
const _DEFAULT_WEAPON := "bullet"

var _board: BattleBoard
var _panels: UnitPanels
var _effects: EffectSpawner
var _soldiers: SoldierSquad
var _hits: HitFeedback
# 방금 쏜 발. BattleManager 가 곧바로 보내는 피해 신호가 내용을 채운다.
var _pending_shot: Variant = null
var _pending_wait := _TIMEOUT  # 그 발을 늦어도 언제까지 기다릴지 (앞에 밀린 발이 있으면 길다)
var _held_deaths: Dictionary = {}  # 적 번호 → 미뤄 둔 사망 연출


func _init(
		board: BattleBoard, panels: UnitPanels, effects: EffectSpawner, soldiers: SoldierSquad,
		hits: HitFeedback) -> void:
	_board = board
	_panels = panels
	_effects = effects
	_soldiers = soldiers
	_hits = hits


## 병사는 대개 이미 나와 서 있다. 일제 사격 카드처럼 갑자기 쏘면 이때 달려 나온다.
func on_attack_fired(hero_id: String, token_index: int, enemy_index: int) -> void:
	var target := _board.enemy_char(enemy_index)
	var hero := _board.unit_node(hero_id)
	if target == null or hero == null:
		return
	UnitMotion.play(hero, "cast")  # 병사에게 사격 신호
	aiming.emit()
	var weapon: String = _WEAPONS.get(hero_id, _DEFAULT_WEAPON)
	var script: GDScript = Catalog.BEAMS[weapon]["script"]
	# 포탄은 조준선 없이 바로 난다
	var aim_time: float = script.DRAW_TIME if "DRAW_TIME" in script else 0.0
	var shot: Dictionary = {}
	_pending_shot = shot
	_pending_wait = _TIMEOUT + _soldiers.fire(
			hero_id, token_index, aim_time, _fire_from.bind(weapon, target, shot))


## 병사의 발이면 피해를 그 발에 적어 두고 true. 맞을 때 land 가 보여 준다.
func take_damage_signal(index: int, amount: int, element: String, is_crit: bool) -> bool:
	if _pending_shot == null:
		return false
	var shot: Dictionary = _pending_shot
	_pending_shot = null
	var hp: int = BattleManager.get_enemy_hp(index)
	var seen: int = hp
	if index < _board.enemy_slots.size():
		seen = _board.enemy_slots[index].get("hp_seen", hp)
	shot["index"] = index
	shot["amount"] = amount
	shot["dtype"] = element
	shot["is_crit"] = is_crit
	shot["lost"] = maxi(0, seen - hp)
	_board.shots_flying.get_or_add(index, []).append(shot)
	get_tree().create_timer(_pending_wait).timeout.connect(_land.bind(shot))
	_panels.update_enemy(index)
	return true


## 그 적에게 날아가는 발이 있으면 사망 연출을 마지막 발까지 미룬다.
func run_or_hold_death(index: int, death_fx: Callable) -> void:
	if _board.shots_flying.has(index):
		_held_deaths[index] = death_fx
	else:
		death_fx.call()


# target 은 기다리는 사이 사라졌을 수 있다.
func _fire_from(soldier: Node2D, weapon: String, target: Variant, shot: Dictionary) -> void:
	var muzzle: Vector2 = soldier.muzzle()
	if weapon == "explosive":
		_soldiers.cannon_blast(muzzle)
	var aim := muzzle + Vector2(700.0, 0.0)
	if is_instance_valid(target):
		aim = target.global_position
	# 효과가 스스로 올리는 만큼 내려, 총구·촉·포구에서 정확히 시작한다
	muzzle.y += Catalog.BEAMS[weapon]["script"].HAND_LIFT
	var fx := _effects.fire_shot(weapon, muzzle, aim, _land.bind(shot))
	if fx.has_signal("launched"):
		fx.connect("launched", soldier.release)
	else:
		soldier.release()


func _land(shot: Dictionary) -> void:
	if shot.is_empty():
		return  # 피해 신호가 오지 않은 발
	var index: int = shot["index"]
	var flying: Array = _board.shots_flying.get(index, [])
	var others := flying.filter(func(other: Dictionary) -> bool: return not is_same(other, shot))
	if others.size() == flying.size():
		return  # 기다리다 이미 정리한 발
	_board.shots_flying[index] = others
	_panels.update_enemy(index)
	_hits.show_hit("enemy_%d" % index, shot["amount"], shot["dtype"], shot["is_crit"])
	if others.is_empty():
		_board.shots_flying.erase(index)
		if _held_deaths.has(index):
			var death_fx: Callable = _held_deaths[index]
			_held_deaths.erase(index)
			death_fx.call()
