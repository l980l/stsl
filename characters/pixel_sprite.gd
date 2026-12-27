# characters/pixel_sprite.gd
# 픽셀 캐릭터 재생기. 그림과 동작 표는 tools/pixel/build.py 가 만든다 (assets/pixel/).
# 캐릭터 노드(character_placeholder / enemy_placeholder)의 자식으로 붙고, 시트가 없는 캐릭터는 원래 일러스트를 쓴다.
extends Sprite2D

const SHEETS: Dictionary = preload("res://assets/pixel/pixel_sheets.gd").SHEETS
const _DIR := "res://assets/pixel/characters/"
const DOT := 2.0  # 그림의 점 하나 = 화면 2픽셀 (1920×1080, 카메라 1배)
const _FOOT_Y := 102.0  # 캐릭터 노드 위치에서 발끝까지 (battle_scene 의 발 그림자 높이)

static var enabled := true  # 디버그 Shift+J — 옛 일러스트와 번갈아 보기

var _meta: Dictionary = {}
var _anim := ""
var _frame := 0
var _left := 0.0  # 이 프레임에 남은 시간(초)
var _speed := 1.0
var _next := ""  # 하던 동작을 마친 뒤 이어서 할 버프·디버프 동작

static func has(id: String) -> bool:
	return enabled and SHEETS.has(id)

static func path(id: String) -> String:
	return _DIR + id + ".png"

# 전투 밖(도감·영웅 선택)에 세우는 대기 자세 한 장
static func still(id: String) -> AtlasTexture:
	var m: Dictionary = SHEETS[id]
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path(id))
	atlas.region = Rect2(m["root"][0] + m["box"][0], m["anims"]["idle"]["row"] * m["h"] + m["root"][1] + m["box"][1], m["box"][2], m["box"][3])
	return atlas

# 차례 표시줄에 쓰는 얼굴 조각
static func face(id: String) -> AtlasTexture:
	var m: Dictionary = SHEETS[id]
	var atlas := AtlasTexture.new()
	atlas.atlas = load(path(id))
	atlas.region = Rect2(m["root"][0] + m["face"][0], m["root"][1] + m["face"][1], m["face"][2], m["face"][2])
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
	texture = load(path(id))
	offset = -Vector2(_meta["root"][0], _meta["root"][1])
	_anim = ""
	play("idle")

# attack / cast / hurt / buff / debuff / death / phase / idle. 시트에 없는 동작은 무시한다.
func play(anim: String) -> void:
	if not _meta["anims"].has(anim):
		return
	if _anim == "death" and anim != "idle":
		return  # 쓰러진 뒤에는 되살아날 때만 움직인다
	if anim == "hurt" and _anim in ["attack", "cast", "phase"]:
		return  # 맞아도 하던 동작은 마친다 (번쩍임과 흔들림은 따로 나온다)
	if anim == "cast" and _anim == "cast":
		return  # 병사 일제 사격처럼 잇따라 불려도 팔을 다시 들지 않는다
	if anim in ["buff", "debuff"] and _anim in ["attack", "cast", "phase", "hurt", "buff", "debuff"]:
		if anim != _anim:
			_next = anim  # 스스로 거는 버프는 시전이 끝난 뒤에 이어진다
		return
	if anim != "hurt":
		_next = ""
	_anim = anim
	_left = 0.0
	var gs := get_node_or_null("/root/GameSettings") if is_inside_tree() else null
	_speed = gs.anim_speed_multiplier if gs != null and anim != "idle" else 1.0
	# 같은 적이 여럿일 때 숨을 똑같이 쉬지 않도록 대기 동작은 아무 프레임에서나 시작한다
	_show_frame(randi() % _meta["anims"][anim]["holds"].size() if anim == "idle" else 0)
	set_process(true)

# 쓰러진 채로 전투에 들어온 캐릭터 — 쓰러지는 동작 없이 마지막 자세로 둔다.
func lie_dead() -> void:
	if not _meta["anims"].has("death"):
		return
	_anim = "death"
	_show_frame(_meta["anims"]["death"]["holds"].size() - 1)
	set_process(false)

func _process(delta: float) -> void:
	_left -= delta * _speed
	while _left <= 0.0:
		var a: Dictionary = _meta["anims"][_anim]
		if _frame + 1 < a["holds"].size():
			_show_frame(_frame + 1)
		elif a["loop"]:
			_show_frame(0)
		elif _anim == "death":
			set_process(false)  # 쓰러진 자세로 남는다
			return
		else:
			var then := _next if _next != "" else "idle"
			_anim = ""
			play(then)

func _show_frame(i: int) -> void:
	var a: Dictionary = _meta["anims"][_anim]
	_frame = i
	_left += a["holds"][i] / float(a["fps"])
	region_rect = Rect2(i * _meta["w"], a["row"] * _meta["h"], _meta["w"], _meta["h"])

# 대기 자세가 차지하는 화면 칸 (캐릭터 노드 위치 기준, 카메라 1배)
func box() -> Rect2:
	var b: Array = _meta["box"]
	var left: float = b[0] if (get_parent() as Node2D).scale.x > 0.0 else -(b[0] + b[2])
	return Rect2(left * DOT, _FOOT_Y + b[1] * DOT, b[2] * DOT, b[3] * DOT)
