# characters/pixel_sprite.gd
# 픽셀 캐릭터 재생기. 그림과 동작 표는 tools/pixel/build.py 가 만든다 (assets/pixel/).
# 캐릭터 노드(character_placeholder / enemy_placeholder)의 자식으로 붙고, 시트가 없는 캐릭터는 원래 일러스트를 쓴다.
extends Sprite2D

static var SHEETS: Dictionary = load("res://assets/pixel/pixel_sheets.tres").sheets
const _DIR := "res://assets/pixel/characters/"
const _MOVES := "res://assets/pixel/moves/"  # 무기와 스킬마다 따로 짠 동작 (표의 frames)
const _GHOST := Color(0.45, 0.7, 1.0, 0.55)
const _Z_RUSH := 1140  # 달려드는 동안은 다른 캐릭터(~1080)보다 앞, 이펙트(1150)보다 뒤에 그린다
const _SLIDE_TIME := 0.12
const _FIDGET_BREATHS := Vector2i(4, 8)  # 숨을 이만큼 쉴 때마다 무기를 고쳐 쥐거나 둘러본다
const DOT := 2.0  # 그림의 점 하나 = 화면 2픽셀 (1920×1080, 카메라 1배)
const _FOOT_Y := 102.0  # 캐릭터 노드 위치에서 발끝까지 (battle_scene 의 발 그림자 높이)

static var enabled := true  # 디버그 Shift+J — 옛 일러스트와 번갈아 보기

var _meta: Dictionary = {}
var _anim := ""
var _frame := 0
var _left := 0.0  # 이 프레임에 남은 시간(초)
var _speed := 1.0
var _lead := 1.0  # 닿는 순간까지의 빠르기 (이펙트에 맞춘다)
var _strong := false  # 강한 공격: 닿을 때까지 잔상을 남긴다
var _sheet: Texture2D = null
var _moves: Texture2D = null
var _rush := Vector2.ZERO  # 표적 앞까지 달려갈 거리(점). 0 이면 표에 적힌 만큼만 나간다
var _spot := Vector2.ZERO  # 지금 제자리에서 나가 있는 거리(점)
var _slide := Vector2.ZERO  # 달려간 채 다음 동작을 시작하면 그 거리를 이만큼 남겨 두고 미끄러져 돌아온다
var _held: Array = []  # 손에 쥔 이펙트
var _riders: Array = []  # 몸에 걸린 이펙트. 적에게 달려가 있는 동안 몸을 따라다닌다
var _veiled: Array = []  # 달려들 때까지 숨겨 둔 근접 이펙트
var _off := false  # 표적까지 절반 넘게 달려왔는지
var take := 0  # 몇 번째 동작인지
var _breaths := 0  # 대기 변화 동작이 나올 때까지 남은 숨쉬기 횟수
var _next := ""  # 하던 동작을 마친 뒤 이어서 할 버프·디버프 동작


static func has(id: String) -> bool:
	return enabled and SHEETS.has(id)


static func path(id: String) -> String:
	return _DIR + id + ".png"


static func moves_path(id: String) -> String:
	return _MOVES + id + ".png"


# 동작을 시작하고 마지막으로 닿는 순간까지의 시간(초). 닿는 순간이 없으면 0
static func hit_time(id: String, anim: String) -> float:
	var a: Dictionary = SHEETS[id]["anims"].get(anim, {}) if SHEETS.has(id) else {}
	if a.get("hits", []).is_empty():
		return 0.0
	var beats := 0.0
	for i: int in int(a["hits"][-1]):
		beats += a["holds"][i]
	return beats / float(a["fps"])


# 전투 밖(도감·영웅 선택)에 세우는 대기 자세 한 장
static func still(id: String) -> AtlasTexture:
	var m: Dictionary = SHEETS[id]
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path(id))
	atlas.region = Rect2(
			m["root"][0] + m["box"][0],
			m["anims"]["idle"]["row"] * m["h"] + m["root"][1] + m["box"][1],
			m["box"][2],
			m["box"][3]
	)
	return atlas


# 차례 표시줄에 쓰는 얼굴 조각
static func face(id: String) -> AtlasTexture:
	var m: Dictionary = SHEETS[id]
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path(id))
	atlas.region = Rect2(
			m["root"][0] + m["face"][0], m["root"][1] + m["face"][1], m["face"][2], m["face"][2]
	)
	return atlas


func _init() -> void:
	centered = false
	region_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	# 부모의 가로세로 배율이 달라서(1.44, 2.4) 거꾸로 나눠 점을 정사각형으로 맞춘다. 좌우 반전은 그대로 물려받는다.
	var ext: Vector2 = (get_parent() as Node2D).scale.abs()
	scale = Vector2(DOT, DOT) / ext
	position = Vector2(0.0, _FOOT_Y / ext.y)


func setup(id: String) -> void:
	_meta = SHEETS[id]
	_sheet = load(path(id))
	_moves = load(moves_path(id)) if _meta["anims"].values().any(
			func(a: Dictionary) -> bool: return a.has("frames")
	) else null
	_anim = ""
	play("idle")


# hurt / buff / debuff / death / phase / idle / fidget 과 공격·시전 동작(characters/motion_pick.gd).
# 시트에 없는 동작은 무시한다.
# hit_at 이 있으면 그 시각(초)에 닿도록 앞부분의 빠르기를 맞춘다.
# target(표적 캐릭터의 전역 위치)이 있으면 달려드는 동작은 무기가 그 자리에 닿을 때까지 나간다.
func play(anim: String, hit_at := -1.0, strong := false, target := Vector2.INF) -> void:
	if not _meta["anims"].has(anim):
		return
	if _anim == "death" and anim != "idle":
		return  # 쓰러진 뒤에는 되살아날 때만 움직인다
	var acting := not _anim in ["", "idle", "fidget", "hurt", "buff", "debuff", "death"]
	if anim == "hurt" and acting:
		return  # 맞아도 하던 동작은 마친다 (번쩍임과 흔들림은 따로 나온다)
	if anim == "cast" and _anim == "cast":
		return  # 병사 일제 사격처럼 잇따라 불려도 팔을 다시 들지 않는다
	if anim in ["buff", "debuff"] and (acting or _anim in ["hurt", "buff", "debuff"]):
		if anim != _anim:
			_next = anim  # 스스로 거는 버프는 시전이 끝난 뒤에 이어진다
		return
	if anim != "hurt":
		_next = ""
	var rested := _anim == "fidget"
	_anim = anim
	take += 1
	_held.clear()
	_unveil()
	_off = false
	_left = 0.0
	var gs := get_node_or_null("/root/GameSettings") if is_inside_tree() else null
	_speed = gs.anim_speed_multiplier if gs != null and not anim in ["idle", "fidget"] else 1.0
	_strong = strong
	_lead = _speed
	_rush = _rush_to(target)
	_slide = _spot
	z_as_relative = _rush == Vector2.ZERO
	z_index = 0 if z_as_relative else _Z_RUSH
	if hit_at > 0.0:
		for i: int in _meta["anims"][anim].get("hits", []).slice(-1):
			var beats := 0.0
			for j in i:
				beats += _meta["anims"][anim]["holds"][j]
			_lead = beats / float(_meta["anims"][anim]["fps"]) / hit_at
	# 같은 적이 여럿일 때 숨을 똑같이 쉬지 않도록 대기 동작은 아무 프레임에서나 시작한다
	var resting := anim == "idle" and not rested
	_show_frame(randi() % _meta["anims"][anim]["holds"].size() if resting else 0)
	_breaths = randi_range(_FIDGET_BREATHS.x, _FIDGET_BREATHS.y)
	set_process(true)


# 쓰러진 채로 전투에 들어온 캐릭터 — 쓰러지는 동작 없이 마지막 자세로 둔다.
func lie_dead() -> void:
	if not _meta["anims"].has("death"):
		return
	_anim = "death"
	_unveil()
	_rush = Vector2.ZERO
	_slide = Vector2.ZERO
	z_as_relative = true
	z_index = 0
	_show_frame(_meta["anims"]["death"]["holds"].size() - 1)
	set_process(false)


func _process(delta: float) -> void:
	_left -= delta * (_lead if _before_hit() else _speed)
	while _left <= 0.0:
		var a: Dictionary = _meta["anims"][_anim]
		if _frame + 1 < a["holds"].size():
			_show_frame(_frame + 1)
		elif a["loop"]:
			_breaths -= 1
			if _breaths <= 0 and _anim == "idle" and _meta["anims"].has("fidget"):
				var late := _left
				play("fidget")
				_left += late
			else:
				_show_frame(0)
		elif _anim == "death":
			set_process(false)  # 쓰러진 자세로 남는다
			return
		else:
			var then := _next if _next != "" else "idle"
			if _anim != "fidget":
				_anim = ""
			play(then)
	if _rush != Vector2.ZERO or _slide != Vector2.ZERO:
		_slide = _slide.move_toward(Vector2.ZERO, maxf(_slide.length(), 60.0) * delta / _SLIDE_TIME)
		_place()


func _show_frame(i: int) -> void:
	var a: Dictionary = _meta["anims"][_anim]
	if _strong and i > 0 and _before_hit() and is_inside_tree():
		_leave_ghost()
	_frame = i
	_left += a["holds"][i] / float(a["fps"])
	if a.has("frames"):
		var f: Array = a["frames"][i]
		texture = _moves
		region_rect = Rect2(f[0], f[1], f[2], f[3])
		offset = Vector2(f[4], f[5])
	else:
		texture = _sheet
		region_rect = Rect2(i * _meta["w"], a["row"] * _meta["h"], _meta["w"], _meta["h"])
		offset = -Vector2(_meta["root"][0], _meta["root"][1])
	_place()
	if not _held.is_empty():
		_move_held()


# 표적까지 나아간 만큼 그림과 발 그림자를 옮긴다. 오래 머무는 프레임은 마지막 두 박자에만 다음 자리로 옮겨 간다.
func _place() -> void:
	if get_parent() == null:
		return
	var at := Vector2.ZERO
	if _rush != Vector2.ZERO:
		var a: Dictionary = _meta["anims"][_anim]
		var go: Array = a["go"]
		var last: float = go[int(a["hits"][-1])]
		var then: float = go[mini(_frame + 1, go.size() - 1)]
		var along := lerpf(
				go[_frame],
				then,
				clampf(1.0 - _left * a["fps"] / minf(a["holds"][_frame], 2.0), 0.0, 1.0)
		)
		if along >= last * 0.5 and not _off:
			_off = true
			_unveil()
		at = (_rush * minf(along / last, 1.0) + Vector2(
				maxf(0.0, along - last), 0.0
		) - Vector2(go[_frame], 0.0)).round()
		_spot = at + Vector2(go[_frame], 0.0)
	else:
		_spot = Vector2.ZERO
	at += _slide.round()
	_spot += _slide
	var ext: Vector2 = (get_parent() as Node2D).scale.abs()
	position = (Vector2(0.0, _FOOT_Y) + at * DOT) / ext
	var shadow: Variant = (
			get_parent().get_meta("ground_shadow")
			if get_parent().has_meta("ground_shadow")
			else null
	)
	if is_instance_valid(shadow):
		shadow.offset = away()
	for fx: Variant in _riders:
		if is_instance_valid(fx):
			fx.position = away()
	_riders = _riders.filter(is_instance_valid)


# 내민 무기의 끝이 표적의 몸 가운데에 닿는 자리까지의 거리(점)
func _rush_to(target: Vector2) -> Vector2:
	var a: Dictionary = _meta["anims"][_anim]
	if not a.has("go") or not target.is_finite():
		return Vector2.ZERO
	var i := int(a["hits"][-1])
	var f: Array = a["frames"][i]
	var body: Node2D = get_parent()
	var gap := (target - body.global_position) / DOT
	var tip: float = f[4] + f[2] - a["go"][i]
	return Vector2(maxf(a["go"][i], gap.x * signf(body.scale.x) - tip), gap.y)


func _before_hit() -> bool:
	var hits: Array = _meta["anims"][_anim].get("hits", []) if _anim != "" else []
	return not hits.is_empty() and _frame < int(hits[-1])


# 지금 자세를 옅은 푸른빛으로 남긴다 (강한 공격만)
func _leave_ghost() -> void:
	var g := Sprite2D.new()
	g.texture = texture
	g.region_enabled = true
	g.region_rect = region_rect
	g.centered = false
	g.offset = offset
	g.position = position
	g.scale = scale
	g.z_index = z_index
	g.z_as_relative = z_as_relative
	g.texture_filter = texture_filter
	g.modulate = _GHOST
	get_parent().add_child(g)
	get_parent().move_child(g, get_index())
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22 / maxf(_speed, 0.01))
	tw.tween_callback(g.queue_free)


# 지금 동작이 닿는 순간 손이나 무기가 나가 있는 거리(화면 픽셀). toward: 상대가 있는 쪽(1 오른쪽, -1 왼쪽)
func reach(toward: float) -> float:
	var a: Dictionary = _meta["anims"].get(_anim, {})
	if not a.has("frames") or a.get("hits", []).is_empty():
		return 0.0
	var i := int(a["hits"][-1])
	var f: Array = a["frames"][i]
	var ran: float = a["go"][i] if _rush != Vector2.ZERO else 0.0  # 달려간 거리는 rushed() 로 따로 센다
	var side: float = toward * signf((get_parent() as Node2D).scale.x)
	return maxf(0.0, (f[4] + f[2] - ran if side > 0.0 else -f[4]) * DOT)


# 투사체가 나가는 손(활은 화살촉)의 전역 자리. 몬스터는 내민 손이나 입 한 곳(tip). 내쏘는 동작이 아니면 INF
func hand() -> Vector2:
	var hands: Array = _meta["anims"].get(_anim, {}).get("hand", [])
	if hands.is_empty():
		return tip()
	var h: Array = hands[_frame]
	var body: Node2D = get_parent()
	return body.global_position + Vector2(h[0] * signf(body.scale.x) * DOT, _FOOT_Y + h[1] * DOT)


# 몬스터가 내쏘는 자리: 지금 동작이 닿는 순간 내민 손이나 입의 전역 자리. 없으면 INF
func tip() -> Vector2:
	var t: Array = _meta["anims"].get(_anim, {}).get("tip", [])
	if t.is_empty():
		return Vector2.INF
	var body: Node2D = get_parent()
	return body.global_position + Vector2(t[0] * signf(body.scale.x) * DOT, _FOOT_Y + t[1] * DOT)


# 몸에 거는 이펙트를 싣는다
func ride(fx: Node2D) -> void:
	_riders.append(fx)
	fx.position = away()


# 주문과 투사체를 손에 쥔다. 내쏘는 순간까지 손을 따라다니다가 그 자리에서 날아간다.
func carry(fx: Node2D) -> void:
	if hand().is_finite() and "_caster" in fx:
		_held.append(fx)
		_move_held()


func _move_held() -> void:
	var at := hand()
	_held = _held.filter(is_instance_valid)
	if not at.is_finite():
		_held.clear()
	for fx: Node2D in _held:
		fx._caster = at
		if "_hand" in fx:  # 약화
			fx._hand = at
		if "_halo_at" in fx:  # 성스러운 화살
			fx._halo_at = at
		if fx.get("_charge_orb") != null:
			fx._charge_orb.position = at
		if fx.get("_gpu_channel") != null:
			fx._gpu_channel.position = at
	if not _before_hit():
		_held.clear()


# 근접 이펙트는 몸이 절반 넘게 다가올 때까지 숨긴다. 제자리에서 힘을 모으는 동안 표적 앞에 먼저 뜨지 않게 한다.
func veil(fx: Node2D) -> void:
	if _rush != Vector2.ZERO and "tail_shown" in fx:
		fx.tail_shown = false
	if _rush != Vector2.ZERO and not _off and _before_hit():
		fx.visible = false
		_veiled.append(fx)


func _unveil() -> void:
	for fx: Variant in _veiled:
		if is_instance_valid(fx):
			fx.visible = true
	_veiled.clear()


# 그 화살이 떠나는 순간 — 아직 겨누고 있으면 바로 놓는 자세로 넘긴다.
func release(fx: Node2D) -> void:
	if _held.has(fx) and _before_hit():
		_held.clear()
		_left = 0.0
		_show_frame(int(_meta["anims"][_anim]["hits"][-1]))


# 표적에게 달려가 닿는 순간 발이 옮겨 간 거리(화면 픽셀)
func rushed() -> Vector2:
	return _rush * Vector2(signf((get_parent() as Node2D).scale.x), 1.0) * DOT


# 지금 제자리에서 나가 있는 거리(화면 픽셀)
func away() -> Vector2:
	return (_spot * Vector2(signf((get_parent() as Node2D).scale.x), 1.0) * DOT).round()


# 대기 자세가 차지하는 화면 칸 (캐릭터 노드 위치 기준, 카메라 1배)
func box() -> Rect2:
	var b: Array = _meta["box"]
	var left: float = b[0] if (get_parent() as Node2D).scale.x > 0.0 else -(b[0] + b[2])
	return Rect2(left * DOT, _FOOT_Y + b[1] * DOT, b[2] * DOT, b[3] * DOT)
