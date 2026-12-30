# scenes/battle/battle_scene.gd
extends Node2D

const EffectRes = preload("res://resources/effect_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const _INTENT_GRAD_SHADER = preload("res://assets/shaders/intent_gradient.gdshader")
const SoldierSquad := preload("res://scenes/battle/soldier_squad.gd")
const CARD_SCENE := preload("res://scenes/card/card_scene_v2.tscn")
const CardReadout := preload("res://scenes/battle/battle_card_readout.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const MotionPick := preload("res://characters/motion_pick.gd")
const SignatureSys := preload("res://autoload/enemy_signature_system.gd")
const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const _PixelFx := preload("res://scenes/vfx/pixel_fx.gd")
const _PIXEL_PASS_SHADER := preload("res://assets/shaders/pixel_pass.gdshader")
const _Z_VFX := 1150  # 이펙트 — 캐릭터(~1080) 위, 화면 픽셀화(1199)와 캐릭터 UI(1200) 아래
func _make_card() -> Control:
	return CARD_SCENE.instantiate()
const ARROW_CHEVRON_TEX := preload("res://assets/art/ui/arrow_chevron.svg")
const ARROW_HEAD_TEX    := preload("res://assets/art/ui/arrow_head.svg")
const CURSOR_TEX        := preload("res://assets/art/ui/cursor.svg")

const WINDOW_W := 1920
const WINDOW_H := 1080
const SLOT_W := 240
const SLOT_H := 280
# 캐릭터 스프라이트 영역 — character_placeholder._SPRITE_W/H (80) × char_node.scale (1.44, 2.4)
const SPRITE_AREA_W := 115.2  # 80 * 1.44
const SPRITE_AREA_H := 192.0  # 80 * 2.4
# 캐릭터 노드의 position.y(slot.y + 174) 기준 발 끝까지의 offset.
# sprite 자체 절반 높이 (placeholder 80 × scale 2.4 / 2). 바닥 VFX 정렬용.
const _CHAR_FOOT_Y_OFFSET := 96.0
const BOTTOM_Y := 840
const CARD_W := 110
const CARD_H := 160
const BASE_CARD_SCALE := 1.4
const FAN_PIVOT_Y_OFFSET := 1200.0
const FAN_ANGLE_PER_CARD := 0.10
const FAN_MAX_TOTAL_ANGLE := 0.9
const HAND_MAX_GAP := 200.0  # 손패 카드 중심 간격 상한 — 카드 폭(140×1.4=196) + 여백. 적은 손패에서 제목이 겹치지 않게
const HAND_BASE_Y := 960
const MAX_ENEMY_COUNT := 6
const TOKEN_COLS := 6
const TOKEN_ROWS := 1

# 적 패널 일부 UI 사이드바 (영웅 줌인 시 우측 세로 트윈)
# Layout 은 base panel (SLOT_W=240, SLOT_H=280) 과 동일 — sidebar 내 node offset = base 와 같음.
# 따라서 별도 SIDEBAR_LAYOUT 불필요. sidebar 좌표 = _sidebar_panel_pos(칸) + (node.base - panel.base)
const SIDEBAR_X := 1620.0
const SIDEBAR_Y := 80.0    # turn_queue (y 18~52) 아래, 캐릭터 패널 위
const SIDEBAR_HEIGHT := 100.0  # 행동 칩부터 상태 줄까지. 목록은 한 줄이다 — 둘째 줄은 영웅 이름·HP 와 겹친다
const SIDEBAR_LEFT := 604.0  # 가장 왼쪽 칸. HP 바는 칸에서 14px 안쪽이라 유물 줄(11개, 608 에서 끝난다)과 닿지 않는다
const SIDEBAR_SLOT_HSPACE_MIN := 216.0  # hp_bar 폭 211 + 5px. 여섯이면 목록 전체가 오른쪽으로 64px 옮겨 간다
const SIDEBAR_SLOT_HSPACE_MAX := 340.0  # 적이 적을 때는 상태 줄이 길어도 옆 칸에 닿지 않게 벌린다
const TOP_BAR_H := 56.0  # 화면 맨 위 차례 문구와 책·설정 단추가 쓰는 높이
const SIG_ICON_LEFT := 196.0  # 신화 문양(칸 안 x 202~234) 왼쪽에서 행동 칩이 멈추는 자리
const SIDEBAR_EDGE_PAD := 8.0  # 목록의 상태 줄이 화면 오른쪽 끝, 옆 칸의 상태 줄과 띄우는 거리
var _enemy_sidebar_tween: Tween = null
const TOKEN_TILE_W := 111
const TOKEN_TILE_H := 138
const TOKEN_TILE_GAP := 4

# UI 참조 (Dictionary 배열)
# hero entry: {panel, name_lbl, hp_lbl, block_lbl, hero_id}
# enemy entry: {panel, intent_lbl, btn, name_lbl, hp_lbl, block_lbl}
var _hero_nodes: Array = []
var _enemy_nodes: Array = []
var _signatures_shown_this_turn: Dictionary = {}  # 시그니처 토스트 1회/턴 throttle

# 시그니처 발동 시 적 위치에 표시할 색상 (D — 시각 효과)
const SIGNATURE_COLORS := {
	"hubris":         Color(1.0, 0.45, 0.2),   # 그리스 — 붉은 분노
	"ragnarok":       Color(0.7, 0.25, 0.85),  # 북유럽 — 자주 운명
	"egyptian_curse": Color(0.45, 0.95, 0.4),  # 이집트 — 녹색 저주
	"karma":          Color(1.0, 0.85, 0.3),   # 불교 — 황금
	"yin_yang":       Color(0.85, 0.95, 1.0),  # 도교 — 청백
	"kekkai":         Color(1.0, 0.55, 0.78),  # 일본 — 벚꽃
}

# 신화 → 시그니처 아이콘 + 툴팁 desc 키 (적 panel 우측 상단 표시)
const SIGNATURE_INFO := {
	"greek":    {"emoji": "⚔",  "sig": "hubris",         "desc_key": "battle.signature.hubris.desc"},
	"norse":    {"emoji": "🌪", "sig": "ragnarok",       "desc_key": "battle.signature.ragnarok.desc"},
	"egyptian": {"emoji": "👁", "sig": "egyptian_curse", "desc_key": "battle.signature.egyptian_curse.desc"},
	"buddhist": {"emoji": "☸",  "sig": "karma",          "desc_key": "battle.signature.karma.desc"},
	"daoist":   {"emoji": "☯",  "sig": "yin_yang",       "desc_key": "battle.signature.yin_yang.desc"},
	"japanese": {"emoji": "🛡", "sig": "kekkai",         "desc_key": "battle.signature.kekkai.desc"},
}
var _card_buttons: Array = []
var _hero_char_nodes: Dictionary = {}  # hero_id → Node2D
var _enemy_char_nodes: Array = []      # index → Node2D

var _energy_label: Label
var _energy_hbox: HBoxContainer
var _end_turn_btn: TextureButton
var _deck_btn: TextureButton  # 덱 보기 버튼 — 튜토리얼 잠금 대상
var _message_label: Label
var _card_readout: PanelContainer
var _card_readout_title: Label
var _card_readout_body: Label
var _readout_card: Resource = null
var _readout_target: int = -1
var _tutorial: Node = null  # 튜토리얼 레슨일 때만 있다 (scenes/tutorial/tutorial_coach.gd)
var _relic_container: FlowContainer
var _energy_icon: TextureRect
var _turn_queue_box: HBoxContainer
var _turn_queue_slots: Array = []  # 각 슬롯: {root: PanelContainer, style: StyleBoxFlat, face: TextureRect, initials: Label}
var _turn_queue_faces: Dictionary = {}  # 일러스트 경로 → 윗부분 정사각 AtlasTexture
const TURN_QUEUE_CHIP := 48
const TURN_QUEUE_PREVIEW_COUNT: int = 5

# 화면 가운데 알림의 윗변. 위 배너와, 확대했을 때 가운데 영웅의 이름·체력 막대 사이 빈 띠다.
const TOAST_Y := 150.0

# UI 전용 CanvasLayer — 카메라 zoom 영향 없음 (카드/패널/버튼/라벨 등)
var _ui_layer: CanvasLayer = null

# 덱 보기 기본 탭 — 현재 영웅 없으면 마지막 차례 영웅
var _last_hero_actor_id: String = ""

func _setup_ui_layer() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 5  # 캐릭터/배경 위, SettingsOverlay(10) 아래
	add_child(_ui_layer)

# UI 노드 add_child 헬퍼 — _ui_layer 가 있으면 거기에, 없으면 self 에
func _ui_add(node: Node) -> void:
	if _ui_layer:
		_ui_layer.add_child(node)
	else:
		add_child(node)
var _selected_card: Resource = null
var _lose_played: bool = false

var _drag_card: Resource = null
# 적과 아군을 모두 고르는 카드(혈전)에서 이미 고른 적. -1이 아니면 버튼을 뗀 채 아군을 클릭하기를 기다리는 중이다.
var _ally_step_enemy: int = -1
var _drag_no_chevron: bool = false
var _drag_cancel_ready: bool = false
var _drag_chevrons: Array = []
# 드래그 화살표 머리는 grabbing 커서로 대체됨 (커서가 그 자리에 위치 — Sacred Cursors).
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_end_pos: Vector2 = Vector2.ZERO
var _drag_t_offset: float = 0.0

var _hero_status_containers: Dictionary = {}
var _enemy_status_containers: Array = []
var _last_card_play_pos: Vector2 = Vector2.ZERO
var _popup_stack: Dictionary = {}
var _grad_cache: Dictionary = {}
var _token_tile_nodes: Dictionary = {}
var _synergy_box: FlowContainer = null
var _active_powers_box: VBoxContainer = null
var _debug_badge: Label = null
var _debug_hp_target_mode: bool = false
var _debug_grid_visible: bool = false
var _debug_grid_nodes: Array = []
var _debug_token_hero_idx: int = 0

var _deck_viewer: CanvasLayer = null
var _deck_group:  Control     = null
var _pick_overlay: CanvasLayer = null
var _picked_card: Resource = null
var _pick_confirm_btn: Button = null
var _card_pick_in_progress: bool = false
var _pick_owner_id: String = ""
var _pick_is_optional: bool = false


const STATUS_EMOJI := {
	"poison_dmg": "☠", "weak": "↓", "vulnerable": "⚡",
	"morale": "★", "charm": "♥", "strength": "↑",
	"taunt": "►", "counter_block": "🛡", "charm_resistance": "💜",
	"invuln": "🛡", "counter_pool": "🔄", "marked_by": "🎯",
	"death_rattle": "💀", "sacrifice_bank": "🩸", "thorns": "🌵",
	"sig_greek": "⚔", "sig_norse": "🌪", "sig_egyptian": "👁",
	"sig_buddhist": "☸", "sig_daoist": "☯", "sig_japanese": "🌸",
}

# 내부 시그니처/메커니즘 추적 키 — 의도/상태 UI에 노출 안 함
const STATUS_INTERNAL_KEYS := [
	"poison_dur", "counter_ratio", "damage_taken",
	"greek_hubris_pending", "norse_ragnarok_fired",
	"daoist_stance", "japanese_turn_count",
	"charge_remaining", "_charge_block_advance",
	"taunt_source",  # 도발 시전자 추적용 — UI 표시 X (tooltip 에서만 사용)
	"duel_lock_owner", # 결투 시전자 — 결투 툴팁에서만 표시
	# 신규 적 메커니즘 internal — 별도 UI 표시 (현재 mode/affinity/weakness 는 weakness_alert/intent 라벨)
	"current_mode_index", "current_mode", "current_affinity", "current_weakness",
	"exiled", "next_attack_first_hit_bonus"  # 예약 효과는 카드 설명에서 확인
]

func _trf(key: String, args) -> String:
	var sig := SignatureSys.sig_of(key)
	if sig != "":
		key = SignatureSys.desc_key(sig)
	if key == "synergy.napoleon_yi.desc" and preload("res://resources/balance/combat_scale.gd").enabled():
		key = "synergy.napoleon_yi.small.desc"
	var s := tr(key)
	if "%d" in s or "%s" in s or "%f" in s:
		s = s % args
		# 몬스터 장치 문구는 "%d을"처럼 조사를 하나로 적어 둔다. 한국어에서는 채운 숫자에 맞게 고친다 (카드 설명과 같은 규칙).
		if key.begins_with("mech.") and TranslationServer.get_locale().begins_with("ko"):
			s = EffectResource.fix_korean_number_particles(s)
		return s
	return s.replace("%%", "%")

# damage_type 영어 키 → i18n 번역. 미등록 dtype 은 raw 영어 fallback.
func _i18n_dtype(dtype: String) -> String:
	var key := "battle.element." + dtype
	var translated := tr(key)
	return translated if translated != key else dtype

func _i18n_status_kw(status_type: String) -> String:
	# 상태/키워드 영어 raw → 현지화 명칭. block 은 keyword.block(방어도), 나머지는 status.X.name.
	var key := "keyword.block" if status_type == "block" else "status.%s.name" % status_type
	var t := tr(key)
	return t if t != key else status_type

# 신화 시그니처 desc 의 %s placeholder 에 들어갈 번역된 키워드 args 배열.
# signature.X.desc 가 동적 합성 형식으로 변경 (Attack/Vulnerable 등 raw 영어 제거).
# 값은 enemy_signature_system.gd 가 정한다.
func _signature_desc_args(mythology: String) -> Array:
	return SignatureSys.desc_args(mythology)

# battle.signature.X.desc 키 → placeholder args.
# 시그니처 보스 emoji 아이콘 / 활성 시너지 tooltip 에 사용.
func _battle_sig_desc_args(desc_key: String) -> Array:
	match desc_key:
		"synergy.yi_cleopatra.desc", "synergy.joan_yi.desc", "synergy.joan_genghis.desc":
			return [BattleManager._combat_literal(30)]
		"synergy.joan_cleopatra.desc":
			return [BattleManager._combat_literal(15)]
		"synergy.napoleon_cleopatra.desc":
			return [BattleManager._combat_literal(3)]
		"synergy.genghis_cleopatra.desc":
			return [BattleManager._combat_literal(5)]
		_:
			return SignatureSys.desc_args(SignatureSys.sig_of(desc_key))  # 시그니처가 아니면 빈 배열

func _ready() -> void:
	var profile_started := Time.get_ticks_usec()
	var stage_started := profile_started
	# y-sort: 캐릭터·전경 SVG 모두 같은 좌표계 — y 큰(아래) 노드가 위로 자동 정렬
	y_sort_enabled = true
	_setup_ui_layer()  # UI 전용 CanvasLayer 먼저 — _build_ui 가 거기에 add_child
	_build_ui()
	_profile_cpu_span("battle.build_ui", stage_started)
	stage_started = Time.get_ticks_usec()
	_setup_kill_cam()
	_setup_pixel_pass()
	if OS.is_debug_build():
		_build_debug_tooltip()
	BattleManager.team_mgr = TeamManager
	BattleManager.deck_mgr = DeckManager
	_connect_signals()
	_start_battle()
	_profile_cpu_span("battle.setup_actors", stage_started)
	_play_battle_bgm()
	# 언어 변경 시 적 이름 갱신 (카드/intent 는 자체 갱신).
	LocaleManager.locale_changed.connect(_on_locale_changed_battle)
	if OS.is_debug_build():
		_debug_badge = Label.new()
		_debug_badge.position = Vector2(1500, 20)
		_debug_badge.add_theme_font_size_override("font_size", 14)
		_debug_badge.add_theme_color_override("font_color", Color.RED)
		_debug_badge.visible = false
		add_child(_debug_badge)
	_profile_cpu_span("battle.ready", profile_started)

func _profile_cpu_span(stage: String, started_usec: int) -> void:
	if OS.get_environment("STSL_PROFILE_CPU") == "1":
		print("[stsl_cpu] ", JSON.stringify({"stage": stage, "ms": (Time.get_ticks_usec() - started_usec) / 1000.0,
			"chapter": GameManager.current_chapter, "act": GameManager.current_act, "floor": GameManager.current_floor}))

func _process(delta: float) -> void:
	if _readout_card != null and (not BattleManager.is_player_turn or not BattleManager.is_battle_active or _card_pick_in_progress or _deck_viewer != null or not DeckManager.get_hand(_readout_card.owner_id).has(_readout_card)):
		_hide_card_readout()
	_update_camera_sway(delta)
	if _drag_card != null and not _drag_chevrons.is_empty():
		_drag_t_offset = fmod(_drag_t_offset + delta * 0.165, 1.0)
		_update_drag_chevrons()
	_update_enemy_sidebar_positions()
	_update_pixel_pass()

func _build_debug_tooltip() -> void:
	pass  # DebugManager autoload에서 전역 처리

# ─────────────────────────────────────────────
# UI 빌드
# ─────────────────────────────────────────────

var _banner_eyebrow: Label = null
var _banner_bg: TextureRect = null

# 픽셀 배너: 어두운 띠가 막·층 글자까지 덮고(글자는 띠 위로), 띠 끝이 회색으로 뜨지 않게 검정으로 사라진다.
func _dress_banner() -> void:
	var on := PixelSprite.enabled
	_banner_eyebrow.z_index = 1 if on else 0
	_banner_eyebrow.position.y = 3.0 if on else 6.0
	_banner_bg.position.y = 0.0 if on else 18.0
	_banner_bg.size.y = 66.0 if on else 48.0
	var grad: Gradient = (_banner_bg.texture as GradientTexture1D).gradient
	for i in [0, 2]:
		grad.set_color(i, Color(0, 0, 0, 0) if on else Color.TRANSPARENT)

func _build_ui() -> void:
	var background_started := Time.get_ticks_usec()
	# 배경 — M7.5 v2 SVG 컴포지션 + 무작위 환경(시각/날씨) + critters + weather 입자
	if true:
		var SBG := preload("res://scenes/components/scene_background.gd")
		_scene_bg = SBG.new()
		var act_v: int = GameManager.current_act if GameManager else 1
		if GameManager.tutorial_lesson_id != "":  # 튜토리얼은 언제나 같은 맑은 낮
			_scene_bg.force_env(_current_mythology(), act_v, 7, "day", "clear", _build_bg_occupied_rects())
		else:
			_scene_bg.setup(_current_mythology(), act_v, randi(), _build_bg_occupied_rects())
		add_child(_scene_bg)
		# fg specs → self 자식으로 spawn (y_sort_enabled 가 캐릭터와 자동 정렬)
		_scene_bg.spawn_front(self)
		# critters (새/별똥별) + weather (비/눈) — env 공유
		var env: Dictionary = _scene_bg.current_env
		var critters_script := preload("res://scenes/components/scene_critters.gd")
		var critters = critters_script.new()
		add_child(critters)
		critters.setup(env)
		var weather_script := preload("res://scenes/components/weather_particles.gd")
		_weather_fx = weather_script.new()
		add_child(_weather_fx)
		_weather_fx.setup(env.get("weather", "clear"))  # z_index=950 자체 set
	else:
		var bg := ColorRect.new()
		bg.color = SacredPalette.INK_1000
		bg.position = Vector2.ZERO
		bg.size = Vector2(WINDOW_W, WINDOW_H)
		add_child(bg)

	_profile_cpu_span("battle.background", background_started)
	# 상단 배너 (eyebrow + 메시지 + gradient 구분선)
	var banner := Control.new()
	banner.position = Vector2(WINDOW_W / 2.0 - 300, 0)
	banner.size = Vector2(600, 72)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)

	var banner_eyebrow := Label.new()
	banner_eyebrow.theme_type_variation = "EyebrowLabel"
	banner_eyebrow.text = "— ACT %d · FLOOR %d —" % [GameManager.current_act, GameManager.current_floor + 1]
	banner_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_eyebrow.position = Vector2(0, 6)
	banner_eyebrow.size = Vector2(600, 18)
	banner_eyebrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(banner_eyebrow)
	BattleDots.attach_text(banner_eyebrow)
	_banner_eyebrow = banner_eyebrow

	var msg_bg_grad := Gradient.new()
	msg_bg_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	msg_bg_grad.colors = PackedColorArray([
		Color.TRANSPARENT,
		Color(0.0, 0.0, 0.0, 0.65),
		Color.TRANSPARENT])
	var msg_bg_tex := GradientTexture1D.new()
	msg_bg_tex.gradient = msg_bg_grad
	var msg_bg := TextureRect.new()
	msg_bg.texture = msg_bg_tex
	msg_bg.position = Vector2(0, 18)
	msg_bg.size = Vector2(600, 48)
	msg_bg.stretch_mode = TextureRect.STRETCH_SCALE
	msg_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(msg_bg)
	_banner_bg = msg_bg

	_message_label = Label.new()
	_message_label.theme_type_variation = "TitleLabel"
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.add_theme_font_size_override("font_size", 26)
	_message_label.position = Vector2(0, 24)
	_message_label.size = Vector2(600, 36)
	banner.add_child(_message_label)
	BattleDots.attach_text(_message_label, true)
	_dress_banner()
	_build_card_readout()

	var banner_grad := Gradient.new()
	banner_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	banner_grad.colors = PackedColorArray([
		Color.TRANSPARENT,
		Color(SacredPalette.BRASS_500.r, SacredPalette.BRASS_500.g, SacredPalette.BRASS_500.b, 0.5),
		Color.TRANSPARENT])
	var banner_grad_tex := GradientTexture1D.new()
	banner_grad_tex.gradient = banner_grad
	var banner_rule := TextureRect.new()
	banner_rule.texture = banner_grad_tex
	banner_rule.position = Vector2(0, 63)
	banner_rule.size = Vector2(600, 2)
	banner_rule.stretch_mode = TextureRect.STRETCH_SCALE
	banner_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(banner_rule)

	var banner_diamond := Label.new()
	banner_diamond.text = "✦"
	banner_diamond.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	banner_diamond.add_theme_font_size_override("font_size", 10)  # 장식 글리프 — 글자 크기 하한 예외
	banner_diamond.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_diamond.position = Vector2(0, 57)
	banner_diamond.size = Vector2(600, 12)
	banner_diamond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(banner_diamond)

	# 에너지 + 덱 보기(위) + 턴 종료(아래) — 세로 스택, 같은 중심 x, 모두 20% 확대
	const _ICON_BTN_PX := 76       # 64 → +20%, 픽셀 그림(38점)의 2배
	const _ICON_STACK_GAP := 10    # 에너지와 아이콘 세로 간격
	const _ENERGY_W := 216         # 180 → +20%
	const _ENERGY_H := 38          # 32 → +20%
	const _ENERGY_CENTER_X := WINDOW_W - 110  # 기존 hbox 중심 유지

	# 에너지 UI — 아이콘 + 숫자만, 핸드 구분선 높이에 맞춤
	_energy_hbox = HBoxContainer.new()
	_energy_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_energy_hbox.add_theme_constant_override("separation", 17)  # 14 → +20%
	_energy_hbox.position = Vector2(_ENERGY_CENTER_X - _ENERGY_W / 2.0, BOTTOM_Y - 26)
	_energy_hbox.size = Vector2(_ENERGY_W, _ENERGY_H)
	add_child(_energy_hbox)

	var energy_icon := TextureRect.new()
	energy_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	energy_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	energy_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	energy_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_hbox.add_child(energy_icon)
	_energy_icon = energy_icon

	_energy_label = Label.new()
	_energy_label.theme_type_variation = "EyebrowLabel"
	_energy_label.add_theme_font_size_override("font_size", 26)  # 22 → +20%
	_energy_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_energy_label.text = "0/3"
	_energy_hbox.add_child(_energy_label)
	BattleDots.attach_text(_energy_label, true)

	# 덱 보기(에너지 위) / 턴 종료(에너지 아래) — 중심 x 정렬, 세로로 분리해 클릭 실수 방지
	var _icon_x: int = _ENERGY_CENTER_X - int(_ICON_BTN_PX / 2.0)
	var deck_btn := TextureButton.new()
	deck_btn.ignore_texture_size = true
	deck_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	deck_btn.position = Vector2(_icon_x, BOTTOM_Y - 26 - _ICON_STACK_GAP - _ICON_BTN_PX)
	deck_btn.size = Vector2(_ICON_BTN_PX, _ICON_BTN_PX)
	deck_btn.pressed.connect(_show_deck_viewer_in_battle)
	add_child(deck_btn)
	_attach_icon_hover_anim(deck_btn)
	_deck_btn = deck_btn

	_end_turn_btn = TextureButton.new()
	_end_turn_btn.ignore_texture_size = true
	_end_turn_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_end_turn_btn.position = Vector2(_icon_x, BOTTOM_Y - 26 + _ENERGY_H + _ICON_STACK_GAP)
	_end_turn_btn.size = Vector2(_ICON_BTN_PX, _ICON_BTN_PX)
	_end_turn_btn.pressed.connect(_on_end_turn_pressed)
	add_child(_end_turn_btn)
	_attach_icon_hover_anim(_end_turn_btn)
	_dress_hud_icons()
	_set_end_turn_btn_disabled(true)

	# 핸드존 구분선 — gradient rule + ✦ 다이아몬드
	var hand_grad := Gradient.new()
	hand_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	hand_grad.colors = PackedColorArray([
		Color.TRANSPARENT,
		Color(SacredPalette.BRASS_500.r, SacredPalette.BRASS_500.g, SacredPalette.BRASS_500.b, 0.45),
		Color.TRANSPARENT])
	var hand_grad_tex := GradientTexture1D.new()
	hand_grad_tex.gradient = hand_grad
	var hand_rule := TextureRect.new()
	hand_rule.texture = hand_grad_tex
	hand_rule.position = Vector2(60, BOTTOM_Y - 10)
	hand_rule.size = Vector2(WINDOW_W - 320, 2)
	hand_rule.stretch_mode = TextureRect.STRETCH_SCALE
	hand_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_rule)

	var hand_diamond := Label.new()
	hand_diamond.text = "✦"
	hand_diamond.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	hand_diamond.add_theme_font_size_override("font_size", 10)  # 장식 글리프 — 글자 크기 하한 예외
	hand_diamond.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hand_diamond.position = Vector2(0, BOTTOM_Y - 17)
	hand_diamond.size = Vector2(WINDOW_W, 12)
	hand_diamond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_diamond)

	# HUD 바 — 시너지 + 릴릭 아이콘, 메시지 레이블 아래
	_relic_container = FlowContainer.new()
	_relic_container.position = Vector2(20, 70)
	_relic_container.size = Vector2(WINDOW_W / 3.0 - 20.0, 144)  # 좌측 1/3, 높이 2배 (relic 많을 때 wrap 공간)
	_relic_container.add_theme_constant_override("h_separation", 6)
	_relic_container.add_theme_constant_override("v_separation", 4)
	_relic_container.mouse_filter = Control.MOUSE_FILTER_PASS  # 자체는 통과, 자식 (relic icon) 만 hover (사이드바 sig_icon 차단 방지)
	add_child(_relic_container)
	_synergy_box = _relic_container
	_refresh_hud()

	_build_turn_queue_widget()

	_active_powers_box = VBoxContainer.new()
	_active_powers_box.position = Vector2(16, 858)
	_active_powers_box.custom_minimum_size = Vector2(200, 0)
	_active_powers_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_active_powers_box)

	# 영웅 슬롯 3개 고정 (초기 숨김)
	for i in range(3):
		_hero_nodes.append(_make_hero_slot(i))
	# 적 슬롯은 _setup_enemies()에서 동적 생성

	# 모든 UI Control 의 z_index = 1000 — fg/캐릭터(z_index 0~1080) 보다 항상 위
	# 카드(z 1000+), 호버 카드(1200), 디버그 overlay(5000) 와 호환
	_apply_ui_z_index_recursive(self, 1500)

	# UI 노드들을 CanvasLayer 로 reparent — 카메라 zoom 영향 제거
	# (영웅/적 패널은 캐릭터 따라가야 해서 self 자식 유지)
	if _ui_layer:
		for n in [banner, _end_turn_btn, deck_btn, hand_rule, hand_diamond,
				_relic_container, _active_powers_box, _turn_queue_box, _energy_hbox, _card_readout]:
			if n != null and is_instance_valid(n):
				n.reparent(_ui_layer)

# battle_scene 의 직접 자식 Control z_index set (재귀 X — 캐릭터 안 Body 영향 회피).
# 캐릭터 UI(panel/hp/intent/btn/status) 는 별도로 800 (VFX 900 보다 뒤).
# 화면 UI(end_turn/덱보기/렐릭/배너 등) 는 z (default 1000) — VFX 위.
func _apply_ui_z_index_recursive(_node: Node, z: int) -> void:
	for child in get_children():
		if child is Sprite2D or child is ParallaxBackground or child is CanvasLayer:
			continue
		if child is Control:
			child.z_index = z
	# 캐릭터 UI 차등 z — panel(배경) < hp_bar < 라벨(hp/block/intent/name/status)
	# fg(0~1080)·VFX(1150)·화면 픽셀화(1199) 위. 라벨이 hp_bar 자식 bloom 위로 올라오게.
	for entry in _hero_nodes:
		_set_char_entry_z(entry)
	for entry in _enemy_nodes:
		_set_char_entry_z(entry)

func _set_char_entry_z(entry: Dictionary) -> void:
	const Z_PANEL := 1200   # 배경 panel + bracket
	const Z_BAR := 1210     # hp_bar wrapper + bg/fill/bloom/ghost (z_as_relative)
	const Z_LBL := 1220     # 일반 라벨 — bar 위
	const Z_INTENT := 1230  # intent_lbl — btn(1220) 보다 위 (base 시 tooltip hover)
	if entry.has("panel") and is_instance_valid(entry["panel"]):
		entry["panel"].z_index = Z_PANEL
	if entry.has("hp_bar") and is_instance_valid(entry["hp_bar"]):
		entry["hp_bar"].z_index = Z_BAR
	for k in ["name_lbl", "hp_lbl", "block_lbl", "btn", "status_box"]:
		if entry.has(k) and is_instance_valid(entry[k]):
			entry[k].z_index = Z_LBL
	if entry.has("intent_lbl") and is_instance_valid(entry["intent_lbl"]):
		entry["intent_lbl"].z_index = Z_INTENT
	if entry.has("intent_box") and is_instance_valid(entry["intent_box"]):
		entry["intent_box"].z_index = Z_INTENT

func _hero_slot_pos(index: int) -> Vector2:
	return (get_node("HeroSlot%d" % (index + 1)) as Marker2D).position

func _summon_area_pos(index: int) -> Vector2:
	return (get_node("SummonArea%d" % (index + 1)) as Marker2D).position

# 칸 모서리 표시. 카드로 겨누면 깜빡인다 (_start_target_bloom). 픽셀 캐릭터는 몸 크기에 맞추고 겨눌 때만 보인다.
func _add_slot_brackets(panel: ColorRect) -> void:
	var host := Control.new()
	host.size = panel.size
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(host)
	SacredTheme.add_corner_brackets(host, SacredPalette.BRASS_500, 16, 2, 1)
	panel.set_meta("brackets", host)

func _make_hero_slot(index: int) -> Dictionary:
	var pos := _hero_slot_pos(index)
	var panel := ColorRect.new()
	panel.color = Color(0, 0, 0, 0)
	panel.position = pos
	panel.size = Vector2(SLOT_W, SLOT_H)
	panel.visible = false
	add_child(panel)
	# 패널 전체(240×280) L자 코너 브래킷 — 기존 영역 마커 복원
	_add_slot_brackets(panel)
	# Museum Mat 프레임 — 안쪽 art 영역 = 실제 스프라이트 영역(115.2×192) 정합
	# 매트 4px 추가하여 외곽, 스프라이트 중심(y+174) 기준 세로 중앙·패널 가로 중앙
	var _mat: int = MuseumMatFrame.MAT_INSET
	var _fw: float = SPRITE_AREA_W + _mat * 2
	var _fh: float = SPRITE_AREA_H + _mat * 2
	var _fx: float = (SLOT_W - _fw) / 2.0
	var _fy: float = 174.0 - _fh / 2.0
	var frame := SacredTheme.add_museum_mat_frame(panel, Rect2(_fx, _fy, _fw, _fh))

	var bar_w: float = 211.0
	var _bar_h: float = 12.0
	var bar_x: float = pos.x + (SLOT_W - bar_w) / 2.0

	var name_lbl := _make_label(Vector2(bar_x, pos.y + 4), Vector2(bar_w, 22), 16)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.theme_type_variation = "AccentLabel"
	_outline_hud_label(name_lbl, SacredPalette.BRASS_400)
	name_lbl.z_index = 1
	name_lbl.visible = false

	var hp_bar := _make_hp_bar(Vector2(bar_x, pos.y + 26), bar_w)
	hp_bar.z_index = 1
	hp_bar.visible = false

	var hp_lbl := _make_label(Vector2(bar_x, pos.y + 23), Vector2(bar_w, 24), SacredTheme.FS_SMALL)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_lbl.theme_type_variation = "EyebrowLabel"
	_outline_hud_label(hp_lbl, SacredPalette.BONE_100)
	hp_lbl.z_index = 1
	hp_lbl.visible = false

	var block_lbl := _make_label(Vector2(bar_x, pos.y + 23), Vector2(bar_w, 24), SacredTheme.FS_SMALL)
	block_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	block_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	block_lbl.theme_type_variation = "EyebrowLabel"
	block_lbl.modulate = Color(0.5, 0.8, 1.0)
	_outline_hud_label(block_lbl, Color.WHITE)
	block_lbl.z_index = 2
	block_lbl.visible = false
	for l: Label in [name_lbl, hp_lbl, block_lbl]:
		BattleDots.attach_text(l)
	hp_lbl.set_meta("dot_beside", block_lbl)  # 방어 숫자 자리를 비켜 HP 를 쓴다

	var status_box := HBoxContainer.new()
	# HP 바 아래 — 기존 42 (너무 가까움) 와 56 (너무 멈) 의 중간
	status_box.position = Vector2(bar_x, pos.y + 49)
	status_box.size = Vector2(bar_w, 18)
	status_box.z_index = 1
	status_box.visible = false
	add_child(status_box)

	return { "panel": panel, "frame": frame, "name_lbl": name_lbl, "hp_bar": hp_bar,
			 "hp_lbl": hp_lbl, "block_lbl": block_lbl,
			 "hero_id": "", "status_box": status_box }

func _enemy_slot_pos(index: int, _total: int = 0) -> Vector2:
	return (get_node("EnemySlot%d" % (index + 1)) as Marker2D).position

func _make_enemy_slot(index: int, total: int) -> Dictionary:
	var pos: Vector2 = _enemy_slot_pos(index, total)
	var enemy_res: Resource = BattleManager.get_enemy(index)
	var is_boss: bool = enemy_res != null and enemy_res.grade == EnemyResource.Grade.BOSS

	var panel := ColorRect.new()
	panel.color = Color(0, 0, 0, 0)
	panel.position = pos
	panel.size = Vector2(SLOT_W, SLOT_H)
	panel.visible = false
	add_child(panel)
	# 패널 전체(240×280) L자 코너 브래킷 — 기존 영역 마커 복원
	_add_slot_brackets(panel)
	# Museum Mat 프레임 — 안쪽 art 영역 = 실제 스프라이트 영역(115.2×192) 정합
	# 매트 4px 추가하여 외곽, 스프라이트 중심(y+174) 기준 세로 중앙·패널 가로 중앙
	var _mat: int = MuseumMatFrame.MAT_INSET
	var _fw: float = SPRITE_AREA_W + _mat * 2
	var _fh: float = SPRITE_AREA_H + _mat * 2
	var _fx: float = (SLOT_W - _fw) / 2.0
	var _fy: float = 174.0 - _fh / 2.0
	var frame := SacredTheme.add_museum_mat_frame(panel, Rect2(_fx, _fy, _fw, _fh))

	var bar_w: float = 211.0
	var bar_x: float = pos.x + (SLOT_W - bar_w) / 2.0

	var intent_lbl := _make_label(Vector2(pos.x, pos.y - 4), Vector2(SLOT_W, 22), 18)
	intent_lbl.theme_type_variation = "EyebrowLabel"
	intent_lbl.modulate = Color(1.0, 0.8, 0.2)
	intent_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intent_lbl.z_index = 1
	intent_lbl.mouse_filter = Control.MOUSE_FILTER_STOP  # tooltip hover

	# 인텐트 아이콘 칩 행 (이모지 텍스트 대체). intent_lbl 과 같은 자리 — 상황에 따라 하나만 visible.
	# 32px 칩이 이름(pos.y+24)을 가리지 않도록 이름 바로 위에서 끝낸다.
	var intent_box := HBoxContainer.new()
	intent_box.position = Vector2(pos.x, pos.y - 9)
	intent_box.size = Vector2(SLOT_W, 32)
	intent_box.custom_minimum_size = Vector2(SLOT_W, 32)
	intent_box.alignment = BoxContainer.ALIGNMENT_CENTER
	intent_box.add_theme_constant_override("separation", 6)
	intent_box.z_index = 1
	intent_box.mouse_filter = Control.MOUSE_FILTER_PASS
	intent_box.visible = false
	add_child(intent_box)

	var btn := Button.new()
	btn.flat = true
	btn.position = pos
	btn.size = Vector2(SLOT_W, SLOT_H)
	btn.text = ""
	btn.visible = false
	btn.set_meta("no_ui_sound", true)
	var captured_index := index
	btn.pressed.connect(func(): _on_enemy_pressed(captured_index))
	add_child(btn)

	var name_lbl := _make_label(Vector2(bar_x, pos.y + 24), Vector2(bar_w, 18), SacredTheme.FS_SMALL)  # 높아진 HP 바(18px)와 겹치지 않게
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.theme_type_variation = "AccentLabel"
	_outline_hud_label(name_lbl, SacredPalette.BRASS_400)
	name_lbl.z_index = 1

	var hp_bar := _make_hp_bar(Vector2(bar_x, pos.y + 46), bar_w, is_boss)
	hp_bar.z_index = 1

	var hp_lbl := _make_label(Vector2(bar_x, pos.y + 43), Vector2(bar_w, 24), SacredTheme.FS_SMALL)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_lbl.theme_type_variation = "EyebrowLabel"
	_outline_hud_label(hp_lbl, SacredPalette.BONE_100)
	hp_lbl.z_index = 1

	var block_lbl := _make_label(Vector2(bar_x, pos.y + 43), Vector2(bar_w, 24), SacredTheme.FS_SMALL)
	block_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	block_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	block_lbl.theme_type_variation = "EyebrowLabel"
	block_lbl.modulate = Color(0.5, 0.8, 1.0)
	_outline_hud_label(block_lbl, Color.WHITE)
	block_lbl.z_index = 2
	for l: Label in [intent_lbl, name_lbl, hp_lbl, block_lbl]:
		BattleDots.attach_text(l)
	intent_lbl.set_meta("dot_color", Color.WHITE)  # 색은 modulate 가 정한다
	hp_lbl.set_meta("dot_beside", block_lbl)  # 방어 숫자 자리를 비켜 HP 를 쓴다

	var status_box := HBoxContainer.new()
	var status_y: float = pos.y + (74.0 if is_boss else 66.0)
	status_box.position = Vector2(bar_x, status_y)
	status_box.size = Vector2(bar_w, 18)
	status_box.z_index = 1
	add_child(status_box)

	var base_positions := {
		"panel":      panel.position,  # sidebar 계산 기준점 (panel 자체는 이동 X)
		"name_lbl":   name_lbl.position,
		"hp_bar":     hp_bar.position,
		"hp_lbl":     hp_lbl.position,
		"block_lbl":  block_lbl.position,
		"intent_lbl": intent_lbl.position,
		"intent_box": intent_box.position,
		"status_box": status_box.position,
	}
	return { "panel": panel, "frame": frame, "intent_lbl": intent_lbl, "intent_box": intent_box, "btn": btn,
			 "name_lbl": name_lbl, "hp_bar": hp_bar, "hp_lbl": hp_lbl,
			 "block_lbl": block_lbl, "status_box": status_box,
			 "base_positions": base_positions, "sig_icon": null }

# 에너지·덱·턴 종료 아이콘. 픽셀 그림은 스스로 금색이라 색을 입히지 않는다.
func _dress_hud_icons() -> void:
	_energy_icon.texture = IconUtils.get_energy_icon()
	_energy_icon.texture_filter = IconUtils.icon_filter(_energy_icon.texture)
	IconUtils.fit_icon(_energy_icon, 29.0)
	_energy_icon.modulate = Color.WHITE if IconUtils.is_pixel_icon(_energy_icon.texture) else SacredPalette.BRASS_300
	IconUtils.dress_button(_deck_btn, "icons/deck-fan")
	IconUtils.dress_button(_end_turn_btn, "icons/end-turn-skip")

func _refresh_hud() -> void:
	if _relic_container == null:
		return
	for child in _relic_container.get_children():
		child.queue_free()
	var pixel_slot: float = IconUtils.hud_slot(BattleManager.get_active_synergies().size() + GameManager.relics.size(), 22)  # 11개씩 두 줄
	for s in BattleManager.get_active_synergies():
		var tip: String = "%s\n%s" % [tr(s["name_key"]), _trf(s["desc_key"], _battle_sig_desc_args(s["desc_key"]))]
		var tex: Texture2D = IconUtils.get_synergy_icon(s["name_key"])
		if tex != null:
			var rect := TextureRect.new()
			rect.texture = tex
			IconUtils.fit_icon(rect, 28.0, pixel_slot)
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rect.mouse_filter = Control.MOUSE_FILTER_STOP
			_relic_container.add_child(rect)
			SacredTheme.attach_tooltip(rect, tip)
		else:
			var lbl := Label.new()
			lbl.text = "[%s]" % tr(s["name_key"])
			lbl.mouse_filter = Control.MOUSE_FILTER_STOP
			lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
			lbl.modulate = Color(1.0, 0.0, 1.0)
			_relic_container.add_child(lbl)
			SacredTheme.attach_tooltip(lbl, tip)
	if not GameManager or not GameManager.is_inside_tree():
		return
	for relic in GameManager.relics:
		var tip: String = "%s\n%s" % [tr(relic.relic_name), relic.format_description(tr(relic.display_description_key()))]
		var _lk: String = relic.lore_key()
		if _lk != "":
			var _lt: String = tr(_lk)
			if _lt != "" and _lt != _lk:
				tip += "\n\n「%s」" % _lt
		var tex: Texture2D = IconUtils.get_relic_icon(relic.relic_name)
		if tex != null:
			var rect := TextureRect.new()
			rect.texture = tex
			IconUtils.fit_icon(rect, 28.0, pixel_slot)
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rect.mouse_filter = Control.MOUSE_FILTER_STOP
			_relic_container.add_child(rect)
			SacredTheme.attach_tooltip(rect, tip)
		else:
			var lbl := Label.new()
			lbl.text = "[%s]" % tr(relic.relic_name)
			lbl.mouse_filter = Control.MOUSE_FILTER_STOP
			lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
			lbl.modulate = Color(1.0, 0.85, 0.3)
			_relic_container.add_child(lbl)
			SacredTheme.attach_tooltip(lbl, tip)

func _refresh_relics() -> void:
	_refresh_hud()

# 영웅/적 이름·HP·방어 숫자 — 붉은 HP 바와 밝은 배경 위에서도 읽히도록 어두운 외곽선.
func _outline_hud_label(lbl: Label, color: Color) -> void:
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 0.95))
	lbl.add_theme_constant_override("outline_size", 5)

func _make_label(pos: Vector2, sz: Vector2, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.position = pos
	lbl.size = sz
	lbl.add_theme_font_size_override("font_size", font_size)
	add_child(lbl)
	return lbl

func _get_gradient_tex(state: String) -> GradientTexture1D:
	if _grad_cache.has(state):
		return _grad_cache[state]
	# Gradient.new()는 기본 2점(0=검정, 1=흰색) — 두 점 모두 덮어써야 흰색 방지
	var g := Gradient.new()
	match state:
		"std_normal":
			g.set_color(0, SacredPalette.BLOOD_700); g.set_offset(0, 0.0)
			g.set_color(1, SacredPalette.BLOOD_400); g.set_offset(1, 1.0)
			g.add_point(0.6, SacredPalette.BLOOD_500)
		"std_low":
			g.set_color(0, SacredPalette.BLOOD_600); g.set_offset(0, 0.0)
			g.set_color(1, SacredPalette.BLOOD_400); g.set_offset(1, 1.0)
		"std_crit":
			g.set_color(0, SacredPalette.BLOOD_500); g.set_offset(0, 0.0)
			g.set_color(1, SacredPalette.BLOOD_300); g.set_offset(1, 1.0)
		"boss":
			g.set_color(0, SacredPalette.BLOOD_700); g.set_offset(0, 0.0)
			g.set_color(1, SacredPalette.BRASS_500); g.set_offset(1, 1.0)
			g.add_point(0.5, SacredPalette.BLOOD_500)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	_grad_cache[state] = tex
	return tex

func _get_highlight_tex() -> GradientTexture2D:
	if _grad_cache.has("highlight"):
		return _grad_cache["highlight"]
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.92, 0.82, 0.20))
	g.set_color(1, Color(1.0, 0.92, 0.82, 0.0))
	g.set_offset(0, 0.0)
	g.set_offset(1, 1.0)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 0.5)
	tex.width = 4
	tex.height = 32
	_grad_cache["highlight"] = tex
	return tex

func _get_shield_tex() -> ImageTexture:
	if _grad_cache.has("shield"):
		return _grad_cache["shield"]
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	var c1: Color = SacredPalette.BONE_300
	var c2: Color = SacredPalette.BONE_400
	for y in range(12):
		for x in range(12):
			var d: int = (x + y) % 6
			img.set_pixel(x, y, c1 if d < 3 else c2)
	var tex := ImageTexture.create_from_image(img)
	_grad_cache["shield"] = tex
	return tex

func _get_bloom_shader() -> Shader:
	if _grad_cache.has("bloom_shader"):
		return _grad_cache["bloom_shader"]
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float intensity : hint_range(0.0, 1.5) = 0.4;\nuniform vec4 glow_color : source_color = vec4(0.85, 0.16, 0.19, 1.0);\nuniform vec2 inner = vec2(0.18, 0.45);\nvoid fragment() {\n\tvec2 d = abs(UV - vec2(0.5)) - (vec2(0.5) - inner);\n\tfloat outside = step(0.0, max(d.x, d.y));\n\tvec2 dn = max(d, vec2(0.0)) / inner;\n\tfloat t = length(dn);\n\tfloat alpha = smoothstep(1.0, 0.0, t) * intensity * outside;\n\tCOLOR = vec4(glow_color.rgb, alpha);\n}\n"
	_grad_cache["bloom_shader"] = sh
	return sh

func _make_hp_bar(pos: Vector2, width: float, is_boss: bool = false) -> Control:
	# HP 숫자(FS_SMALL + 외곽선)가 바 안에 들어가는 높이 — 숫자가 테두리에 걸리지 않게.
	var height: float = 18.0
	var P := SacredPalette

	var wrapper := Control.new()
	wrapper.position = pos
	wrapper.size = Vector2(width, height)
	wrapper.clip_contents = false

	var bg := ColorRect.new()
	bg.size = Vector2(width, height)
	bg.color = P.INK_1000
	wrapper.add_child(bg)

	# Fill (베이스 그라데이션)
	var fill := TextureRect.new()
	fill.name = "Fill"
	fill.texture = _get_gradient_tex("boss" if is_boss else "std_normal")
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_SCALE
	fill.size = Vector2(width, height)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(fill)

	# Bloom (Fill 자식 — fill width 따라 수축, 8px halo, show_behind_parent로 fill이 no-glow 영역 덮음)
	var bloom := ColorRect.new()
	bloom.name = "Bloom"
	bloom.color = Color.WHITE
	bloom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bloom.offset_left = -8.0
	bloom.offset_top = -8.0
	bloom.offset_right = 8.0
	bloom.offset_bottom = 8.0
	bloom.show_behind_parent = true
	bloom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bloom_mat := ShaderMaterial.new()
	bloom_mat.shader = _get_bloom_shader()
	bloom_mat.set_shader_parameter("intensity", 0.35)
	bloom_mat.set_shader_parameter("glow_color", Color(P.BLOOD_400.r, P.BLOOD_400.g, P.BLOOD_400.b, 1.0))
	bloom_mat.set_shader_parameter("inner", Vector2(8.0 / (width + 16.0), 8.0 / (height + 16.0)))
	bloom.material = bloom_mat
	fill.add_child(bloom)

	# Highlight (Fill 위쪽 절반 — Fill 자식이라 Fill width 따라감)
	var highlight := TextureRect.new()
	highlight.name = "Highlight"
	highlight.texture = _get_highlight_tex()
	highlight.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	highlight.stretch_mode = TextureRect.STRETCH_SCALE
	highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_child(highlight)

	# Ghost (최근 데미지 트레일)
	var ghost := ColorRect.new()
	ghost.name = "Ghost"
	ghost.color = Color(P.BLOOD_300.r, P.BLOOD_300.g, P.BLOOD_300.b, 0.35)
	ghost.position = Vector2(0, 0)
	ghost.size = Vector2(0, height)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(ghost)

	# Shield (체력 오른쪽에 붙는 본 색 줄무늬 오버레이)
	var shield := TextureRect.new()
	shield.name = "Shield"
	shield.texture = _get_shield_tex()
	shield.stretch_mode = TextureRect.STRETCH_TILE
	shield.position = Vector2(0, 0)
	shield.size = Vector2(0, height)
	shield.visible = false
	shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(shield)

	# 노치
	var notch_percents: Array = [16.66, 33.33, 50.0, 66.66, 83.33] if not is_boss else [25.0, 50.0, 75.0]
	var notch_color: Color = Color(0.91, 0.78, 0.47, 0.4) if is_boss else Color(0, 0, 0, 0.6)
	for pct in notch_percents:
		var n := ColorRect.new()
		n.position = Vector2(width * pct / 100.0, 0)
		n.size = Vector2(1, height)
		n.color = notch_color
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrapper.add_child(n)

	# 테두리
	var border := Panel.new()
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 바 내부(채움·노치) 위, HP 라벨(Z_LBL = Z_BAR + 10) 아래.
	border.z_index = 5
	var bstyle := StyleBoxFlat.new()
	bstyle.bg_color = Color(0, 0, 0, 0)
	bstyle.border_color = P.BRASS_500 if is_boss else P.BRASS_700
	bstyle.set_border_width_all(1)
	border.add_theme_stylebox_override("panel", bstyle)
	wrapper.add_child(border)
	BattleDots.attach_bar(wrapper, is_boss, notch_percents)

	add_child(wrapper)
	return wrapper

func _apply_hp_state(bar: Control, fill: TextureRect, ratio: float, is_boss: bool) -> void:
	if bar.has_meta("pulse_tween"):
		var old: Tween = bar.get_meta("pulse_tween")
		if is_instance_valid(old):
			old.kill()
		bar.remove_meta("pulse_tween")
	fill.modulate = Color.WHITE

	var bloom: ColorRect = fill.get_node("Bloom") as ColorRect
	var bloom_mat := bloom.material as ShaderMaterial

	# 사망(HP 0) 시 bloom 완전히 끔
	if ratio <= 0.0:
		bloom_mat.set_shader_parameter("intensity", 0.0)
		return

	# fill width 변화에 맞춰 inner 동기화 (split 방지)
	var fw: float = max(fill.size.x, 0.001)
	var fh: float = max(fill.size.y, 0.001)
	bloom_mat.set_shader_parameter("inner", Vector2(8.0 / (fw + 16.0), 8.0 / (fh + 16.0)))

	var P := SacredPalette
	var glow_col: Color = P.BLOOD_400

	# 상태별 그라데이션·글로우 색상
	if is_boss:
		fill.texture = _get_gradient_tex("boss")
	elif ratio > 0.40:
		fill.texture = _get_gradient_tex("std_normal")
	elif ratio > 0.15:
		fill.texture = _get_gradient_tex("std_low")
		glow_col = P.BLOOD_400
	else:
		fill.texture = _get_gradient_tex("std_crit")
		glow_col = P.BLOOD_300

	bloom_mat.set_shader_parameter("glow_color", Color(glow_col.r, glow_col.g, glow_col.b, 1.0))

	# 펄스 — bloom intensity만 (fill alpha 건드리면 하위 레이어 가로줄이 비침)
	var dur: float = 0.0
	var lo_intensity: float = 0.0
	var hi_intensity: float = 0.0
	if ratio <= 0.15:
		dur = 0.9
		lo_intensity = 0.35
		hi_intensity = 1.2
	elif ratio <= 0.40:
		dur = 1.6
		lo_intensity = 0.30
		hi_intensity = 0.85
	else:
		# 정상 HP — 블룸 완전히 끔 (임계치 미만에서만 브리딩)
		bloom_mat.set_shader_parameter("intensity", 0.0)
		return

	bloom_mat.set_shader_parameter("intensity", lo_intensity)
	var tw := create_tween().set_loops()
	tw.tween_method(func(v: float): bloom_mat.set_shader_parameter("intensity", v), lo_intensity, hi_intensity, dur * 0.5).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(v: float): bloom_mat.set_shader_parameter("intensity", v), hi_intensity, lo_intensity, dur * 0.5).set_ease(Tween.EASE_IN_OUT)
	bar.set_meta("pulse_tween", tw)

func _apply_hp_change(bar: Control, new_ratio: float) -> void:
	var ghost: ColorRect = bar.get_node("Ghost") as ColorRect
	var bw: float = bar.size.x
	var prev: float = bar.get_meta("prev_ratio", new_ratio)
	bar.set_meta("prev_ratio", new_ratio)

	if bar.has_meta("ghost_tween"):
		var old: Tween = bar.get_meta("ghost_tween")
		if is_instance_valid(old):
			old.kill()
		bar.remove_meta("ghost_tween")

	# 회복·동일 → ghost 즉시 숨김
	if new_ratio >= prev - 0.0005:
		ghost.size.x = 0.0
		return

	ghost.position.x = bw * new_ratio
	ghost.size.x = bw * (prev - new_ratio)
	ghost.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.24)
	tw.tween_property(ghost, "size:x", 0.0, 0.88).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	bar.set_meta("ghost_tween", tw)

func _apply_shield(bar: Control, hp_ratio: float, block: int, max_hp: int) -> void:
	var shield: TextureRect = bar.get_node("Shield") as TextureRect
	if block <= 0 or max_hp <= 0:
		shield.visible = false
		return
	var s_ratio: float = clamp(float(block) / float(max_hp), 0.0, 1.0)
	if s_ratio <= 0.001:
		shield.visible = false
		return
	shield.visible = true
	var bw: float = bar.size.x
	var available: float = 1.0 - hp_ratio
	if s_ratio <= available:
		# 빈 공간 안에 들어옴 — fill 끝에서 오른쪽으로
		shield.position.x = bw * hp_ratio
	else:
		# 넘침 — 바 오른쪽 끝에 달라붙어 fill 위로 침범
		shield.position.x = bw * (1.0 - s_ratio)
	shield.size.x = bw * s_ratio

# ─────────────────────────────────────────────
# 시그널 연결 (스텁 — Task 3~5에서 채움)
# ─────────────────────────────────────────────

func _connect_signals() -> void:
	DeckManager.hand_changed.connect(_refresh_hand)
	DeckManager.energy_changed.connect(_on_energy_changed)
	DeckManager.card_played.connect(_on_card_played)
	BattleManager.player_turn_started.connect(_on_player_turn_started)
	BattleManager.enemy_turn_started.connect(_on_enemy_turn_started)
	# Turn queue UI 갱신 — 차례 전환·큐 변경 시점 (사망/소환/부활 포함)
	BattleManager.turn_queue_changed.connect(_on_turn_queue_changed)
	# VFX 노드 종료 추적 — 임팩트 시점이 아니라 노드가 완전히 free 되는 시점 기준
	self.child_entered_tree.connect(_on_child_entered_vfx_track)
	self.child_exiting_tree.connect(_on_child_exited_vfx_track)
	# 영웅 줌인 옵션 변경 — 즉시 카메라 상태 반영
	GameSettings.hero_zoom_enabled_changed.connect(_on_hero_zoom_setting_changed)
	BattleManager.turn_ended.connect(func(_aid: String): _refresh_turn_queue_widget())
	BattleManager.enemy_died.connect(func(_idx: int): _refresh_turn_queue_widget())
	BattleManager.enemy_spawned.connect(func(_idx: int): _refresh_turn_queue_widget())
	BattleManager.hero_damaged.connect(_on_hero_damaged)
	BattleManager.hero_block_gained.connect(_on_hero_block_gained)
	BattleManager.hero_block_vfx.connect(_on_hero_block_vfx)
	BattleManager.synergy_effect_vfx.connect(_on_synergy_effect_vfx)
	BattleManager.synergy_counter_vfx.connect(_on_synergy_counter_vfx)
	BattleManager.synergy_ally_vfx.connect(_on_synergy_ally_vfx)
	BattleManager.synergy_drain_vfx.connect(_on_synergy_drain_vfx)
	BattleManager.enemy_damaged.connect(_on_enemy_damaged)
	_soldiers = SoldierSquad.new()
	add_child(_soldiers)
	_soldiers.setup(self)
	BattleManager.token_squad_called.connect(_on_token_squad_called)
	BattleManager.token_attack_fired.connect(_on_token_attack_fired)
	TeamManager.hero_healed.connect(_on_hero_healed)
	BattleManager.enemy_died.connect(_on_enemy_died)
	BattleManager.battle_won.connect(_on_battle_won)
	BattleManager.battle_lost.connect(_on_battle_lost)
	TeamManager.hero_died.connect(_on_hero_died)
	TeamManager.hero_revived.connect(_on_hero_revived)
	BattleManager.status_applied.connect(_on_status_applied)
	BattleManager.card_grew.connect(_on_card_grew)
	BattleManager.morale_changed.connect(_on_morale_changed)
	BattleManager.active_powers_changed.connect(_on_active_powers_changed)
	BattleManager.enemy_counter_changed.connect(_on_enemy_counter_changed)
	BattleManager.mech_changed.connect(_on_mech_changed)
	BattleManager.mech_toast.connect(_on_mech_toast)
	BattleManager.card_pick_requested.connect(_on_card_pick_requested)
	BattleManager.boss_phase_changed.connect(_on_boss_phase_changed)
	BattleManager.enemy_spawned.connect(_on_enemy_spawned)
	# VFX 차지 시작 — 적 인텐트/영웅 카드 출처 모두 임팩트 시점에 데미지·SFX 동기
	BattleManager.intent_vfx_charge_start.connect(_on_intent_vfx_start)
	BattleManager.passive_buff_applied.connect(_on_passive_buff_applied)
	BattleManager.hero_turn_skipped.connect(_on_hero_turn_skipped)
	BattleManager.card_vfx_charge_start.connect(_on_card_vfx_start)
	BattleManager.poison_tick_applied.connect(_on_poison_tick)
	BattleManager.signature_fired.connect(_on_signature_fired)
	BattleManager.counter_triggered.connect(_on_counter_triggered)
	BattleManager.cards_exhausted_by_enemy.connect(_on_cards_exhausted_by_enemy)
	BattleManager.pending_damage_changed.connect(_on_pending_damage_changed)

var _bgm_boss_id: String = ""

func _play_battle_bgm() -> void:
	var enemies := GameManager.pending_enemies
	var first = enemies[0] if not enemies.is_empty() else null
	var EnemyRes = load("res://resources/enemy_resource.gd")
	if first != null and first.grade == EnemyRes.Grade.BOSS:
		_bgm_boss_id = first.enemy_name.split(".")[-1]
		AudioManager.play_bgm_dynamic("boss", _bgm_boss_id, 0)
	else:
		# F6 단독 실행 폴백 — GameManager 미초기화 시 act_mythologies 비어있음
		var act_idx: int = GameManager.current_act - 1
		if act_idx < 0 or act_idx >= GameManager.act_mythologies.size():
			return
		var myth: String = GameManager.act_mythologies[act_idx]
		AudioManager.play_bgm_dynamic("battle", myth)

func _on_boss_phase_changed(enemy_index: int, new_phase: int) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_char_nodes.size():
		return
	var node: Node2D = _enemy_char_nodes[enemy_index]
	if node == null or not is_instance_valid(node):
		return
	var enemy_res = BattleManager._enemies[enemy_index] if enemy_index < BattleManager._enemies.size() else null
	var is_boss: bool = enemy_res != null and enemy_res.grade == EnemyResource.Grade.BOSS
	if is_boss:
		# 보스 — BGM 전환 + cinematic 시각/SFX
		if new_phase >= 1 and not _bgm_boss_id.is_empty():
			AudioManager.play_bgm_dynamic("boss", _bgm_boss_id, new_phase)
		_spawn_boss_phase_change(node.global_position, _foot_pos(node), new_phase + 1)
	else:
		# 일반 몬스터 — 가벼운 시각 + 전용 SFX (광폭화/desperation 시점)
		_spawn_monster_phase_change(node.global_position, _foot_pos(node), new_phase + 1)
	# 페이즈별 sprite 교체 — _p{N}.png 있는 enemy 만 효과. 없으면 swap_to_phase 가 자체 무시.
	if node.has_method("swap_to_phase"):
		node.swap_to_phase(new_phase)
		_fit_slot_to_art(_enemy_nodes[enemy_index], node)

# 신화 시그니처 발동 시 화면 중앙에 짧은 토스트 표시 (~1.5초 페이드)
# Throttle: 같은 시그니처는 1턴에 1회만 (다중 적 동시 발동 시 중복 방지)
func _on_pending_damage_changed(enemy_index: int) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_nodes.size():
		return
	if _enemy_nodes[enemy_index].is_empty():
		return
	_update_enemy_ui(enemy_index)

func _on_counter_triggered(hero_id: String, enemy_index: int, is_major: bool) -> void:
	# 영웅 → 적 카운터 발동 VFX. 일반 = counter_pending 반사, major = charge 보스 차지 무효 + stun.
	var hero_node: Node2D = _hero_char_nodes.get(hero_id)
	if hero_node == null:
		return
	if enemy_index < 0 or enemy_index >= _enemy_char_nodes.size():
		return
	var enemy_node: Node2D = _enemy_char_nodes[enemy_index]
	if enemy_node == null:
		return
	_spawn_counter(hero_node.global_position, enemy_node.global_position, is_major)

func _signature_gradient(name: String) -> Array:
	match name:
		"hubris":         return [Color(1.0, 0.42, 0.18), Color(0.77, 0.12, 0.12)]  # 붉은 분노
		"ragnarok":       return [Color(0.75, 0.38, 0.94), Color(0.42, 0.12, 0.63)] # 자주 운명
		"karma":          return [Color(1.0, 0.88, 0.3), Color(0.88, 0.58, 0.12)]   # 황금
		"kekkai":         return [Color(1.0, 0.82, 0.9), Color(1.0, 0.48, 0.69)]    # 벚꽃
		"egyptian_curse": return [Color(0.65, 0.95, 0.36), Color(0.24, 0.66, 0.24)] # 녹색 저주
		"yin_yang":       return [Color(0.92, 1.0, 1.0), Color(0.55, 0.78, 0.9)]    # 청백
		_:                return [Color(1.0, 0.9, 0.5), Color(0.85, 0.6, 0.2)]

func _on_signature_fired(enemy_index: int, signature_name: String, target_hero_id: String = "") -> void:
	if _signatures_shown_this_turn.has(signature_name):
		return
	_signatures_shown_this_turn[signature_name] = true
	# 토스트 라벨 (화면 중앙 페이드)
	var color: Color = SIGNATURE_COLORS.get(signature_name, Color(1.0, 0.85, 0.3))
	_show_center_toast(tr("battle.signature.%s.toast" % signature_name), color, IconUtils.get_signature_icon(signature_name), _signature_gradient(signature_name))
	# 적 위치에 색상 플래시 (시그니처 색상)
	_burst_signature_at_enemy(enemy_index, color)
	# 신화별 cinematic VFX spawn
	_spawn_signature_vfx(enemy_index, signature_name, target_hero_id)

# 화면 가운데 알림 한 줄 — 신화 시그니처와 몬스터 장치가 같이 쓴다. 떴다가 스스로 사라진다.
func _show_center_toast(text: String, color: Color, icon_tex: Texture2D, icon_grad: Array) -> Control:
	# 아이콘 + 텍스트 HBox (modulate 가 자식에 전파되어 색·페이드 일괄 적용)
	var toast := HBoxContainer.new()
	toast.alignment = BoxContainer.ALIGNMENT_CENTER
	toast.add_theme_constant_override("separation", 12)
	toast.modulate = Color(1, 1, 1, 0.0)  # 흰색 — fade(a)만, 색은 아이콘 그라데이션·라벨이 담당
	toast.z_index = 2000  # 시그니처 토스트 — popup 위, debug 아래
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.position = Vector2(WINDOW_W / 2.0 - 200, TOAST_Y)
	toast.size = Vector2(400, 60)
	if icon_tex != null:
		toast.add_child(_disc_icon(icon_tex, icon_grad, 46))
	var sig_lbl := Label.new()
	sig_lbl.text = text
	sig_lbl.theme_type_variation = "TitleLabel"
	sig_lbl.add_theme_font_size_override("font_size", 32)
	sig_lbl.modulate = color  # 라벨은 시그니처 단색
	sig_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sig_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(sig_lbl)
	sig_lbl.set_meta("dot_color", Color.WHITE)
	BattleDots.attach_text(sig_lbl)
	_ui_add(toast)  # 화면 가운데 알림 — 영웅 확대 때 밀리지 않게 UI 층에
	_stack_toast(toast)
	var tw := create_tween()
	tw.tween_property(toast, "modulate:a", 1.0, 0.225)
	tw.tween_interval(1.5)
	tw.tween_property(toast, "modulate:a", 0.0, 0.525)
	tw.tween_callback(toast.queue_free)
	return toast

# 가운데 알림끼리 겹치지 않게, 떠 있는 알림을 피해 가장 위의 빈자리에 놓는다. head = 알림 위로 튀어나온 그림의 높이.
func _stack_toast(toast: Control, head: float = 0.0) -> void:
	toast.size.y = maxf(toast.size.y, toast.get_combined_minimum_size().y)  # 줄이 늘어난 글은 놓기 전에 높이를 맞춘다
	var y: float = TOAST_Y
	var moved := true
	while moved:
		moved = false
		for other: Control in get_tree().get_nodes_in_group("center_toast"):
			if other.is_queued_for_deletion():
				continue
			var bottom: float = other.position.y + other.size.y
			if y - head < bottom and y + toast.size.y > other.position.y - float(other.get_meta("toast_head")):
				y = bottom + head
				moved = true
	toast.position.y = y
	toast.set_meta("toast_head", head)
	toast.add_to_group("center_toast")

# ── 몬스터 장치 표시 (형식: resources/enemies/mechanics/README.md) ──

func _on_mech_changed(target: String) -> void:
	for i in range(_enemy_nodes.size()):
		if target == "" or target == "enemy_%d" % i:
			_update_enemy_ui(i)  # 상태 줄도 함께 다시 그린다
	for hero_id: String in _hero_status_containers:
		if target == "" or target == hero_id:
			_refresh_status_icons_hero(hero_id)

func _on_mech_toast(_enemy_index: int, text_key: String, args: Array, icon: String) -> void:
	var color := Color(1.0, 0.85, 0.3)
	_show_center_toast(_trf(text_key, args), color, _mech_icon(icon), [color.lightened(0.22), color.darkened(0.45)]).add_to_group("mech_toast")

# "status:vulnerable" / "intent:warning" / "signature:hubris" / "ui:clock" → 기존 아이콘. 빈 글자면 null.
func _mech_icon(spec: String) -> Texture2D:
	var name_part := spec.get_slice(":", 1)
	match spec.get_slice(":", 0):
		"status": return IconUtils.get_status_icon(name_part)
		"intent": return IconUtils.get_intent_named(name_part)
		"signature": return IconUtils.get_signature_icon(name_part)
		"ui": return IconUtils.get_ui_icon(name_part)
	return null

# 장치 표시 한 칸 — 카드 카운터 칩과 같은 모양 (아이콘 20px + 짧은 글자 + 툴팁).
func _make_readout_chip(r: Dictionary) -> Control:
	var color: Color = r.get("color", SacredPalette.BONE_100)
	var hbox := HBoxContainer.new()
	hbox.set_meta("mech_readout", true)
	hbox.add_theme_constant_override("separation", 1)
	hbox.custom_minimum_size = Vector2(0, 20)
	hbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_STOP
	if r.get("tip_key", "") != "":
		SacredTheme.attach_tooltip(hbox, _trf(r["tip_key"], r.get("tip_args", [])))
	var tex := _mech_icon(r.get("icon", ""))
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		IconUtils.fit_icon(icon, 20.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.modulate = Color.WHITE if IconUtils.is_pixel_icon(tex) else color
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(icon)
	var text := str(r.get("text", ""))
	if text != "":
		var lbl := Label.new()
		lbl.text = text
		lbl.theme_type_variation = "EyebrowLabel"
		_outline_hud_label(lbl, color)
		lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if PixelSprite.enabled:
			# 도트 글자는 테마 글꼴보다 넓다. 그려지는 너비만큼 자리를 잡아야 다음 칩에 가려지지 않는다.
			# 배율 1 에서 첫 칸(20px)으로 그린다. 카메라가 확대하면 배율로 나눈 너비가 이보다 좁다.
			var px: int = BattleDots.TIERS[0]
			var locale := TranslationServer.get_locale()
			lbl.custom_minimum_size.x = ceilf(BattleDots.PixelUi.font(px, locale).get_string_size(
				text, HORIZONTAL_ALIGNMENT_LEFT, -1, BattleDots.PixelUi.snap_size(px, locale)).x)
		hbox.add_child(lbl)
		BattleDots.attach_text(lbl)
	return hbox

# 살아 있는 적의 회색 표시 (허물·잠듦). 값이 바뀔 때만 캐릭터에 알린다. 죽은 적은 사망 연출이 맡는다.
func _apply_mech_gray(index: int, level: float) -> void:
	var node = _enemy_char_nodes[index] if index < _enemy_char_nodes.size() else null
	if not is_instance_valid(node) or not node.has_method("set_gray_level") or not BattleManager.is_enemy_alive(index):
		return
	if is_equal_approx(float(node.get_meta("mech_gray", 0.0)), level):
		return
	node.set_meta("mech_gray", level)
	node.set_gray_level(level)

# 적 SPECIAL 인텐트가 카드를 이번 전투 동안 exhaust 시켰을 때 — 토스트 알림
func _on_cards_exhausted_by_enemy(card_names: Array) -> void:
	var msg: String = "%s\n%s" % [tr("battle.notify.cards_exhausted"), ", ".join(card_names)]
	var toast := Label.new()
	toast.text = msg
	toast.theme_type_variation = "TitleLabel"
	toast.add_theme_font_size_override("font_size", 26)
	toast.modulate = Color(1.0, 0.6, 0.4)  # 코랄 — 경고
	toast.z_index = 2000
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.position = Vector2(WINDOW_W / 2.0 - 300, TOAST_Y)
	toast.size = Vector2(600, 80)
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if PixelSprite.enabled:  # 글 속 ❌ 대신 도트 그림을 글 위에 놓는다
		toast.text = msg.trim_prefix("❌ ")
		var mark := TextureRect.new()
		mark.texture = IconUtils.get_ui_icon("svc_remove")
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		IconUtils.place_icon(mark, Rect2(toast.size.x * 0.5 - 14.0, -30.0, 28, 28), 28.0)
		toast.add_child(mark)
	BattleDots.attach_text(toast)
	_ui_add(toast)  # 화면 가운데 알림 — 영웅 확대 때 밀리지 않게 UI 층에
	_stack_toast(toast, 30.0 if PixelSprite.enabled else 0.0)
	var tw := create_tween()
	tw.tween_property(toast, "modulate:a", 1.0, 0.225)
	tw.tween_interval(3.0)
	tw.tween_property(toast, "modulate:a", 0.0, 0.6)
	tw.tween_callback(toast.queue_free)

# 적 시그니처 발동 시 시각 강조 — 사용자 피드백으로 비활성 (큰 주황/보라 사각형이 어색).
# 시그니처 토스트 라벨(_on_signature_fired)이 이미 화면 중앙에 표시되므로 추가 강조 불필요.
func _burst_signature_at_enemy(_enemy_index: int, _color: Color) -> void:
	pass

# 신화 시그니처 아이콘 — 적 panel 우측 상단. 호버 시 툴팁으로 효과 설명.
# 주의: btn 이 panel 과 같은 사이즈로 self 의 자식이라 — panel 자식 Label 은 가려짐.
# 해결: Label 을 self(battle_scene) 의 자식 + 매우 늦게 add (btn 위) + z_index 최상위.
# 규칙을 쓰지 않는 적(각 신화의 첫 조우들, signatures_enabled=false)에는 붙이지 않는다. 붙이면 없는 규칙을 설명한다.
func _attach_signature_icon(panel: ColorRect, enemy: Resource) -> Control:
	if panel == null or enemy.get("mythology") == null or enemy.get("signatures_enabled") == false:
		return null
	var info: Dictionary = SIGNATURE_INFO.get(enemy.mythology, {})
	if info.is_empty():
		return null
	var existing := get_node_or_null(NodePath("_SigIcon_%s" % str(panel.get_instance_id())))
	if existing != null:
		return existing as Control
	var sig_name: String = info.get("sig", "")
	var tex: Texture2D = IconUtils.get_signature_icon(sig_name)
	var node: Control
	if tex != null:
		node = _disc_icon(tex, _signature_gradient(sig_name), 28)
	else:
		var lbl := Label.new()
		lbl.text = info["emoji"]
		lbl.add_theme_font_size_override("font_size", 22)
		node = lbl
	node.name = "_SigIcon_%s" % str(panel.get_instance_id())
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	node.z_index = 1900
	var pp: Vector2 = panel.position
	node.position = pp + Vector2(panel.size.x - 36.0, 3.0)
	node.size = Vector2(28, 28)
	add_child(node)
	SacredTheme.attach_tooltip(node, _trf(info["desc_key"], _battle_sig_desc_args(info["desc_key"])))
	return node

# 신화 시그니처 아이콘 TextureRect (새 SVG + 그라데이션). 없으면 null. 상태창 등에서 재사용.
func _make_signature_texrect(mythology: String, sz: int) -> Control:
	var info: Dictionary = SIGNATURE_INFO.get(mythology, {})
	var sig_name: String = info.get("sig", "")
	var tex: Texture2D = IconUtils.get_signature_icon(sig_name)
	if tex == null:
		return null
	return _disc_icon(tex, _signature_gradient(sig_name), sz)

# T3-SUMMON: 런타임에 spawn된 적의 UI 패널 + 캐릭터 노드 추가
func _on_enemy_spawned(enemy_index: int) -> void:
	var enemy: Resource = BattleManager.get_enemy(enemy_index)
	if enemy == null:
		return
	var total: int = enemy_index + 1  # 신규 적 포함 총 슬롯 수
	var entry: Dictionary = _make_enemy_slot(enemy_index, total)
	_enemy_nodes.append(entry)
	_enemy_char_nodes.append(null)
	_enemy_status_containers.append(entry["status_box"])
	entry["panel"].visible = true
	entry["btn"].visible = true
	entry["btn"].disabled = false
	entry["name_lbl"].text = tr(enemy.get("enemy_name")) if enemy.get("enemy_name") != null else tr("battle.enemy_name_fallback")
	# layout_mode=0 에서 add_child 후 size 가 minimum_size 로 덮어써질 수 있어 target_w 명시 (bar_w=211)
	LabelUtils.fit_text(entry["name_lbl"], SacredTheme.FS_TEXT, SacredTheme.FS_SMALL, 211.0)
	var sig_node_spawn: Control = _attach_signature_icon(entry["panel"], enemy)
	entry["sig_icon"] = sig_node_spawn
	if sig_node_spawn != null:
		entry["base_positions"]["sig_icon"] = sig_node_spawn.position
		entry["name_lbl"].set_meta("dot_avoid", sig_node_spawn)
	var slot_pos: Vector2 = _enemy_slot_pos(enemy_index, total)
	if enemy.character_scene != null:
		var char_node = enemy.character_scene.instantiate()
		char_node.position = Vector2(slot_pos.x + SLOT_W / 2.0, slot_pos.y + 174)
		char_node.scale = Vector2(-1.44, 2.4)
		char_node.z_index = int(slot_pos.y + SLOT_H)
		# 발 그림자 — char_node 메타에 저장 (사망 시 제거)
		var foot_pos := Vector2(slot_pos.x + SLOT_W / 2.0, slot_pos.y + SLOT_H - 4)
		var sh_node := _add_ground_shadow(self, foot_pos, 90.0, 16.0, 0.45, int(slot_pos.y + SLOT_H) - 1)
		add_child(char_node)
		# enemy_placeholder 에 enemy_name 전달 → 일러스트 로드 (set_enemy_id 가 _ready 후 호출되도록 add_child 이후)
		if char_node.has_method("set_enemy_id"):
			char_node.set_enemy_id(enemy.art_id if enemy.art_id != "" else enemy.enemy_name)
		char_node.set_meta("ground_shadow", sh_node)
		_enemy_char_nodes[enemy_index] = char_node
		_fit_slot_to_art(entry, char_node)
	else:
		var placeholder := _make_enemy_fallback(slot_pos)
		add_child(placeholder)
		_enemy_char_nodes[enemy_index] = placeholder
	# 새로 만든 적 panel 의 UI Control z_index 갱신
	_apply_ui_z_index_recursive(self, 1500)
	_update_enemy_ui(enemy_index)
	_refresh_enemy_counter(enemy_index)

# ─────────────────────────────────────────────
# 배틀 초기화
# ─────────────────────────────────────────────

func _start_battle() -> void:
	if not GameManager.pending_enemies.is_empty():
		BattleManager.turn_interval = 0.4  # base — GameSettings.turn_interval_multiplier 가 곱셈 적용
		BattleManager.setup_battle(GameManager.pending_enemies, GameManager.tutorial_lesson_id != "")
		var heroes_started := Time.get_ticks_usec()
		_setup_heroes()
		_profile_cpu_span("battle.heroes", heroes_started)
		var enemies_started := Time.get_ticks_usec()
		_setup_enemies()
		_profile_cpu_span("battle.enemies", enemies_started)
		if GameManager.tutorial_lesson_id != "":
			_tutorial = load("res://scenes/tutorial/tutorial_coach.gd").attach(self, GameManager.tutorial_lesson_id)
		await _play_battle_intro()
		BattleManager.start_player_turn()
	else:
		_start_test_battle()  # GameManager 없이 단독 실행 시 폴백

func _start_test_battle() -> void:
	# 교차 영웅 시너지 테스트 전용 셋업 (battle_scene 단독 실행 시 폴백).
	# 파티: 잔다르크·클레오파트라·무사시 — 성스러운 독(#8) 검증용.
	var HeroRes = load("res://resources/hero_resource.gd")
	var EnemyRes = load("res://resources/enemy_resource.gd")
	var JoanCards = load("res://resources/cards/cards_joan_of_arc.gd")
	var CleoCards = load("res://resources/cards/cards_cleopatra.gd")
	var MusashiCards = load("res://resources/cards/cards_musashi.gd")

	# 영웅 설정 — 3인 파티 (실제 스케일 HP 1000)
	TeamManager.clear()
	for hid in ["joan_of_arc", "cleopatra", "musashi"]:
		var hero = HeroRes.new()
		hero.hero_id = hid
		hero.hero_name = "hero.%s.name" % hid
		hero.max_hp = BattleManager._combat_literal(1000)
		hero.character_scene = load("res://characters/heroes/%s/%s.tscn" % [hid, hid])
		TeamManager.add_hero(hero)

	# 덱 설정 — 시너지 발동 카드 중심
	#  클레오파트라: _venom_needle·_poison_seed·_asp_fang — 독 부여 (성스러운 독 #8)
	#  잔다르크:     생존만으로 시너지 활성 (독 부여 시 아군 전체 회복 +15)
	#  무사시:       일반 공격 카드
	DeckManager.clear()
	var test_deck: Array = [
		CleoCards._venom_needle(), CleoCards._venom_needle(), CleoCards._poison_seed(),
		CleoCards._asp_fang(), CleoCards._strike(), CleoCards._defend(),
		JoanCards._strike(), JoanCards._strike(), JoanCards._holy_smite(),
		JoanCards._holy_bolt(), JoanCards._shield_prayer(), JoanCards._defend(),
		MusashiCards._strike(), MusashiCards._strike(), MusashiCards._twin_blades_basic(),
		MusashiCards._niten_slash(), MusashiCards._whirlwind_cut(), MusashiCards._defend(),
	]
	for card in preload("res://resources/cards/card_revision_v3.gd").apply_all(test_deck):
		DeckManager.add_card_to_deck(card)

	# 적 설정 — 2마리 (다른 일러스트로 확인하기 위해 satyr + hydra), 영웅 공격
	var IntentResClass = load("res://resources/intent_resource.gd")
	var enemy_placeholder := load("res://characters/enemies/enemy_placeholder.tscn")
	var enemy_names := ["enemy.greek.satyr", "enemy.greek.hydra"]
	var enemies: Array = []
	for ei in range(2):
		var dummy = EnemyRes.new()
		dummy.enemy_name = enemy_names[ei]
		dummy.max_hp = BattleManager._combat_literal(3000)
		dummy.character_scene = enemy_placeholder
		var intent = IntentResClass.new()
		intent.action_type = IntentResClass.ActionType.ATTACK
		intent.value = BattleManager._combat_literal(30)
		intent.target = IntentResClass.TargetType.RANDOM
		dummy.intent_pattern = [intent]
		if preload("res://resources/balance/combat_scale.gd").enabled():
			dummy.set_meta("stsl_enemy_small_numbers_v1", true)
		enemies.append(dummy)

	BattleManager.turn_interval = 0.4
	BattleManager.setup_battle(enemies)
	_setup_heroes()
	_setup_enemies()
	await _play_battle_intro()
	BattleManager.start_player_turn()

# ─────────────────────────────────────────────
# 영웅/적 표시 (Task 2에서 구현)
# ─────────────────────────────────────────────

func _setup_heroes() -> void:
	# 기존 캐릭터 노드 정리
	for char_node in _hero_char_nodes.values():
		char_node.queue_free()
	_hero_char_nodes.clear()
	for entry in _hero_nodes:
		entry["panel"].visible = false
		entry["name_lbl"].visible = false
		entry["hp_bar"].visible = false
		entry["hp_lbl"].visible = false
		entry["block_lbl"].visible = false
		entry["status_box"].visible = false
		entry["hero_id"] = ""
	# 기존 병사 타일 정리
	for tiles in _token_tile_nodes.values():
		for tile in tiles:
			tile.queue_free()
	_token_tile_nodes.clear()

	var heroes := TeamManager.heroes
	for i in range(min(heroes.size(), 3)):
		var hero: Resource = heroes[i]
		var entry: Dictionary = _hero_nodes[i]
		entry["panel"].visible = true
		entry["name_lbl"].visible = true
		entry["hp_bar"].visible = true
		entry["hp_lbl"].visible = true
		entry["block_lbl"].visible = true
		entry["status_box"].visible = true
		entry["hero_id"] = hero.hero_id
		entry["name_lbl"].text = tr(hero.get("hero_name")) if hero.get("hero_name") != null else hero.hero_id
		LabelUtils.fit_text(entry["name_lbl"], 16, SacredTheme.FS_SMALL, 211.0)

		if hero.character_scene != null:
			var char_node = hero.character_scene.instantiate()
			var slot_pos := _hero_slot_pos(i)
			char_node.position = Vector2(slot_pos.x + SLOT_W / 2.0, slot_pos.y + 174)
			char_node.scale = Vector2(1.44, 2.4)
			# 발 위치(=panel 발) 기준 z_index — fg sprite 와 동일 규칙
			char_node.z_index = int(slot_pos.y + SLOT_H)
			# 발 그림자 — 캐릭터 z 보다 1 작음 (캐릭터 아래, fg/bg 위) — char_node 메타에 저장
			var foot_pos := Vector2(slot_pos.x + SLOT_W / 2.0, slot_pos.y + SLOT_H - 4)
			var sh_hero := _add_ground_shadow(self, foot_pos, 90.0, 16.0, 0.45, int(slot_pos.y + SLOT_H) - 1)
			add_child(char_node)
			char_node.set_meta("ground_shadow", sh_hero)
			_hero_char_nodes[hero.hero_id] = char_node
			_fit_slot_to_art(entry, char_node)
			if not TeamManager.is_alive(hero.hero_id):
				char_node.show_dead()
				_fade_out_ground_shadow(char_node)

		_hero_status_containers[hero.hero_id] = entry["status_box"]
		_update_hero_ui(hero.hero_id)
	# 적/영웅 panel 의 hp_bar/이름라벨/intent_lbl 등 UI Control z_index 일괄 갱신
	_apply_ui_z_index_recursive(self, 1500)

func _setup_enemies() -> void:
	# 기존 노드 전부 파괴
	for char_node in _enemy_char_nodes:
		if char_node != null:
			char_node.queue_free()
	_enemy_char_nodes.clear()
	for entry in _enemy_nodes:
		entry["panel"].queue_free()
		entry["intent_lbl"].queue_free()
		entry["intent_box"].queue_free()
		entry["btn"].queue_free()
		entry["name_lbl"].queue_free()
		entry["hp_bar"].queue_free()
		entry["hp_lbl"].queue_free()
		entry["block_lbl"].queue_free()
		entry["status_box"].queue_free()
	_enemy_nodes.clear()
	_enemy_status_containers.clear()

	var total: int = 0
	while total < MAX_ENEMY_COUNT and BattleManager.get_enemy(total) != null:
		total += 1

	for i in range(total):
		var entry: Dictionary = _make_enemy_slot(i, total)
		_enemy_nodes.append(entry)
		_enemy_char_nodes.append(null)
		_enemy_status_containers.append(entry["status_box"])

		var enemy: Resource = BattleManager.get_enemy(i)
		# 도감 — 전투 조우 기록
		if enemy != null and enemy.get("enemy_name") != null and enemy.enemy_name != "":
			var pm := get_node_or_null("/root/ProgressManager")
			if pm != null:
				pm.discover_monster(enemy.enemy_name)
		entry["panel"].visible = true
		entry["btn"].visible = true
		entry["btn"].disabled = false
		entry["name_lbl"].text = tr(enemy.get("enemy_name")) if enemy.get("enemy_name") != null else tr("battle.enemy_name_fallback")
		LabelUtils.fit_text(entry["name_lbl"], SacredTheme.FS_TEXT, SacredTheme.FS_SMALL, 211.0)

		# 신화 시그니처 아이콘 + 툴팁 — panel 우측 상단
		var sig_node_setup: Control = _attach_signature_icon(entry["panel"], enemy)
		entry["sig_icon"] = sig_node_setup
		if sig_node_setup != null:
			entry["base_positions"]["sig_icon"] = sig_node_setup.position
			entry["name_lbl"].set_meta("dot_avoid", sig_node_setup)

		var slot_pos: Vector2 = _enemy_slot_pos(i, total)
		if enemy.character_scene != null:
			var char_node = enemy.character_scene.instantiate()
			char_node.position = Vector2(slot_pos.x + SLOT_W / 2.0, slot_pos.y + 174)
			char_node.scale = Vector2(-1.44, 2.4)
			char_node.z_index = int(slot_pos.y + SLOT_H)
			# 발 그림자 — char_node 메타에 저장 (사망 시 제거)
			var foot_pos := Vector2(slot_pos.x + SLOT_W / 2.0, slot_pos.y + SLOT_H - 4)
			var sh_enemy := _add_ground_shadow(self, foot_pos, 90.0, 16.0, 0.45, int(slot_pos.y + SLOT_H) - 1)
			add_child(char_node)
			if char_node.has_method("set_enemy_id"):
				char_node.set_enemy_id(enemy.art_id if enemy.art_id != "" else enemy.enemy_name)
			char_node.set_meta("ground_shadow", sh_enemy)
			_enemy_char_nodes[i] = char_node
			_fit_slot_to_art(entry, char_node)
		else:
			var placeholder := _make_enemy_fallback(slot_pos)
			add_child(placeholder)
			_enemy_char_nodes[i] = placeholder

		_update_enemy_ui(i)
		_refresh_enemy_counter(i)
	# 적 panel 의 hp_bar/이름라벨/intent_lbl 등 UI Control z_index 1000 갱신
	_apply_ui_z_index_recursive(self, 1500)

# 학살의 칸처럼 카드가 여정 동안 자랐을 때: 낸 영웅 머리 위에 "카드 이름 +2"를 띄운다.
func _on_card_grew(card: Resource, amount: int) -> void:
	var hero_node: Node2D = _hero_char_nodes.get(card.owner_id)
	if not is_instance_valid(hero_node):
		return
	_spawn_popup(hero_node.global_position + Vector2(0.0, -110.0), "%s +%d" % [tr(card.card_name), amount],
		Color(1.0, 0.85, 0.45), 36, "card_grew:%s" % card.owner_id)

# 체력에 따라 비용이 달라지는 카드(위기 돌파·사지결단)가 손에 있으면, 차례 중 체력이 바뀔 때
# 비용 숫자와 낼 수 있는지를 다시 맞춘다. 손패 구성이 바뀌는 경우는 _refresh_hand 가 맡는다.
func _refresh_hp_cost_cards(hero_id: String) -> void:
	if hero_id != BattleManager.get_current_hero_id():
		return
	var hand: Array = DeckManager.get_hand(hero_id)
	if hand.size() != _card_buttons.size():
		return
	for i in range(hand.size()):
		var button = _card_buttons[i]
		if not is_instance_valid(button) or button.is_queued_for_deletion() or button.get_meta("_card_res", null) != hand[i]:
			continue
		if hand[i].effects.any(func(effect: Resource) -> bool: return effect.rule_id in ["cost_per_missing_hp", "cost_zero_below_hp"]):
			button.setup(hand[i], button.Mode.HAND)
			_apply_card_state(button, hand[i])

func _update_hero_ui(hero_id: String) -> void:
	_refresh_hp_cost_cards(hero_id)
	for entry in _hero_nodes:
		if entry["hero_id"] != hero_id:
			continue
		var hero: Resource = TeamManager.get_hero(hero_id)
		if hero == null:
			return
		var cur_hp: int = TeamManager.get_current_hp(hero_id)
		var block: int = BattleManager.get_hero_block(hero_id)
		var status: Dictionary = BattleManager.get_hero_status(hero_id)
		var morale: int = status.get("morale", 0)
		var _bar: Control = entry["hp_bar"]
		var _ratio: float = float(cur_hp) / float(hero.max_hp) if hero.max_hp > 0 else 0.0
		var _fill: TextureRect = _bar.get_node("Fill")
		_fill.size.x = _bar.size.x * _ratio
		_apply_hp_state(_bar, _fill, _ratio, false)
		_apply_hp_change(_bar, _ratio)
		_apply_shield(_bar, _ratio, block, hero.max_hp)
		entry["hp_lbl"].text = "%d / %d" % [cur_hp, hero.max_hp]
		var gains: Array = []
		if block > 0:
			gains.append(["block", "🛡", str(block)])
		if morale > 0 and not PixelSprite.enabled:  # 픽셀 화면은 바로 아래 상태 줄의 깃발이 사기를 보여 준다
			gains.append(["morale", "★", str(morale)])
		IconUtils.set_label_icons(entry["block_lbl"], gains)
		entry["block_lbl"].tooltip_text = tr("keyword.block.lifetime") if block > 0 else ""
		entry["block_lbl"].mouse_filter = Control.MOUSE_FILTER_PASS if block > 0 else Control.MOUSE_FILTER_IGNORE
		if not TeamManager.is_alive(hero_id):
			entry["panel"].modulate = Color(0.4, 0.4, 0.4)
		_refresh_status_icons_hero(hero_id)
		_refresh_token_tiles(hero_id)
		return

func _refresh_token_tiles(_hero_id: String) -> void:
	# 동적 모션 시스템 — 평소엔 토큰 노드 생성 안 함.
	# 발사 시 _on_token_attack_fired 가 spawn → tween → free.
	# 토큰 카운트는 status_box 의 "tokens" status icon 으로 표시됨.
	pass

func _update_enemy_ui(index: int) -> void:
	if index < 0 or index >= _enemy_nodes.size():
		return  # setup_battle 중 PASSIVE relic 트리거 시 _enemy_nodes 비어있음
	var entry: Dictionary = _enemy_nodes[index]
	var enemy: Resource = BattleManager.get_enemy(index)
	if enemy == null:
		return
	var cur_hp: int = BattleManager.get_enemy_hp(index)
	entry["hp_seen"] = cur_hp
	# 날아가는 중인 병사의 발은 계산이 이미 끝났다. 맞을 때까지는 그만큼 체력을 남겨 보인다.
	var flying: Array = _shots_flying.get(index, [])
	for shot: Dictionary in flying:
		cur_hp += shot["lost"]
	var block: int = BattleManager.get_enemy_block(index)
	var is_boss_enemy: bool = enemy.grade == EnemyResource.Grade.BOSS
	var _bar: Control = entry["hp_bar"]
	var _ratio: float = float(cur_hp) / float(enemy.max_hp) if enemy.max_hp > 0 else 0.0
	var _fill: TextureRect = _bar.get_node("Fill")
	_fill.size.x = _bar.size.x * _ratio
	_apply_hp_state(_bar, _fill, _ratio, is_boss_enemy)
	_apply_hp_change(_bar, _ratio)
	_apply_shield(_bar, _ratio, block, enemy.max_hp)
	# 차지 중 카드의 예측 데미지 — 사망 예정 표시 + btn 비활성화 + panel dim
	var pending: int = BattleManager.get_pending_dmg(index)
	var doomed: bool = BattleManager.is_enemy_doomed(index)
	if pending > 0:
		entry["hp_lbl"].text = "%d / %d  (-%d)" % [cur_hp, enemy.max_hp, pending]
	else:
		entry["hp_lbl"].text = "%d / %d" % [cur_hp, enemy.max_hp]
	IconUtils.set_label_icons(entry["block_lbl"], [["block", "🛡", str(block)]] if block > 0 else [])
	if doomed:
		entry["panel"].modulate = Color(0.5, 0.5, 0.5, 1.0)
		entry["btn"].disabled = true
	else:
		entry["panel"].modulate = Color.WHITE
		# btn 의 enable 상태는 다른 경로(turn 변화 등)가 결정 — 사망 예정 해제 시는 유지

	if not flying.is_empty() and not BattleManager.is_enemy_alive(index):
		entry["btn"].disabled = true  # 겨눌 수는 없지만, 마지막 발이 맞을 때까지 서 있다
		return

	# 인텐트 표시 — 아이콘 칩(intent_box) / CC·사망은 텍스트·아이콘(intent_lbl/box). 둘 중 하나만 visible.
	var intent_lbl: Label = entry["intent_lbl"]
	var intent_box: HBoxContainer = entry["intent_box"]
	for chip in intent_box.get_children():
		# 다음 의도를 같은 프레임에 추가한다. queue_free()는 기존 칩을 한 프레임 더
		# 컨테이너에 남겨 중앙 정렬 폭이 순간적으로 넓어져 아이콘이 옆으로 튀게 한다.
		chip.free()
	if not BattleManager.is_enemy_alive(index):
		entry["panel"].modulate = Color(0.3, 0.3, 0.3)
		entry["btn"].disabled = true
		intent_lbl.visible = false
		intent_box.visible = true
		intent_box.add_child(_make_icon_chip("dead", Color(0.6, 0.6, 0.6), 32))
	else:
		var cc_label: String = _cc_intent_label_for_enemy(index)
		if cc_label != "":
			# CC (기절!/매혹! 등) — 현지화 텍스트 유지
			intent_lbl.text = cc_label
			intent_lbl.modulate = Color(1.0, 0.85, 0.45)
			intent_lbl.visible = true
			intent_box.visible = false
			SacredTheme.attach_tooltip(intent_lbl, cc_label)
			SacredTheme.attach_tooltip(entry["btn"], cc_label)
		else:
			# 의도 표시 — CHARGE_UP 페이오프 등 한 턴에 여러 효과면 칩을 가로로 모두 표시
			var intents: Array = BattleManager.get_enemy_current_intents(index)
			if intents.is_empty():
				intent_lbl.visible = false
				intent_box.visible = false
			else:
				# counter window 활성 + charge 진행 중 → 양옆 경고 아이콘 + tooltip 교체
				var counter_warn: bool = false
				if BattleManager.is_counter_window_active(index):
					var _ew_st: Dictionary = BattleManager.get_enemy_status(index)
					counter_warn = _ew_st.get("charge_remaining", 0) > 0
				var tip_parts: Array[String] = []
				# 장치가 의도를 가렸으면 경고 칩 하나와 그 설명만 (충전 경고도 새어 나가지 않게)
				for it in intents:
					var info: Dictionary = BattleManager.mech_intent_info(index, it)
					if bool(info.get("hidden", false)):
						counter_warn = false
						intents = []
						tip_parts.append(_trf(info.get("tip_key", "mech.hidden_intent.tip"), info.get("tip_args", [])))
						var veil := _make_icon_chip("warning", Color(0.75, 0.75, 0.75), 28)
						veil.mouse_filter = Control.MOUSE_FILTER_STOP
						SacredTheme.attach_tooltip(veil, tip_parts[0])
						intent_box.add_child(veil)
						break
				for it in intents:
					tip_parts.append(_format_intent_tooltip(index, it))
				if counter_warn:
					intent_box.add_child(_make_icon_chip("warning", Color(1.0, 0.65, 0.2), 28, [Color(0.95, 0.2, 0.2), Color(1.0, 0.6, 0.2)]))
				for it in intents:
					intent_box.add_child(_make_intent_chip(index, it))
				if counter_warn:
					intent_box.add_child(_make_icon_chip("warning", Color(1.0, 0.65, 0.2), 28, [Color(0.95, 0.2, 0.2), Color(1.0, 0.6, 0.2)]))
				intent_lbl.visible = false
				intent_box.visible = true
				var intent_tip: String = tr("battle.intent.tooltip.counter_warning") if counter_warn else "\n".join(tip_parts)
				SacredTheme.attach_tooltip(entry["btn"], intent_tip)
	_place_intent_chips(entry)

	_refresh_status_icons_enemy(index)

# 행동 칩은 가운데에 놓되, 오른쪽 위 신화 문양에 닿을 만큼 넓으면(세 번 때리기, 충전 경고) 문양 왼쪽에 붙인다.
func _place_intent_chips(entry: Dictionary) -> void:
	var box: HBoxContainer = entry["intent_box"]
	var gap: int = box.get_theme_constant("separation")
	var chips_w: float = -gap
	for chip: Control in box.get_children():
		chips_w += chip.get_combined_minimum_size().x + gap
	var tight: bool = entry.get("sig_icon") != null and (SLOT_W + chips_w) * 0.5 > SIG_ICON_LEFT
	box.alignment = BoxContainer.ALIGNMENT_END if tight else BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size.x = SIG_ICON_LEFT if tight else float(SLOT_W)
	box.size.x = box.custom_minimum_size.x
	box.queue_sort()

# CC 상태일 때 intent 라벨 — 우선순위 stun > charm > enthrall > silence. 없으면 빈 문자열.
func _cc_intent_label_for_enemy(enemy_index: int) -> String:
	var st: Dictionary = BattleManager.get_enemy_status(enemy_index)
	if st.get("stun", 0) > 0:
		return tr("battle.cc.stunned")
	if st.get("charm", 0) > 0:
		return tr("battle.cc.charmed")
	if st.get("enthrall", 0) > 0:
		return tr("battle.cc.enthralled")
	if st.get("silence", 0) > 0:
		return tr("battle.cc.silenced")
	return ""

# 아이콘 = 어두운 원반(별도 노드, 셰이더 무관 → 어느 배경에서나 가시성) + 그라데이션 글리프(셰이더). sz×sz Control.
func _disc_icon(tex: Texture2D, grad: Array, sz: int) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(sz, sz)
	box.size = Vector2(sz, sz)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if IconUtils.is_pixel_icon(tex):  # 픽셀 아이콘은 스스로 외곽선과 색이 있어 원반·그라데이션을 입히지 않는다
		var px := TextureRect.new()
		px.texture = tex
		px.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		px.mouse_filter = Control.MOUSE_FILTER_IGNORE
		IconUtils.fit_icon(px, sz)
		px.size = px.custom_minimum_size
		px.position = ((box.size - px.size) * 0.5).round()
		box.add_child(px)
		return box
	var disc := TextureRect.new()
	disc.texture = IconUtils.get_intent_named("disc")
	disc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	disc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	disc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	disc.modulate = Color(0.08, 0.07, 0.05, 0.82)  # 어두운 잉크 배경
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(disc)
	var ic := TextureRect.new()
	ic.texture = tex
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if grad.size() == 2:
		var mat := ShaderMaterial.new()
		mat.shader = _INTENT_GRAD_SHADER
		mat.set_shader_parameter("grad_top", grad[0])
		mat.set_shader_parameter("grad_bot", grad[1])
		ic.material = mat
	box.add_child(ic)
	return box

func _make_intent_chip(enemy_index: int, intent: Resource) -> Control:
	# 아이콘+숫자 칩 (이모지 라벨 대체). 색은 _intent_color 로 틴트, 숫자는 _intent_number.
	var tex: Texture2D = IconUtils.get_intent_icon_for(intent)
	var info: Dictionary = BattleManager.mech_intent_info(enemy_index, intent)
	if info.get("icon", "") != "":
		tex = _mech_icon(info["icon"])
	var color: Color = _intent_color_for(intent)
	var tip: String = _format_intent_tooltip(enemy_index, intent)
	if tex == null:
		# 아이콘 누락 시 이모지 라벨 폴백
		var fb := Label.new()
		fb.text = _format_intent_label(enemy_index, intent)
		fb.theme_type_variation = "EyebrowLabel"
		fb.modulate = color
		fb.mouse_filter = Control.MOUSE_FILTER_STOP
		SacredTheme.attach_tooltip(fb, tip)
		return fb
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 3)
	hbox.custom_minimum_size = Vector2(0, 32)
	hbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_STOP
	SacredTheme.attach_tooltip(hbox, tip)
	var grad: Array = _intent_gradient(intent)
	if grad.size() != 2:
		grad = [color.lightened(0.22), color.darkened(0.45)]  # 기본색의 밝게→어둡게 자동 그라데이션
	hbox.add_child(_disc_icon(tex, grad, 32))
	var num: int = _intent_number(enemy_index, intent)
	if num >= 0:
		var lbl := Label.new()
		lbl.text = "%d" % num
		lbl.theme_type_variation = "EyebrowLabel"
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.modulate = color
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(lbl)
		lbl.set_meta("dot_color", Color.WHITE)
		BattleDots.attach_text(lbl)
	return hbox

# 숫자 없는 단일 아이콘 칩 (사망 skull / 카운터 경고 등)
func _make_icon_chip(icon_name: String, color: Color, sz: int, grad: Array = []) -> Control:
	var g: Array = grad if grad.size() == 2 else [color.lightened(0.22), color.darkened(0.45)]
	return _disc_icon(IconUtils.get_intent_named(icon_name), g, sz)

# 인텐트 칩에 표시할 숫자 (없으면 -1). 수치는 라벨에, 설명은 툴팁에.
func _intent_number(enemy_index: int, intent: Resource) -> int:
	var info: Dictionary = BattleManager.mech_intent_info(enemy_index, intent)
	if info.has("number"):
		return int(info["number"])
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			return BattleManager.get_intent_display_damage(enemy_index, intent)
		IntentRes.ActionType.SUMMON:
			return max(1, intent.value)
		IntentRes.ActionType.DEBUFF:
			if intent.status_type == "poison" or intent.status_type == "charm":
				return intent.value if intent.value > 0 else -1
			return -1
		IntentRes.ActionType.BUFF, IntentRes.ActionType.BUFF_ALLY, \
		IntentRes.ActionType.HEAL_ALLY, IntentRes.ActionType.COUNTER_PREPARE, \
		IntentRes.ActionType.SACRIFICE, IntentRes.ActionType.WARD, IntentRes.ActionType.MIMIC:
			return intent.value if intent.value > 0 else -1
		_:
			return -1

func _format_intent_label(enemy_index: int, intent: Resource) -> String:
	# intent 1개의 라벨 문자열 (이모지 또는 ATTACK 수치 포함).
	# 가로 묶음 표시 (multi-intent) 와 단일 표시 양쪽에서 사용.
	var info: Dictionary = BattleManager.mech_intent_info(enemy_index, intent)
	if info.get("label_key", "") != "":
		return _trf(info["label_key"], info.get("label_args", []))
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			return _trf("battle.intent.attack", BattleManager.get_intent_display_damage(enemy_index, intent))
		IntentRes.ActionType.BUFF:
			match intent.status_type:
				"strength": return _trf("battle.intent.buff.strength", intent.value)
				_:          return _trf("battle.intent.buff.block", intent.value)
		IntentRes.ActionType.DEBUFF:
			match intent.status_type:
				"stun": return tr("battle.intent.debuff.stun")
				_:      return tr("battle.intent.debuff")
		IntentRes.ActionType.PREPARE:    return tr("battle.intent.prepare")
		IntentRes.ActionType.CHARGE_UP:
			# counter_window_intent.enabled 보스 — ⚠️ {💢} ⚠️ (강공격 표시와 통일된 양옆 ⚠️ 패턴)
			var _cw_enemy: Resource = BattleManager.get_enemy(enemy_index)
			var _cw: Dictionary = _cw_enemy.get("counter_window_intent") if _cw_enemy != null and _cw_enemy.get("counter_window_intent") != null else {}
			if bool(_cw.get("enabled", false)):
				return "⚠️ " + tr("battle.intent.charge_up") + " ⚠️"
			return tr("battle.intent.charge_up")
		IntentRes.ActionType.HEAL_ALLY:  return _trf("battle.intent.heal_ally", intent.value)
		IntentRes.ActionType.BUFF_ALLY:  return _trf("battle.intent.buff_ally", intent.value)
		IntentRes.ActionType.COUNTER_PREPARE: return _trf("battle.intent.counter_prepare", intent.value)
		IntentRes.ActionType.MARK_TARGET: return tr("battle.intent.mark_target")
		IntentRes.ActionType.SACRIFICE:  return _trf("battle.intent.sacrifice", intent.value)
		IntentRes.ActionType.WARD:       return _trf("battle.intent.ward", intent.value)
		IntentRes.ActionType.SUMMON:     return _trf("battle.intent.summon", max(1, intent.value))
		IntentRes.ActionType.MIMIC:      return _trf("battle.intent.mimic", intent.value)
		IntentRes.ActionType.DISPEL:     return tr("battle.intent.dispel")
		IntentRes.ActionType.SPECIAL:
			if String(intent.status_type).begins_with("cleanse_"):
				return tr("battle.intent.cleanse")
			return tr("battle.intent.special")
		_:                                return "?"

func _format_intent_tooltip(enemy_index: int, intent: Resource) -> String:
	# 인텐트 hover 시 표시 — 수치는 인텐트 라벨에 이미 있으므로 툴팁은 키워드 이름만.
	var info: Dictionary = BattleManager.mech_intent_info(enemy_index, intent)
	if info.get("tip_key", "") != "":
		return _trf(info["tip_key"], info.get("tip_args", []))
	var v: int = intent.value
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			return tr("keyword.attack")
		IntentRes.ActionType.BUFF:
			match intent.status_type:
				"speed_bonus": return _trf("battle.intent.tooltip.buff_speed", [v, intent.duration])
				_: return _i18n_status_kw(intent.status_type)
		IntentRes.ActionType.DEBUFF:
			match intent.status_type:
				"speed_penalty": return _trf("battle.intent.tooltip.debuff_speed", [v, intent.duration])
				_: return _i18n_status_kw(intent.status_type)
		IntentRes.ActionType.PREPARE:
			return tr("battle.intent.tooltip.prepare")
		IntentRes.ActionType.CHARGE_UP:
			return tr("battle.intent.tooltip.charge_up")
		IntentRes.ActionType.HEAL_ALLY:
			return tr("keyword.heal")
		IntentRes.ActionType.BUFF_ALLY:
			return _trf("battle.intent.tooltip.buff_ally", [_i18n_status_kw(intent.status_type), v])
		IntentRes.ActionType.COUNTER_PREPARE:
			return _trf("battle.intent.tooltip.counter_prepare", v)
		IntentRes.ActionType.MARK_TARGET:
			return tr("battle.intent.tooltip.mark_target")
		IntentRes.ActionType.SACRIFICE:
			return _trf("battle.intent.tooltip.sacrifice", intent.small_sacrifice_hp_cost if intent.small_sacrifice_hp_cost >= 0 else v * BattleManager._combat_literal(10))
		IntentRes.ActionType.WARD:
			return _trf("battle.intent.tooltip.ward", v)
		IntentRes.ActionType.SUMMON:
			return _trf("battle.intent.tooltip.summon", max(1, v))
		IntentRes.ActionType.MIMIC:
			return _trf("battle.intent.tooltip.mimic", v)
		IntentRes.ActionType.SPECIAL:
			match intent.status_type:
				"remove_card": return _trf("battle.intent.tooltip.special_remove_card", max(1, v))
				"summon": return tr("battle.intent.tooltip.special_summon")
				"cleanse_poison", "cleanse_debuff", "cleanse_marks":
					return tr("battle.intent.tooltip." + intent.status_type)
				_:
					if intent.status_type != "":
						return _trf("battle.intent.tooltip.special_generic", intent.status_type)
					return tr("battle.intent.tooltip.special_unknown")
		IntentRes.ActionType.DISPEL:
			var kw: String = _i18n_status_kw(intent.status_type) if intent.status_type != "" else "%s, %s" % [tr("status.strength.name"), tr("keyword.block")]
			var scope: String = "all" if intent.target == IntentRes.TargetType.ALL else "one"
			if v > 0:
				return _trf("battle.intent.tooltip.dispel_%s_amount" % scope, [kw, v])
			return _trf("battle.intent.tooltip.dispel_%s" % scope, kw)
		_:
			return tr("battle.intent.tooltip.unknown")

func _drag_hint_text() -> String:
	if _drag_card == null:
		return ""
	match _drag_target_type():
		"enemy", "enemy_ally": return tr("battle.drag_enemy")
		"ally":     return tr("battle.drag_ally") if _ally_step_enemy < 0 else tr("ui.battle.modal.ally_target.title")
		"dead_ally": return tr("battle.drag_dead_ally")
		_:          return tr("battle.drag_release")

func _intent_color(action_type: int) -> Color:
	match action_type:
		IntentRes.ActionType.ATTACK:    return Color(1.0, 0.35, 0.35)   # 빨강
		IntentRes.ActionType.BUFF:      return Color(0.4, 0.85, 1.0)    # 파랑
		IntentRes.ActionType.DEBUFF:    return Color(0.75, 0.4, 1.0)    # 보라
		IntentRes.ActionType.PREPARE:   return Color(0.75, 0.75, 0.75)  # 회색
		IntentRes.ActionType.CHARGE_UP: return Color(1.0, 0.65, 0.2)    # 주황 — 곧 큰 일
		IntentRes.ActionType.WARD:      return Color(0.4, 1.0, 0.8)     # 청록
		IntentRes.ActionType.HEAL_ALLY: return Color(0.42, 0.85, 0.46)  # 초록 — 회복
		IntentRes.ActionType.BUFF_ALLY: return Color(0.55, 0.9, 0.8)    # 민트 — 동료 강화
		IntentRes.ActionType.COUNTER_PREPARE: return Color(1.0, 0.84, 0.3)  # 황색 — 반격
		IntentRes.ActionType.MARK_TARGET:     return Color(1.0, 0.55, 0.35)  # 주홍 — 표적
		IntentRes.ActionType.SACRIFICE:       return Color(0.85, 0.3, 0.4)   # 진홍 — 피
		IntentRes.ActionType.SUMMON:          return Color(0.72, 0.78, 0.42) # 올리브 — 소환
		IntentRes.ActionType.MIMIC:           return Color(0.85, 0.5, 0.9)   # 자홍 — 모방
		IntentRes.ActionType.SPECIAL:         return Color(0.9, 0.85, 0.62)  # 옅은 금 — 특수
		_:                              return Color(1.0, 0.8, 0.2)     # 금색

# 자버프/디버프는 상태이상 종류별로 어울리는 색 (그 외는 _intent_color)
func _intent_color_for(intent: Resource) -> Color:
	if intent.action_type == IntentRes.ActionType.BUFF or intent.action_type == IntentRes.ActionType.DEBUFF:
		match intent.status_type:
			"strength":      return Color(1.0, 0.54, 0.3)    # 주황 — 힘
			"block":         return Color(0.5, 0.69, 0.88)   # 강철 — 방어
			"speed_bonus":   return Color(0.37, 0.88, 0.88)  # 청록 — 가속
			"weak":          return Color(0.56, 0.63, 0.73)  # 회청 — 약화
			"vulnerable":    return Color(1.0, 0.6, 0.36)    # 주황 — 취약
			"poison":        return Color(0.65, 0.85, 0.24)  # 라임 — 독
			"charm":         return Color(1.0, 0.49, 0.79)   # 분홍 — 매혹
			"stun":          return Color(1.0, 0.88, 0.3)    # 노랑 — 기절
			"silence":       return Color(0.61, 0.55, 1.0)   # 남보라 — 침묵
			"speed_penalty": return Color(0.79, 0.63, 0.4)   # 황토 — 둔화
	return _intent_color(intent.action_type)

# 일부 인텐트는 2색 세로 그라데이션 [top, bot]. 없으면 [] → 단색 modulate.
func _intent_gradient(intent: Resource) -> Array:
	match intent.action_type:
		IntentRes.ActionType.CHARGE_UP: return [Color(1.0, 0.88, 0.3), Color(1.0, 0.46, 0.16)]     # 노랑→주황 (충전)
		IntentRes.ActionType.HEAL_ALLY: return [Color(0.62, 0.95, 0.7), Color(0.24, 0.66, 0.34)]   # 민트→초록 (회복)
		IntentRes.ActionType.SACRIFICE: return [Color(1.0, 0.38, 0.45), Color(0.5, 0.1, 0.16)]     # 빨강→진홍 (피)
		IntentRes.ActionType.MARK_TARGET: return [Color(1.0, 0.62, 0.32), Color(0.88, 0.22, 0.22)] # 공격색 (주황→빨강)
		IntentRes.ActionType.MIMIC:     return [Color(0.4, 0.7, 1.0), Color(1.0, 0.9, 0.3)]        # 파랑→노랑
		IntentRes.ActionType.SPECIAL:   return [Color(0.7, 0.45, 1.0), Color(1.0, 0.9, 0.3)]       # 보라→노랑
		IntentRes.ActionType.FORM_SWITCH: return [Color(0.45, 0.85, 0.4), Color(1.0, 0.9, 0.3)]    # 초록→노랑
		IntentRes.ActionType.DEBUFF:
			match intent.status_type:
				"poison": return [Color(0.74, 0.92, 0.32), Color(0.36, 0.68, 0.16)]  # 라임→초록 (독)
				"charm":  return [Color(1.0, 0.62, 0.85), Color(0.9, 0.28, 0.52)]    # 분홍→장미 (매혹)
	return []

# ─────────────────────────────────────────────
# 카드 핸드 (Task 3에서 구현)
# ─────────────────────────────────────────────

func _apply_card_state(node: Control, card_res: Resource) -> void:
	if _tutorial != null and _tutorial.style_card(node, card_res):
		return
	if not TeamManager.is_alive(card_res.owner_id):
		node.set_owner_dead(true)
	else:
		node.set_owner_dead(false)
		node.set_disabled(not DeckManager.can_play(card_res))
	# 카운터 카드 빛남 — counter_window 활성 시 황금↔파랑 펄스 (배경 대비 강조)
	if _is_counter_card(card_res) and _any_counter_window_charging():
		node.start_glow_pulse(Color(1.0, 0.85, 0.3), Color(0.35, 0.65, 1.0), 1.2)
		node.show_glow(1.0)
	else:
		node.stop_glow_pulse()
		node.hide_glow()

func _is_counter_card(card_res: Resource) -> bool:
	for eff in card_res.effects:
		if eff.effect_type == EffectRes.EffectType.COUNTER_REFLECT:
			return true
	return false

func _any_counter_window_charging() -> bool:
	# 어떤 적이든 counter window 활성이면 true — 워닝 의도 표시 시점부터 카드 빛남.
	for i in range(BattleManager.get_enemy_count()):
		if BattleManager.is_counter_window_active(i):
			return true
	return false

## ── 좌상단 Turn Queue 미리보기 (ATB 큐) ──
func _build_turn_queue_widget() -> void:
	# 이름 글자 대신 초상화 칩 — 긴 이름을 좁은 칸에 줄이거나 줄바꿈하지 않는다. 전체 이름은 툴팁.
	_turn_queue_box = HBoxContainer.new()
	_turn_queue_box.position = Vector2(20, 14)
	_turn_queue_box.size = Vector2(WINDOW_W - 40, TURN_QUEUE_CHIP)
	_turn_queue_box.add_theme_constant_override("separation", 6)
	add_child(_turn_queue_box)  # _build_ui 끝에서 _ui_layer 로 reparent 됨
	for i in range(TURN_QUEUE_PREVIEW_COUNT):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(TURN_QUEUE_CHIP, TURN_QUEUE_CHIP)
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		var sbx := StyleBoxFlat.new()
		sbx.bg_color = Color(0.08, 0.07, 0.05, 0.85)
		sbx.border_color = SacredPalette.BRASS_500
		sbx.set_border_width_all(1)
		sbx.set_corner_radius_all(4)
		sbx.set_content_margin_all(2)
		slot.add_theme_stylebox_override("panel", sbx)
		var face := TextureRect.new()
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(face)
		# 일러스트가 없을 때(로컬 에셋 미설치 등) 이름 앞 두 글자
		var initials := Label.new()
		initials.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
		initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		initials.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(initials)
		_turn_queue_box.add_child(slot)
		_turn_queue_slots.append({"root": slot, "style": sbx, "face": face, "initials": initials})
	_refresh_turn_queue_widget()

func _on_turn_queue_changed(_preview: Array) -> void:
	_refresh_turn_queue_widget()

func _refresh_turn_queue_widget() -> void:
	if _turn_queue_slots.is_empty():
		return
	# 현재 차례 액터 + 다음 N-1 차례 미리보기
	# get_turn_queue_preview 는 현재 actor 가 행동 중일 때 첫 결과로 그 actor 를 반환 (큐 카운터 아직 진행 안 됨).
	# 슬롯 0 에 current 를 따로 넣었으니 중복 방지를 위해 첫 항목 skip.
	var preview: Array = []
	var current_aid: String = BattleManager.get_current_actor_id()
	if current_aid != "":
		preview.append(current_aid)
	var next_preview: Array = BattleManager.get_turn_queue_preview(TURN_QUEUE_PREVIEW_COUNT + 1)
	var start_idx: int = 0
	if current_aid != "" and next_preview.size() > 0 and next_preview[0] == current_aid:
		start_idx = 1
	for i in range(start_idx, next_preview.size()):
		if preview.size() >= TURN_QUEUE_PREVIEW_COUNT:
			break
		preview.append(next_preview[i])
	for i in range(_turn_queue_slots.size()):
		var slot: Dictionary = _turn_queue_slots[i]
		if i >= preview.size():
			slot["root"].visible = false
			continue
		slot["root"].visible = true
		var aid: String = preview[i]
		var info: Dictionary = _resolve_actor_info(aid)
		var pixel_id: String = info.get("pixel", "")
		var is_pixel: bool = PixelSprite.has(pixel_id)
		var face: Texture2D = PixelSprite.face(pixel_id) if is_pixel else _turn_queue_face(info.get("art", ""))
		slot["face"].texture = face
		slot["face"].texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if is_pixel else CanvasItem.TEXTURE_FILTER_PARENT_NODE
		slot["initials"].text = "" if face != null else info["name"].left(2)
		SacredTheme.attach_tooltip(slot["root"], info["name"])
		# 테두리 색 = 진영(영웅 황동/적 적색), 현재 차례 = 첫 슬롯 굵은 테두리 + 밝게
		var style: StyleBoxFlat = slot["style"]
		style.border_color = info["color"]
		style.set_border_width_all(3 if i == 0 else 1)
		slot["root"].modulate = Color(1.0, 1.0, 1.0, 1.0) if i == 0 else Color(1.0, 1.0, 1.0, 0.7)

func _resolve_actor_info(actor_id: String) -> Dictionary:
	if actor_id.begins_with("hero:"):
		var hid: String = actor_id.substr(5)
		var nm: String = hid
		if TeamManager != null:
			var hero_res = TeamManager.get_hero(hid)
			if hero_res != null:
				nm = tr(hero_res.hero_name)
				if hero_res.portrait != null:
					return {"name": nm, "color": SacredPalette.BRASS_500, "art": hero_res.portrait.resource_path, "pixel": hid}
		return {"name": nm, "color": SacredPalette.BRASS_500, "art": "res://assets/art/heroes/%s.png" % hid, "pixel": hid}
	if actor_id.begins_with("enemy:"):
		var idx: int = int(actor_id.substr(6))
		var nm2: String = "enemy"
		var art2: String = ""
		var enemy_res: Resource = BattleManager.get_enemy(idx)
		if enemy_res != null:
			nm2 = tr(enemy_res.enemy_name)
			# "enemy.{myth}.{name}" → assets/art/enemies/{myth}_{name}.png (enemy_placeholder 와 같은 규칙)
			var parts: PackedStringArray = String(enemy_res.enemy_name).split(".")
			if parts.size() >= 3:
				art2 = "res://assets/art/enemies/%s_%s.png" % [parts[1], parts[2]]
		return {"name": nm2, "color": Color(0.7, 0.25, 0.25), "art": art2, "pixel": art2.get_file().get_basename()}
	return {"name": actor_id, "color": Color(0.5, 0.5, 0.5)}

# 전신 일러스트에서 머리 쪽(가운데 위, 너비 55% 정사각)만 잘라 큐 칩에 쓴다.
func _turn_queue_face(path: String) -> Texture2D:
	if path == "":
		return null
	if _turn_queue_faces.has(path):
		return _turn_queue_faces[path]
	var tex: Texture2D = CharacterArtCache.get_texture(path)
	var face: Texture2D = null
	if tex != null:
		var side: float = minf(tex.get_width(), tex.get_height()) * 0.55
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2((tex.get_width() - side) * 0.5, tex.get_height() * 0.06, side, side)
		face = atlas
	_turn_queue_faces[path] = face
	return face

func _on_locale_changed_battle(_locale: String) -> void:
	# 적 이름
	for i in _enemy_nodes.size():
		var entry: Dictionary = _enemy_nodes[i]
		if entry.is_empty() or not entry.has("name_lbl"):
			continue
		var lbl: Label = entry["name_lbl"]
		if not is_instance_valid(lbl):
			continue
		var enemy: Resource = BattleManager.get_enemy(i)
		if enemy != null and enemy.get("enemy_name") != null:
			lbl.text = tr(enemy.get("enemy_name"))
	# 영웅 이름
	for h_entry in _hero_nodes:
		if h_entry.is_empty() or not h_entry.has("name_lbl"):
			continue
		var h_lbl: Label = h_entry["name_lbl"]
		if not is_instance_valid(h_lbl):
			continue
		var hid: String = h_entry.get("hero_id", "")
		if hid == "":
			continue
		var hero: Resource = null
		for h in TeamManager.heroes:
			if h.hero_id == hid:
				hero = h
				break
		if hero != null and hero.get("hero_name") != null:
			h_lbl.text = tr(hero.get("hero_name"))
			LabelUtils.fit_text(h_lbl, 16, SacredTheme.FS_SMALL, 211.0)
	# turn queue 라벨 즉시 갱신 (한 턴 기다리지 않도록)
	_refresh_turn_queue_widget()
	# status_box 안의 상태이상 아이콘 + intent 라벨 즉시 갱신
	for i in _enemy_nodes.size():
		_update_enemy_ui(i)
	for h_entry in _hero_nodes:
		var hid: String = h_entry.get("hero_id", "")
		if hid != "":
			_update_hero_ui(hid)
	# 배틀 메시지 라벨 (배너 중앙) 즉시 갱신 — 현재 차례 actor 기반으로 재구성
	_refresh_message_for_current_actor()

# 현재 actor (영웅/적) 에 맞는 메시지 라벨 재구성. locale 변경 시 + 차례 시작 시 호출.
func _refresh_message_for_current_actor() -> void:
	var aid: String = BattleManager.get_current_actor_id()
	if aid == "":
		return
	if aid.begins_with("hero:"):
		var hid: String = aid.substr(5)
		var hero_name: String = hid
		if TeamManager != null:
			var hero_res = TeamManager.get_hero(hid)
			if hero_res != null:
				hero_name = tr(hero_res.hero_name)
		_message_label.text = "%s — %s" % [hero_name, tr("battle.msg_player_turn")]
	elif aid.begins_with("enemy:"):
		var idx: int = int(aid.substr(6))
		var ename: Resource = BattleManager.get_enemy(idx)
		var label_text: String = tr("battle.msg_enemy_turn")
		if ename != null:
			label_text = "%s — %s" % [tr(ename.enemy_name), tr("battle.msg_enemy_turn")]
		_message_label.text = label_text

func _refresh_hand(force_rebuild: bool = false) -> void:
	_refresh_card_readout()
	var hid: String = BattleManager.get_current_hero_id()
	var hand: Array = DeckManager.get_hand(hid) if hid != "" else []
	# start_hero_turn and player_turn_started may both refresh the same hand.
	# Keep nodes (and drag/hover state) when the ordered resources are unchanged.
	var unchanged := not force_rebuild and hand.size() == _card_buttons.size()
	for i in range(hand.size()):
		if not unchanged:
			break
		var button = _card_buttons[i]
		unchanged = is_instance_valid(button) and not button.is_queued_for_deletion() \
			and button.get_meta("_card_res", null) == hand[i]
	if unchanged:
		for i in range(hand.size()):
			_card_buttons[i].setup(hand[i], _card_buttons[i].Mode.HAND)
			_apply_card_state(_card_buttons[i], hand[i])
		return
	for n in _card_buttons:
		if is_instance_valid(n):
			n.queue_free()
	_card_buttons.clear()

	# 본인 차례 영웅의 핸드만 표시 (적 차례 / 차례 사이엔 빈 핸드)
	if hand.is_empty():
		return

	var n_cards: int = hand.size()
	var step: float = FAN_ANGLE_PER_CARD if n_cards <= 1 else \
		minf(FAN_ANGLE_PER_CARD, FAN_MAX_TOTAL_ANGLE / float(n_cards - 1))
	# 카드가 적으면 기울기는 그대로 두고 반지름만 키워 간격을 넓힌다(옆 카드에 제목이 가리지 않게).
	# 전체 폭은 손패가 많을 때의 부채꼴 폭(반지름 × 최대 각도)을 넘지 않는다. 10장 이상은 기존 배치와 같다.
	var radius: float = FAN_PIVOT_Y_OFFSET
	if n_cards > 1:
		var gap: float = clampf(FAN_PIVOT_Y_OFFSET * FAN_MAX_TOTAL_ANGLE / float(n_cards - 1), FAN_PIVOT_Y_OFFSET * step, HAND_MAX_GAP)
		radius = gap / step
	var fan_pivot := Vector2(WINDOW_W / 2.0, HAND_BASE_Y + radius)
	var half_card := Vector2(70, 100) * BASE_CARD_SCALE

	for i in range(n_cards):
		var card: Resource = hand[i]
		var node: Control = _make_card()
		var angle: float = (i - (n_cards - 1) / 2.0) * step
		var arc_pos: Vector2 = fan_pivot + Vector2(sin(angle), -cos(angle)) * radius
		GameSettings.apply_card_transform(node, arc_pos - half_card, Vector2(70, 100), BASE_CARD_SCALE)
		node.rotation = angle
		node.z_index = 1500 + i  # 카드 — UI 와 같은 영역
		node.set_meta("_fan_pos", node.position)
		node.set_meta("_fan_rot", node.rotation)
		node.set_meta("_fan_idx", i)
		node.set_meta("_fan_center", arc_pos)
		node.set_meta("_fan_title_pos", arc_pos + Vector2(0, -70.0 * BASE_CARD_SCALE).rotated(angle))
		node.set_meta("_card_res", card)
		node.setup(card, node.Mode.HAND)
		node.card_clicked.connect(_on_card_clicked)
		node.card_drag_started.connect(_on_card_drag_started)
		node.card_drag_moved.connect(_on_card_drag_moved)
		node.card_drag_released.connect(_on_card_drag_released)
		var captured_node := node
		node.card_hovered.connect(func(c: Resource): _on_card_hovered(c, captured_node))
		node.card_unhovered.connect(_on_card_unhovered)
		_ui_add(node)  # CanvasLayer 자식 — 카메라 zoom 영향 없음
		# _apply_card_state 는 add_child 후 (_ready 발동 후) 호출 — _glow_mat 셋업 후 show_glow 가 작동
		_apply_card_state(node, card)
		_card_buttons.append(node)

# ─────────────────────────────────────────────
# 인터랙션 핸들러 (Task 4~5에서 구현)
# ─────────────────────────────────────────────

func _on_card_clicked(card: Resource) -> void:
	if not _card_pick_in_progress:
		return
	# 선택형 버리기는 카드 사용자의 손패만 대상으로 한다.
	if _pick_owner_id != "" and card.owner_id != _pick_owner_id:
		return
	for node in _card_buttons:
		if is_instance_valid(node):
			node.hide_glow()
	_picked_card = card
	for node in _card_buttons:
		if is_instance_valid(node) and node.get_meta("_card_res", null) == card:
			node.set_glow_color(SacredPalette.BRASS_500)
			node.show_glow(2.2)
			break
	if _pick_confirm_btn != null:
		_pick_confirm_btn.disabled = false

func _on_card_drag_started(card: Resource, screen_pos: Vector2) -> void:
	if _card_pick_in_progress:
		return
	if not BattleManager.is_player_turn or not DeckManager.can_play(card):
		return
	if _tutorial != null and not _tutorial.can_play(card):
		return
	_drag_start_pos = screen_pos
	_drag_no_chevron = _card_target_type(card) == "none"
	for btn in _card_buttons:
		if is_instance_valid(btn) and btn.get_meta("_card_res", null) == card:
			_drag_start_pos = btn.get_meta("_fan_center", screen_pos)
			btn.modulate = Color(1.0, 1.0, 1.0, 0.4)
			break
	_drag_cancel_ready = false
	get_tree().create_timer(0.25).timeout.connect(func(): _drag_cancel_ready = true)
	_start_drag(card)
	_create_drag_arrow(screen_pos)
	_cam_on_drag_started()

func _on_card_drag_moved(_card: Resource, screen_pos: Vector2) -> void:
	# 우클릭 등으로 이미 cleanup 됐으면 — 라벨 덮어쓰지 않음
	if _drag_card == null:
		return
	_drag_end_pos = screen_pos
	_update_drag_arrow(screen_pos)
	SacredTheme.set_named_cursor(_drag_cursor_for(screen_pos))
	_message_label.text = tr("battle.cancel_use") if _drag_cancel_ready and screen_pos.y >= BOTTOM_Y else _drag_hint_text()
	# enemy 타겟 카드일 때 — 호버 중인 적 인덱스 검출 → 카드 데미지 표시에 target vulnerable 반영
	var target_type := _drag_target_type()
	if target_type == "enemy" or target_type == "enemy_ally":
		var hover_idx: int = -1
		for i in range(_enemy_nodes.size()):
			var panel: ColorRect = _enemy_nodes[i]["panel"]
			if not panel.visible or not BattleManager.is_enemy_alive(i):
				continue
			if panel.get_global_rect().has_point(screen_pos):
				hover_idx = i
				break
		_set_drag_card_target(hover_idx)

func _set_drag_card_target(enemy_index: int) -> void:
	if _readout_card != _drag_card or _readout_target != enemy_index:
		_show_card_readout(_drag_card, enemy_index)
	for btn in _card_buttons:
		if is_instance_valid(btn) and btn.get_meta("_card_res", null) == _drag_card and btn.has_method("set_target_enemy_index"):
			btn.set_target_enemy_index(enemy_index)
			break

func _on_card_drag_released(_card: Resource, screen_pos: Vector2) -> void:
	if _drag_card != null:
		_finish_drag(screen_pos)
	if _ally_step_enemy >= 0:
		return  # 아군을 고를 때까지 전체 화면을 유지한다
	# 드래그 종료 — 카드가 사용되면 _on_card_played 가 VFX_PLAYING 으로 전환했을 것.
	# 여전히 DRAGGING 이면 = 취소 → 영웅 줌인 복귀.
	_cam_on_drag_canceled()

func _on_card_hovered(_card: Resource, card_node: Control) -> void:
	if _drag_card != null:
		return
	_show_card_readout(_card)
	AudioManager.play_sfx("card_hover", -10.0)  # 호버 사운드 -10dB (시끄러움 완화)
	var hover_idx: int = card_node.get_meta("_fan_idx", -1)
	if hover_idx < 0:
		return
	for btn in _card_buttons:
		if not is_instance_valid(btn):
			continue
		var idx: int = btn.get_meta("_fan_idx", 0)
		var base_pos: Vector2 = btn.get_meta("_fan_pos")
		var base_rot: float = btn.get_meta("_fan_rot")
		var tw := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		if idx == hover_idx:
			var hover_scale_vec := GameSettings.get_card_scale(BASE_CARD_SCALE * 1.4)
			# 카드 하단 screen y = pos.y + pivot.y + scale.y*(높이 - pivot.y).
			# 카드 native 크기(196×280)·pivot 을 노드에서 직접 읽어 반영.
			var card_h: float = btn.custom_minimum_size.y
			var pivot_y: float = btn.pivot_offset.y
			var card_bottom := base_pos.y + pivot_y + hover_scale_vec.y * (card_h - pivot_y)
			var lift := maxf(60.0, card_bottom - (WINDOW_H - 20.0))
			tw.tween_property(btn, "scale", hover_scale_vec, 0.12)
			tw.tween_property(btn, "position", base_pos + Vector2(0, -lift), 0.12)
			tw.tween_property(btn, "rotation", 0.0, 0.12)
			btn.z_index = 1700  # 호버 카드 — 다른 카드 위
		else:
			var dist: int = idx - hover_idx
			var sign_x: float = 1.0 if dist > 0 else -1.0
			var falloff: float = maxf(0.0, 1.0 - abs(dist) / 4.0)
			tw.tween_property(btn, "position", base_pos + Vector2(sign_x * 35.0 * falloff, 0), 0.12)
			tw.tween_property(btn, "rotation", base_rot, 0.12)
			tw.tween_property(btn, "scale", GameSettings.get_card_scale(BASE_CARD_SCALE), 0.12)
			btn.z_index = 1500 + idx

func _on_card_unhovered(_card: Resource) -> void:
	if _drag_card == null and _readout_card == _card:
		_hide_card_readout()
	_reset_hand_fan()

func _build_card_readout() -> void:
	_card_readout = PanelContainer.new()
	_card_readout.name = "CardDecisionReadout"
	_card_readout.position = Vector2(24, 560)
	_card_readout.custom_minimum_size = Vector2(420, 0)
	_card_readout.size = Vector2(420, 0)
	_card_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_readout.z_index = 1800
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.047, 0.09, 1.0)
	style.border_color = SacredPalette.BRASS_500
	style.set_border_width_all(1)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	_card_readout.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 6)
	_card_readout.add_child(stack)
	_card_readout_title = Label.new()
	_card_readout_title.add_theme_font_size_override("font_size", 24)
	_card_readout_title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.64))
	_card_readout_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_card_readout_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_card_readout_title)
	_card_readout_body = Label.new()
	_card_readout_body.add_theme_font_size_override("font_size", 21)
	_card_readout_body.add_theme_color_override("font_color", Color(0.94, 0.94, 0.96))
	_card_readout_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_readout_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_card_readout_body)
	add_child(_card_readout)
	_card_readout.hide()

func _show_card_readout(card: Resource, target: int = -1) -> void:
	if card == null or not BattleManager.is_player_turn or not BattleManager.is_battle_active or _card_pick_in_progress or not DeckManager.get_hand(card.owner_id).has(card):
		_hide_card_readout()
		return
	_readout_card = card
	_readout_target = target
	var info := CardReadout.describe(card, BattleManager, DeckManager, target)
	_card_readout_title.text = tr("battle.readout.title") % tr(card.card_name)
	_card_readout_body.text = "\n".join(info.lines)
	_card_readout.show()

func _hide_card_readout() -> void:
	_readout_card = null
	_readout_target = -1
	if is_instance_valid(_card_readout):
		_card_readout.hide()

func _refresh_card_readout() -> void:
	if _readout_card != null:
		_show_card_readout(_readout_card, _readout_target)

func _reset_hand_fan() -> void:
	for btn in _card_buttons:
		if not is_instance_valid(btn):
			continue
		var idx: int = btn.get_meta("_fan_idx", 0)
		var tw := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(btn, "position", btn.get_meta("_fan_pos"), 0.12)
		tw.tween_property(btn, "rotation", btn.get_meta("_fan_rot"), 0.12)
		tw.tween_property(btn, "scale", GameSettings.get_card_scale(BASE_CARD_SCALE), 0.12)
		btn.z_index = 1500 + idx

func _on_enemy_pressed(index: int) -> void:
	if _debug_hp_target_mode and OS.is_debug_build():
		_debug_hp_target_mode = false
		_open_enemy_hp_dialog(index)
		return

func _open_enemy_hp_dialog(index: int) -> void:
	var current_hp: int = BattleManager._enemy_hp[index] if index < BattleManager._enemy_hp.size() else 0
	var dlg := AcceptDialog.new()
	dlg.title = "적[%d] HP 설정 (현재: %d)" % [index, current_hp]
	dlg.add_cancel_button("취소")
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = 2147483647
	spin.value = current_hp
	spin.step = 1
	dlg.add_child(spin)
	dlg.min_size = Vector2i(320, 100)
	dlg.confirmed.connect(func():
		BattleManager.debug_set_enemy_hp(index, int(spin.value))
		_message_label.text = "[DEBUG] 적[%d] HP → %d" % [index, int(spin.value)]
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	add_child(dlg)
	dlg.popup_centered()
	spin.get_line_edit().grab_focus()
	spin.get_line_edit().select_all()

func _open_hero_slot_hp_dialog(hero_id: String) -> void:
	var cur_hp: int = TeamManager.get_current_hp(hero_id)
	var hero_res = TeamManager.get_hero(hero_id)
	var max_hp: int = hero_res.max_hp if hero_res else 9999
	var hero_name: String = tr(hero_res.hero_name) if hero_res else hero_id
	var dlg := AcceptDialog.new()
	dlg.title = "%s HP 설정 (현재: %d / %d)" % [hero_name, cur_hp, max_hp]
	dlg.add_cancel_button("취소")
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = max_hp
	spin.value = cur_hp
	spin.step = 1
	dlg.add_child(spin)
	dlg.min_size = Vector2i(340, 100)
	dlg.confirmed.connect(func():
		var val: int = int(spin.value)
		if val <= 0:
			if TeamManager.is_alive(hero_id):
				TeamManager.take_damage(hero_id, TeamManager.get_current_hp(hero_id))
		elif not TeamManager.is_alive(hero_id):
			TeamManager.revive(hero_id, val)
		else:
			TeamManager._hero_hp[hero_id] = val
			TeamManager.hero_healed.emit(hero_id, 0)
		_message_label.text = "[DEBUG] %s HP → %d" % [hero_name, val]
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	add_child(dlg)
	dlg.popup_centered()
	spin.get_line_edit().grab_focus()
	spin.get_line_edit().select_all()

func _set_end_turn_btn_disabled(d: bool) -> void:
	# TextureButton 은 disabled 시 자동 틴팅이 없어 self_modulate 로 시각 피드백 보강
	_end_turn_btn.disabled = d
	_end_turn_btn.self_modulate = Color(1, 1, 1, 0.4) if d else Color.WHITE

func _attach_icon_hover_anim(btn: TextureButton) -> void:
	# 호버 시 살짝 위로 + 살짝 커짐 (중심 기준 확대)
	btn.pivot_offset = btn.size * 0.5
	var base_pos: Vector2 = btn.position
	var tw_ref: Array = [null]
	btn.mouse_entered.connect(func() -> void:
		if tw_ref[0] != null:
			(tw_ref[0] as Tween).kill()
		if PixelSprite.enabled:  # 확대하면 점 크기가 어긋난다. 두 점 올리고 밝게
			btn.position = base_pos + Vector2(0, -4)
			btn.modulate = Color(1.25, 1.25, 1.25)
			return
		var tw := btn.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(btn, "position", base_pos + Vector2(0, -3), 0.12)
		tw.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.12)
		tw_ref[0] = tw
	)
	btn.mouse_exited.connect(func() -> void:
		if tw_ref[0] != null:
			(tw_ref[0] as Tween).kill()
		btn.modulate = Color.WHITE
		var tw := btn.create_tween().set_parallel(true).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(btn, "position", base_pos, 0.12)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.12)
		tw_ref[0] = tw
	)

func _on_end_turn_pressed() -> void:
	if _card_pick_in_progress:
		return
	if not BattleManager.is_battle_active or not BattleManager.is_player_turn:
		return
	if BattleManager.tutorial_active and (BattleManager.tutorial_effect_pending or not BattleManager.tutorial_allow_end_turn):
		return
	_selected_card = null
	_message_label.text = ""
	_set_end_turn_btn_disabled(true)
	BattleManager.end_player_turn()

func _on_player_turn_started() -> void:
	AudioManager.play_sfx("card_draw")
	_set_end_turn_btn_disabled(false)
	# 현재 영웅 이름 표시 (개체 차례 시스템)
	var cur_hid: String = BattleManager.get_current_hero_id()
	var hero_name: String = cur_hid
	if cur_hid != "" and TeamManager != null:
		var hero_res = TeamManager.get_hero(cur_hid)
		if hero_res != null:
			hero_name = tr(hero_res.hero_name)
	_message_label.text = "%s — %s" % [hero_name, tr("battle.msg_player_turn")]
	# 본인 영웅 에너지 표시
	_energy_label.text = "%d/%d" % [DeckManager.get_energy(cur_hid), DeckManager.MAX_ENERGY]
	# 본인 영웅 핸드 표시 (start_hero_turn 가 드로우 완료)
	_refresh_hand()
	_refresh_turn_queue_widget()
	# 영웅 블록 UI 갱신
	for entry in _hero_nodes:
		var hid: String = entry["hero_id"]
		if hid != "":
			_update_hero_ui(hid)
	# 적 의도 갱신
	for i in range(_enemy_nodes.size()):
		if _enemy_nodes[i]["panel"].visible:
			_update_enemy_ui(i)
	# 살아있는 적 클릭 버튼 재활성
	for i in range(_enemy_nodes.size()):
		if _enemy_nodes[i]["panel"].visible and BattleManager.is_enemy_alive(i):
			_enemy_nodes[i]["btn"].disabled = false
	_refresh_synergy_hud()
	# 영웅 줌인 (영구 큐 본인 차례 카메라)
	if cur_hid != "":
		_last_hero_actor_id = cur_hid  # 덱 보기 기본 탭 추적
		_cam_on_hero_turn_start(cur_hid)

func _on_enemy_turn_started() -> void:
	_set_end_turn_btn_disabled(true)
	_selected_card = null
	# 현재 적 이름 표시
	var cur_aid: String = BattleManager.get_current_actor_id()
	var enemy_label: String = tr("battle.msg_enemy_turn")
	if cur_aid.begins_with("enemy:"):
		var idx: int = int(cur_aid.substr(6))
		var ename: Resource = BattleManager.get_enemy(idx)
		if ename != null:
			enemy_label = "%s — %s" % [tr(ename.enemy_name), tr("battle.msg_enemy_turn")]
	_message_label.text = enemy_label
	_last_card_play_pos = Vector2.ZERO
	_signatures_shown_this_turn.clear()  # 시그니처 토스트 throttle 리셋 (1회/턴)
	# 적 차례 — 본인 영웅 핸드 숨김
	_refresh_hand()
	_refresh_turn_queue_widget()
	# 적 클릭 버튼 비활성
	for entry in _enemy_nodes:
		if entry["panel"].visible and not entry["btn"].disabled:
			entry["btn"].disabled = true
	# 적 차례 — 전체 보기 (멀리)
	_cam_on_enemy_turn_start()

func _on_energy_changed(new_energy: int) -> void:
	_refresh_card_readout()
	_energy_label.text = "%d / %d" % [new_energy, DeckManager.MAX_ENERGY]
	# 카드 노드 활성/비활성 갱신 — 본인 차례 영웅 핸드 기준
	var hid: String = BattleManager.get_current_hero_id()
	var hand: Array = DeckManager.get_hand(hid) if hid != "" else []
	for i in range(min(_card_buttons.size(), hand.size())):
		_apply_card_state(_card_buttons[i], hand[i])

func _on_card_played(card: Resource) -> void:
	call_deferred("_refresh_all_hero_ui")
	_cam_on_card_played()  # VFX 재생 상태 진입 (이미 줌아웃 — VFX 끝나면 영웅 복귀)
	# EXHAUST 카드 (POWER 카드 포함 — DeckManager 와 동일 조건) → 카드 위치에 burn VFX
	if card != null and (card.get("is_exhaust") == true or card.get("card_type") == 2):
		_spawn_card_exhaust_for(card)
	# VFX (DAMAGE/BLOCK/HEAL/APPLY_STATUS) 는 BattleManager.card_vfx_charge_start → _on_card_vfx_start 가 처리.
	# 픽셀 동작도 거기서 이펙트와 시각을 맞춰 함께 시작한다.
	var owner_id: String = card.get("owner_id") if card.get("owner_id") != null else ""
	var anim_name: String = card.get("play_animation") if card.get("play_animation") != null else ""
	if anim_name == "":
		return
	var char_node = _hero_char_nodes.get(owner_id)
	if char_node == null or not char_node.has_node("AnimationPlayer"):
		return
	var anim_player: AnimationPlayer = char_node.get_node("AnimationPlayer")
	var gs := get_node_or_null("/root/GameSettings")
	anim_player.speed_scale = gs.anim_speed_multiplier if gs else 1.0
	if anim_player.has_animation(anim_name):
		anim_player.play(anim_name)

# 픽셀 캐릭터 동작 (attack / cast / hurt / buff / debuff / death / idle). 일러스트 캐릭터는 그대로 있는다.
func _play_pixel(node, anim: String) -> void:
	if is_instance_valid(node) and node.has_method("play_pixel"):
		node.play_pixel(anim)

# 카드·적 행동의 동작을 시작하고, 무기가 닿는 순간에 맞춰 이펙트를 늦출 시간(초)을 돌려준다.
func _play_motion(node: Node2D, id: String, anim: String, dtype: String, impact: float, strong: bool, target := Vector2.INF) -> float:
	var vfx_speed: float = GameSettings.vfx_speed_multiplier
	if not is_instance_valid(node) or node.get("pixel") == null or vfx_speed <= 0.0:
		_play_pixel(node, anim)
		return 0.0
	var at := MotionPick.sync(id, anim, dtype, impact / vfx_speed, GameSettings.anim_speed_multiplier)
	var held: Dictionary = PixelSprite.SHEETS.get(id, {"anims": {}})["anims"].get(anim, {})
	if dtype == "projectile" and (held.has("hand") or held.has("tip")):
		at["hit"] += 0.05  # 놓는 자세는 화살이 떠날 때 release() 가 넘긴다. 먼저 놓지 않게 조금 늦춰 둔다
	if target.is_finite():
		node.play_pixel(anim, at["hit"], strong, target)
	else:
		node.play_pixel(anim, at["hit"], strong)
	return at["wait"]

# 영웅이 달려들 적의 자리. 전체 공격은 가장 앞에 선 적에게 간다. 없으면 INF
func _rush_target(card: Resource, enemy_index: int) -> Vector2:
	var front := Vector2.INF
	for i in range(_enemy_char_nodes.size()):
		var node: Node2D = _enemy_char_nodes[i]
		if node == null or not BattleManager.is_enemy_alive(i):
			continue
		if i == enemy_index:
			return node.global_position
		if node.global_position.x < front.x:
			front = node.global_position
	return front if MotionPick.card_damage_type(card) != "" else Vector2.INF

# 몬스터가 달려들 영웅의 자리. 전체 공격은 가장 앞에 선 영웅에게 간다. 공격이 아니면 INF
func _foe_target(intent: Resource, target_hero_id: String) -> Vector2:
	if intent.action_type != BattleManager.IntentRes.ActionType.ATTACK:
		return Vector2.INF
	if intent.target != BattleManager.IntentRes.TargetType.ALL:
		var at := _hero_pos_or_first(target_hero_id)
		return at if at != Vector2.ZERO else Vector2.INF
	var front := Vector2.INF
	for at: Vector2 in _all_living_hero_positions():
		if not front.is_finite() or at.x > front.x:
			front = at
	return front

# 공격 이펙트가 나오는 자리 — 몸이 앞으로 나가면 내민 손과 무기 쪽으로 옮긴다.
const _HAND_SHARE := 0.6  # 무기 끝까지 거리에서 손이 있는 곳
func _attack_origin(node: Node2D, target_x: float) -> Vector2:
	var px: Sprite2D = node.get("pixel")
	if px == null:
		return node.global_position
	var toward := signf(target_x - node.global_position.x)
	return node.global_position + px.rushed() + Vector2(toward * px.reach(toward) * _HAND_SHARE, 0.0)

# 픽셀 캐릭터는 액자 없이 서고 키가 제각각이다. 이름·HP 묶음을 머리 위로 올리고 클릭 칸을 몸 크기까지 넓힌다.
# 일러스트로 바꾸면 lift 가 0 이 되어 제자리로 돌아온다.
func _fit_slot_to_art(entry: Dictionary, char_node: Node2D) -> void:
	var px: Sprite2D = char_node.get("pixel")
	var slot := Rect2(entry["panel"].position, entry["panel"].size)
	var body := Rect2(char_node.position + px.box().position, px.box().size) if px != null else slot
	var bp: Dictionary = entry.get("base_positions", {})
	var old_lift: float = entry.get("lift", 0.0)
	var status_y: float = bp["status_box"].y if bp.has("status_box") else entry["status_box"].position.y
	var lift: float = maxf(0.0, status_y + old_lift + 26.0 - body.position.y) if px != null else 0.0  # 26 = 상태 아이콘 줄 높이
	entry["lift"] = lift
	for key in ["name_lbl", "hp_bar", "hp_lbl", "block_lbl", "status_box", "intent_lbl", "intent_box", "sig_icon"]:
		if entry.get(key) != null:
			entry[key].position.y += old_lift - lift
		if bp.has(key):
			bp[key].y += old_lift - lift
	if bp.has("panel"):  # 옆줄(사이드바)은 panel 과의 거리로 놓이므로 함께 올려야 간격이 그대로다
		bp["panel"].y += old_lift - lift
	entry["frame"].visible = px == null
	var brackets: Control = entry["panel"].get_meta("brackets")
	var around := body.grow(9.0) if px != null else slot
	brackets.position = around.position - slot.position
	brackets.size = around.size  # 크기가 바뀌면 모서리가 다시 놓인다 (SacredTheme.add_corner_brackets)
	brackets.visible = px == null
	brackets.set_meta("target_only", px != null)
	if entry.has("btn"):
		var hit := slot.merge(body)
		entry["btn"].position = hit.position
		entry["btn"].size = hit.size

# 디버그 Shift+J — 픽셀 그림과 옛 일러스트를 그 자리에서 바꿔 본다.
func refresh_pixel_look() -> void:
	_dress_banner()
	_scene_bg.rebuild()
	_weather_fx.setup(_scene_bg.current_env.get("weather", "clear"))
	for entry in _hero_nodes:
		var hero_node = _hero_char_nodes.get(entry["hero_id"])
		if is_instance_valid(hero_node) and hero_node.has_method("refresh_art"):
			hero_node.refresh_art()
			_fit_slot_to_art(entry, hero_node)
			if not TeamManager.is_alive(entry["hero_id"]):
				_play_pixel(hero_node, "death")
	for i in _enemy_char_nodes.size():
		var enemy_node = _enemy_char_nodes[i]
		if is_instance_valid(enemy_node) and enemy_node.has_method("refresh_art"):
			enemy_node.refresh_art()
			_fit_slot_to_art(_enemy_nodes[i], enemy_node)
			if not BattleManager.is_enemy_alive(i):
				_play_pixel(enemy_node, "death")
		_update_enemy_ui(i)
		var sig_box = _enemy_nodes[i].get("sig_icon")
		var enemy_res: Resource = BattleManager.get_enemy(i)
		if is_instance_valid(sig_box) and enemy_res != null:
			var fresh := _make_signature_texrect(enemy_res.get("mythology"), 28)
			if fresh != null:
				for old in sig_box.get_children():
					old.free()
				for part in fresh.get_children():
					part.reparent(sig_box, false)
				fresh.free()
	_refresh_all_hero_ui()
	_refresh_hud()
	_dress_hud_icons()
	for card in _card_buttons:
		if is_instance_valid(card):
			card.refresh()
	_on_active_powers_changed()
	for btn_name in ["SettingsButton", "CodexButton"]:
		var corner_btn := get_node_or_null(btn_name)
		if corner_btn != null:
			corner_btn.refresh_pixel_look()
	_refresh_turn_queue_widget()

func _refresh_all_hero_ui() -> void:
	for entry in _hero_nodes:
		if entry["hero_id"] != "":
			_update_hero_ui(entry["hero_id"])

func _play_hit_flash(node: Node2D) -> void:
	if node == null: return
	if node.has_method("flash"):
		node.flash(Color(1.0, 0.2, 0.2, 1.0), 0.18)

# ice 명중 시 타겟이 잠시 푸르게 얼어붙음 (HTML .target.frozen 필터 근사)
func _apply_frozen_tint(node: Node2D) -> void:
	if node == null: return
	var tw := node.create_tween()
	tw.tween_property(node, "modulate", Color(0.66, 0.82, 1.3), 0.15)
	tw.tween_interval(1.5)
	tw.tween_property(node, "modulate", Color(1, 1, 1), 0.45)

# fire 명중 시 타겟이 잠시 그을림 (HTML .target.scorched 근사) — 잔불 시간 동안 유지
func _apply_scorched_tint(node: Node2D) -> void:
	if node == null: return
	var tw := node.create_tween()
	tw.tween_property(node, "modulate", Color(0.55, 0.4, 0.32), 0.2)
	tw.tween_interval(1.5)
	tw.tween_property(node, "modulate", Color(1, 1, 1), 0.8)

# poison 명중 시 타겟이 잠시 독성 녹색으로 물듦 (HTML .target.poisoned 근사)
func _apply_poisoned_tint(node: Node2D) -> void:
	if node == null: return
	var tw := node.create_tween()
	tw.tween_property(node, "modulate", Color(0.72, 1.05, 0.55), 0.25)
	tw.tween_interval(2.0)
	tw.tween_property(node, "modulate", Color(1, 1, 1), 0.7)

# 디버프 적용 시 타겟이 잠시 칙칙하게 약화됨 (HTML .target.weakened 근사)
func _apply_weakened_tint(node: Node2D) -> void:
	if node == null: return
	var tw := node.create_tween()
	tw.tween_property(node, "modulate", Color(0.62, 0.55, 0.7), 0.25)
	tw.tween_interval(1.3)
	tw.tween_property(node, "modulate", Color(1, 1, 1), 0.7)

# 매혹 적용 시 타겟이 잠시 분홍빛으로 물듦 (HTML .target.charmed 근사)
func _apply_charmed_tint(node: Node2D) -> void:
	if node == null: return
	var tw := node.create_tween()
	tw.tween_property(node, "modulate", Color(1.25, 0.78, 1.05), 0.25)
	tw.tween_interval(1.5)
	tw.tween_property(node, "modulate", Color(1, 1, 1), 0.7)

# 상태이상(디버프/매혹) VFX 발동 — 같은 타겟·종류 연속 적용은 0.5초 디바운스
func _spawn_status_vfx(target: String, kind: String, beam_script: GDScript, sfx: String) -> void:
	var cd_key := target + "/" + kind
	var now := Time.get_ticks_msec()
	if now - int(_status_vfx_cd.get(cd_key, 0)) < 500:
		return
	_status_vfx_cd[cd_key] = now
	var char_node: Node2D = null
	if target.begins_with("enemy_"):
		var idx := target.substr(6).to_int()
		char_node = _enemy_char_nodes[idx] if idx < _enemy_char_nodes.size() else null
	else:
		char_node = _hero_char_nodes.get(target)
	if char_node == null:
		return
	var target_pos: Vector2 = char_node.global_position
	var fx: Node2D = beam_script.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_shake()
		AudioManager.play_sfx(sfx)
	)
	fx.play(_resolve_caster_pos(BattleManager._vfx_caster, target_pos), target_pos)
	if kind == "hex":
		_apply_weakened_tint(char_node)
	elif kind == "charm":
		_apply_charmed_tint(char_node)

func _play_status_flash(node: Node2D, status_color: Color) -> void:
	if node == null: return
	if node.has_method("flash"):
		node.flash(Color(status_color.r, status_color.g, status_color.b, 0.85), 0.45)

func _play_hit_shake(node: Node2D, amount: int, direction: int = -1) -> void:
	# direction: -1 = 영웅 (좌측으로 밀림), +1 = 몬스터 (우측으로 밀림 — 영웅이 친 방향)
	if node == null or amount <= 0: return
	if node.has_meta("_shake_tween"):
		var prev: Tween = node.get_meta("_shake_tween")
		if prev and prev.is_valid():
			prev.kill()
			node.position = node.get_meta("_shake_orig_pos") if node.has_meta("_shake_orig_pos") else node.position
	var mag: float = 6.0
	if amount >= 100: mag = 20.0
	elif amount >= 30: mag = 12.0
	var orig: Vector2 = node.position
	node.set_meta("_shake_orig_pos", orig)
	var dir: float = float(sign(direction)) if direction != 0 else -1.0
	var tw := create_tween()
	tw.tween_property(node, "position", orig + Vector2(mag * dir, 0), 0.04)
	tw.tween_property(node, "position", orig + Vector2(-mag * 0.7 * dir, 0), 0.06)
	tw.tween_property(node, "position", orig + Vector2(mag * 0.4 * dir, 0), 0.06)
	tw.tween_property(node, "position", orig, 0.08)
	node.set_meta("_shake_tween", tw)


# 상태 이름·방어 popup 은 번역문이라 한글·한자·키릴 문자가 온다. Cinzel 에 없는 글자는 Noto 로 넘긴다.
var _popup_font: Font = null
var _popup_main_ls: Dictionary = {}  # font_size → 메인 LabelSettings
# 글로우 halo — outline 크기별 캐시. "{size}_{outline}" → LabelSettings
var _popup_halo_ls: Dictionary = {}

func _get_popup_font() -> Font:
	if _popup_font == null:
		_popup_font = SacredTheme._make_font("Cinzel-Bold.ttf")
	return _popup_font

func _get_popup_main_ls(font_size: int) -> LabelSettings:
	if not _popup_main_ls.has(font_size):
		var ls := LabelSettings.new()
		ls.font = _get_popup_font()
		ls.font_size = font_size
		_popup_main_ls[font_size] = ls
	return _popup_main_ls[font_size]

# halo Label 의 LabelSettings — outline 만으로 글자 윤곽 글로우 (font_color 는 modulate 로 조절)
func _get_popup_halo_ls(font_size: int, outline_size: int, color: Color) -> LabelSettings:
	var key := "%d_%d_%08x" % [font_size, outline_size, color.to_rgba32()]
	if not _popup_halo_ls.has(key):
		var ls := LabelSettings.new()
		ls.font = _get_popup_font()
		ls.font_size = font_size
		# font 자체는 거의 안 보이게 (alpha 0) — outline 만 표시
		ls.font_color = Color(color.r, color.g, color.b, 0.0)
		ls.outline_color = color
		ls.outline_size = outline_size
		_popup_halo_ls[key] = ls
	return _popup_halo_ls[key]

# 본 글씨는 거의 흰색 — 타입 색 15% 만 섞음
func _popup_text_color(color: Color) -> Color:
	return Color.WHITE.lerp(color, 0.15)

# halo 레이어 N장 — 각 outline 점점 작게, alpha 점점 진하게 → 글자 윤곽 부드러운 글로우
const _POPUP_HALO_LAYERS := [
	{"outline": 48, "alpha": 0.05},
	{"outline": 36, "alpha": 0.08},
	{"outline": 26, "alpha": 0.13},
	{"outline": 18, "alpha": 0.20},
	{"outline": 11, "alpha": 0.28},
	{"outline":  6, "alpha": 0.40},
]

func _popup_main_label(container: Node2D, text: String, font_size: int) -> Label:
	var lbl: Label
	if PixelSprite.enabled:
		lbl = Label.new()
		lbl.text = text
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", font_size)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_outline_color", container.get_meta("edge"))
		BattleDots.attach_text(lbl, false, true)
	else:
		lbl = Label.new()
		lbl.text = text
		lbl.label_settings = _get_popup_main_ls(font_size)
	container.add_child(lbl)
	lbl.reset_size()
	lbl.position = -lbl.size * lbl.scale / 2.0
	return lbl

func _add_popup_halo(container: Node2D, text: String, font_size: int, color: Color) -> void:
	if PixelSprite.enabled:
		container.set_meta("edge", color.darkened(0.7))  # 번지는 빛 대신 한 점 외곽선
		return
	for layer in _POPUP_HALO_LAYERS:
		var halo := Label.new()
		halo.text = text
		halo.label_settings = _get_popup_halo_ls(font_size, layer["outline"], color)
		halo.modulate.a = layer["alpha"]
		container.add_child(halo)
		halo.reset_size()
		halo.position = -halo.size / 2.0

# [표시 이름 번역 키, 색(VFX HTML 톤 — 채도 낮춤 + 밝기 ↑), 글자 크기(선택)]
# 상태가 걸리는 순간의 몸동작. 나머지(병사 수 등)는 동작이 없다.
const _STATUS_MOTION := {
	"strength": "buff", "morale": "buff", "speed_bonus": "buff", "counter_block": "buff", "counter_pending": "buff", "double_action": "buff",
	"weak": "debuff", "vulnerable": "debuff", "poison": "debuff", "charm": "debuff", "enthrall": "debuff", "taunt": "debuff",
	"speed_penalty": "debuff", "stun": "debuff", "heal_block": "debuff", "silence": "debuff",
}

const _STATUS_POPUP_INFO := {
	"weak":          ["status.weak.name",          Color(0.561, 0.702, 0.612)], # #8fb39c  약화 VFX 색 (병든 sage)
	"vulnerable":    ["status.vulnerable.name",    Color(0.851, 0.290, 0.314)], # #d94a50  취약 VFX 색 (핏빛 적)
	"poison":        ["status.poison.name",        Color(0.71, 1.00, 0.35)],   # rgba(180,255,90)  라임
	"strength":      ["status.strength.name",      Color(1.00, 0.92, 0.62)],   # rgba(255,235,160) 따뜻한 골드
	"charm":         ["status.charm.name",         Color(1.00, 0.60, 0.85)],   # rgba(255,153,217) 로즈핑크
	"enthrall":      ["status.enthrall.name",    Color(1.00, 0.30, 0.34)],   # rgba(255,77,87) 붉은 적색 — 매혹 폭주
	"taunt":         ["status.taunt.name",         Color(1.00, 0.62, 0.32)],   # rgba(255,158,82)  코랄
	"morale":        ["status.morale.name",        Color(1.00, 0.95, 0.65)],   # rgba(255,242,166) 옅은 골드
	"counter_block": ["status.counter_block.name", Color(0.60, 0.85, 1.00)],   # rgba(153,217,255) 부드러운 하늘
	"speed_bonus":   ["status.speed_bonus.name",         Color(0.55, 0.88, 1.00)],   # rgba(140,225,255) 부드러운 청록 (가속)
	"speed_penalty": ["status.speed_penalty.name",          Color(0.65, 0.72, 0.85)],   # rgba(166,184,217) 차분한 청회 (둔화)
	"stun":          ["status.stun.name",         Color(1.00, 0.85, 0.45), 64],  # rgba(255,217,115) 부드러운 황금 — 강조 큰 폰트
	"tokens":        ["status.tokens.name",      Color(0.85, 0.78, 1.00)],   # rgba(217,199,255) 부드러운 라일락 (소환)
	"counter_pending": ["status.counter_pending.name", Color(1.00, 0.85, 0.30)], # rgba(255,217,77)  황금 — 카운터 대기
	"double_action": ["status.double_action.name", Color(1.00, 0.82, 0.40)],   # rgba(255,209,102) 풍부한 골드 — 2회 행동
	"heal_block":    ["status.heal_block.name",    Color(1.00, 0.45, 0.55)],   # rgba(255,115,140) 강한 핑크 — 회복 차단
	"silence":       ["status.silence.name",       Color(0.65, 0.70, 0.90)],   # rgba(166,179,230) 차분한 보라 — 침묵
}

# 강력 CC — 부여 시점에 머리 위 큰 popup (상태 이름 + "!"). stacks 증가 시만 발동.
const _STRONG_CC_LABELS := {
	"taunt":      "status.taunt.name",
	"silence":    "status.silence.name",
	"heal_block": "status.heal_block.name",
}
var _strong_cc_prev_stacks: Dictionary = {}  # key: "target:status", value: int

func _spawn_popup(base_pos: Vector2, text: String, color: Color, font_size: int, stack_key: String) -> void:
	var count: int = _popup_stack.get(stack_key, 0)
	_popup_stack[stack_key] = count + 1
	var tint: Color = _popup_text_color(color)
	var container := Node2D.new()
	container.z_index = 1800  # popup — 호버 카드(1700) 위, 토스트(2000) 아래
	add_child(container)
	# 글로우 halo — N장 outline 겹침 (글자 윤곽 부드럽게 퍼짐)
	_add_popup_halo(container, text, font_size, color)
	# 메인 Label — 흰 톤 + 작은 outline
	var lbl := _popup_main_label(container, text, font_size)
	lbl.modulate = tint * 1.4
	# 위치 — base_pos 를 중심으로
	var spawn_pos := Vector2(base_pos.x + randf_range(-15.0, 15.0), base_pos.y + count * 32.0)
	container.position = spawn_pos
	container.scale = Vector2.ZERO
	# scale punch + 등장 하이라이트 + 부동/페이드 (모두 container 의 property)
	var tw := create_tween()
	tw.tween_property(container, "scale", Vector2(1.3, 1.3), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(container, "scale", Vector2(1.0, 1.0), 0.12)
	tw.chain().set_parallel(true)
	tw.tween_property(lbl, "modulate", tint, 0.18)
	tw.tween_property(container, "position:y", spawn_pos.y - 60.0, 1.05)
	tw.tween_property(container, "modulate:a", 0.0, 1.05)
	tw.chain().tween_callback(func() -> void:
		container.queue_free()
		_popup_stack[stack_key] = max(0, _popup_stack.get(stack_key, 1) - 1)
	)

func _spawn_damage_popup(world_pos: Vector2, amount: int, fully_blocked: bool, stack_key: String) -> void:
	if fully_blocked:
		_spawn_popup(world_pos, tr("keyword.block"), Color(0.55, 0.78, 1.00), 36, stack_key)   # rgba(140,200,255)
		AudioManager.play_sfx("block_hit")  # 데미지 완전 차단 — 방패 막기 SFX (방어도 획득 SFX "block" 과 별개)
	else:
		_spawn_popup(world_pos, str(amount), Color(1.00, 0.31, 0.31), 36, stack_key)  # rgba(255,80,80)

func _spawn_heal_popup(world_pos: Vector2, amount: int, stack_key: String) -> void:
	_spawn_popup(world_pos, "+" + str(amount), Color(0.71, 1.00, 0.35), 36, stack_key)  # rgba(180,255,90) lime

func _spawn_status_popup(world_pos: Vector2, status_type: String, stack_key: String) -> void:
	if not _STATUS_POPUP_INFO.has(status_type):
		return
	var info: Array = _STATUS_POPUP_INFO[status_type]
	var count: int = _popup_stack.get(stack_key, 0)
	_popup_stack[stack_key] = count + 1
	var status_color: Color = info[1]
	var tint: Color = _popup_text_color(status_color)
	var container := Node2D.new()
	container.z_index = 1800  # popup — 호버 카드(1700) 위, 토스트(2000) 아래
	add_child(container)
	var fsize: int = int(info[2]) if info.size() >= 3 else 32
	var text: String = tr(info[0]) + ("!" if status_type == "stun" else "")
	_add_popup_halo(container, text, fsize, status_color)
	var lbl := _popup_main_label(container, text, fsize)
	lbl.modulate = tint * 1.4
	var spawn_pos := Vector2(world_pos.x + randf_range(-15.0, 15.0), world_pos.y + count * 32.0)
	container.position = spawn_pos
	container.scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(container, "scale", Vector2(1.3, 1.3), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(container, "scale", Vector2(1.0, 1.0), 0.12)
	tw.chain().set_parallel(true)
	tw.tween_property(lbl, "modulate", tint, 0.18)
	tw.tween_property(container, "position:y", spawn_pos.y - 55.0, 1.05)
	tw.tween_property(container, "modulate:a", 0.0, 1.05)
	tw.chain().tween_callback(func() -> void:
		container.queue_free()
		_popup_stack[stack_key] = max(0, _popup_stack.get(stack_key, 1) - 1)
	)

func _start_target_bloom(panel: ColorRect, bloom_color: Color) -> void:
	var host: Control = panel.get_meta("brackets")
	host.visible = true
	var panel_center := host.size * 0.5
	for child in host.get_children():
		if not child.get_meta("_corner_bracket", false):
			continue
		var br: ColorRect = child
		var is_h: bool = br.size.x > br.size.y
		var dir := ((br.position + br.size * 0.5) - panel_center).normalized()
		var orig_pos := br.position
		br.pivot_offset = br.size * 0.5
		br.set_meta("_bloom_orig_pos", orig_pos)
		# 색 깜빡임: 원래 brass 색 ↔ 타겟 색
		var tw_c := br.create_tween().set_loops()
		tw_c.tween_property(br, "modulate", bloom_color, 0.35).set_trans(Tween.TRANS_SINE)
		tw_c.tween_property(br, "modulate", Color.WHITE,  0.35).set_trans(Tween.TRANS_SINE)
		br.set_meta("_bloom_tween_c", tw_c)
		# 간격 진동: 코너 바깥으로 5px 왕복
		if PixelSprite.enabled:  # 두 점씩 끊어 벌린다. 굵기는 그대로
			var side := Vector2(signf(dir.x), signf(dir.y)) * 2.0
			var tw_px := br.create_tween().set_loops()
			for step: float in [1.0, 2.0, 3.0, 2.0, 1.0, 0.0]:
				tw_px.tween_property(br, "position", orig_pos + side * step, 0.0)
				tw_px.tween_interval(0.7 / 6.0)
			br.set_meta("_bloom_tween_p", tw_px)
			continue
		var tw_p := br.create_tween().set_loops()
		tw_p.tween_property(br, "position", orig_pos + dir * 5.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw_p.tween_property(br, "position", orig_pos,              0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		br.set_meta("_bloom_tween_p", tw_p)
		# 두께 2배 진동: H-bar는 y축, V-bar는 x축으로 scale
		var fat_scale := Vector2(1.0, 3.0) if is_h else Vector2(3.0, 1.0)
		var tw_s := br.create_tween().set_loops()
		tw_s.tween_property(br, "scale", fat_scale,      0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw_s.tween_property(br, "scale", Vector2.ONE,    0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		br.set_meta("_bloom_tween_s", tw_s)

func _stop_target_bloom(panel: ColorRect) -> void:
	var host: Control = panel.get_meta("brackets")
	host.visible = not host.get_meta("target_only", false)
	for child in host.get_children():
		if not child.get_meta("_corner_bracket", false):
			continue
		var br: ColorRect = child
		for key in ["_bloom_tween_c", "_bloom_tween_p", "_bloom_tween_s"]:
			if br.has_meta(key):
				var tw: Tween = br.get_meta(key)
				if tw and tw.is_valid(): tw.kill()
				br.remove_meta(key)
		br.modulate = Color.WHITE
		br.scale = Vector2.ONE
		if br.has_meta("_bloom_orig_pos"):
			br.position = br.get_meta("_bloom_orig_pos")
			br.remove_meta("_bloom_orig_pos")


const _VFX_SCENES: Dictionary = {
	"slash":      preload("res://scenes/vfx/slash_particle.tscn"),
	# curse 는 _caster_beam_script 에서 debuff_hex 빔으로 처리
}
const _VFX_DEFAULT: PackedScene = preload("res://scenes/vfx/default_particle.tscn")
# lightning/ice/fire/poison/projectile/explosive은 시전자→타겟 빔 타입 — 별도 경로 (_spawn_caster_beam)
const _VFX_LIGHTNING_BEAM := preload("res://scenes/vfx/lightning_beam_gpu.gd")
const _VFX_ICE_SHARDS := preload("res://scenes/vfx/ice_shards_gpu.gd")
const _VFX_FIRE_BLAST := preload("res://scenes/vfx/fire_blast_gpu.gd")
const _VFX_POISON_SPLASH := preload("res://scenes/vfx/poison_splash_gpu.gd")
const _VFX_ACID_SPRAY := preload("res://scenes/vfx/acid_spray_gpu.gd")
const _VFX_NEEDLE_STING := preload("res://scenes/vfx/needle_sting_gpu.gd")
const _VFX_BITE_ATTACK := preload("res://scenes/vfx/bite_attack_gpu.gd")
const _VFX_CLAW_ATTACK := preload("res://scenes/vfx/claw_attack_gpu.gd")
const _VFX_ARROW_SHOT := preload("res://scenes/vfx/arrow_shot_gpu.gd")
const _VFX_EXPLOSION_BLAST := preload("res://scenes/vfx/explosion_blast_gpu.gd")
const _VFX_BLUNT_SMASH := preload("res://scenes/vfx/blunt_smash_gpu.gd")
const _VFX_BULLET_SHOT := preload("res://scenes/vfx/bullet_shot_gpu.gd")
const _VFX_HOLY_STRIKE := preload("res://scenes/vfx/holy_strike_gpu.gd")
const _VFX_HOLY_SLASH := preload("res://scenes/vfx/holy_slash_gpu.gd")
const _VFX_HOLY_ARROW := preload("res://scenes/vfx/holy_arrow_gpu.gd")
const _VFX_HOLY_FIRE := preload("res://scenes/vfx/holy_fire_gpu.gd")
const _VFX_HOLY_BLUNT := preload("res://scenes/vfx/holy_blunt_gpu.gd")
# 사망/부활 VFX — 빔이 아니라 대상 위치에서만 발동
const _VFX_DEATH_DISSOLVE := preload("res://scenes/vfx/death_dissolve_gpu.gd")
const _VFX_REVIVE_BLESSING := preload("res://scenes/vfx/revive_blessing_gpu.gd")
# slash 명중 시 기존 베기 파티클에 더해 발동하는 피 분출
const _VFX_BLOOD_SPRAY := preload("res://scenes/vfx/blood_spray.gd")
const _VFX_DEBUFF_HEX := preload("res://scenes/vfx/debuff_hex_gpu.gd")
const _VFX_VULNERABLE := preload("res://scenes/vfx/vulnerable_debuff_gpu.gd")
const _VFX_WEAKEN := preload("res://scenes/vfx/weaken_debuff_gpu.gd")
const _VFX_CHARM_KISS := preload("res://scenes/vfx/charm_kiss_gpu.gd")
const _VFX_INFATUATION := preload("res://scenes/vfx/infatuation_gpu.gd")
const _VFX_POISON_TICK := preload("res://scenes/vfx/poison_tick_gpu.gd")
const _VFX_HEAL_BLESSING := preload("res://scenes/vfx/heal_blessing_gpu.gd")
const _VFX_HOLY_BUFF := preload("res://scenes/vfx/holy_buff_gpu.gd")
const _VFX_WARRIOR_BUFF := preload("res://scenes/vfx/warrior_buff_gpu.gd")
const _VFX_BLOCK: PackedScene = preload("res://scenes/vfx/block_particle.tscn")
const _VFX_DEFENSE_BUFF := preload("res://scenes/vfx/defense_buff.gd")
const _VFX_SUMMON_BURST := preload("res://scenes/vfx/summon_burst_gpu.gd")
const _VFX_STUN_STARS := preload("res://scenes/vfx/stun_stars.gd")
const _VFX_ENTHRALL_AURA := preload("res://scenes/vfx/enthrall_aura.gd")
const _VFX_POWER_UP := preload("res://scenes/vfx/power_up_gpu.gd")
const _VFX_SUMMON_CIRCLE := preload("res://scenes/vfx/summon_circle_gpu.gd")
const _VFX_SPEED_BUFF := preload("res://scenes/vfx/speed_buff_gpu.gd")
const _VFX_SLOW_DEBUFF := preload("res://scenes/vfx/slow_debuff_gpu.gd")
const _VFX_TARGET_MARKING := preload("res://scenes/vfx/target_marking_gpu.gd")
const _VFX_MIMIC := preload("res://scenes/vfx/mimic_gpu.gd")
const _VFX_SACRIFICE := preload("res://scenes/vfx/sacrifice_gpu.gd")
const _VFX_COUNTER_PREPARE := preload("res://scenes/vfx/counter_prepare.gd")
const _VFX_STEAL_CARD := preload("res://scenes/vfx/steal_card_gpu.gd")
const _VFX_PURGE_STATUS := preload("res://scenes/vfx/purge_status_gpu.gd")
const _VFX_DISPEL := preload("res://scenes/vfx/dispel_gpu.gd")
const _VFX_FORM_CHANGE := preload("res://scenes/vfx/form_change_gpu.gd")
const _VFX_COUNTER := preload("res://scenes/vfx/counter_gpu.gd")
const _VFX_MORALE_BOOST := preload("res://scenes/vfx/morale_boost_gpu.gd")
const _VFX_PREPARE := preload("res://scenes/vfx/prepare.gd")
const _VFX_BOSS_PHASE := preload("res://scenes/vfx/boss_phase_changed_gpu.gd")
const _VFX_MONSTER_PHASE := preload("res://scenes/vfx/monster_phase_changed_gpu.gd")
const _VFX_SIG_HUBRIS := preload("res://scenes/vfx/sig_hubris_gpu.gd")
const _VFX_SIG_RAGNAROK := preload("res://scenes/vfx/sig_ragnarok_gpu.gd")
const _VFX_SIG_KARMA := preload("res://scenes/vfx/sig_karma_gpu.gd")
const _VFX_SIG_YIN_YANG := preload("res://scenes/vfx/sig_yin_yang.gd")
const _VFX_SIG_EGYPTIAN_CURSE := preload("res://scenes/vfx/sig_egyptian_curse.gd")
const _VFX_SIG_KEKKAI := preload("res://scenes/vfx/sig_kekkai.gd")
const _VFX_TAUNT := preload("res://scenes/vfx/taunt.gd")
const _VFX_CARD_EXHAUST := preload("res://scenes/vfx/card_exhaust_gpu.gd")
const _VFX_BOSS_DEATH := preload("res://scenes/vfx/boss_death_gpu.gd")
const _VFX_LIFE_DRAIN := preload("res://scenes/vfx/life_drain_gpu.gd")

# lightning으로 죽는 적/영웅 — 사망 연출을 빔 임팩트 시점까지 지연하기 위한 빔 참조
# key: "enemy_%d" 또는 hero_id → lightning_beam 인스턴스
var _lit_death_beam: Dictionary = {}

# 상태이상 VFX(디버프/매혹) — 같은 타겟·종류 연속 적용 시 중복 발동 방지
# key: "target/kind" → 마지막 발동 ticks_msec
var _status_vfx_cd: Dictionary = {}

func _spawn_self_particles(pos: Vector2, scene: PackedScene) -> void:
	var fx: Node2D = scene.instantiate()
	fx.autostart = false
	fx.repeat = false
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.global_position = pos
	fx.burst()
	var shield := fx.get_node_or_null("ShieldIcon")
	if shield:
		shield.play_shield()

func _spawn_impact_particles(pos: Vector2, amount: int, flipped: bool = false, dtype: String = "") -> void:
	if amount <= 0:
		return
	var scene: PackedScene = _VFX_SCENES.get(dtype, _VFX_DEFAULT)
	var fx: Node2D = scene.instantiate()
	if "autostart" in fx:
		fx.autostart = false
	if "repeat" in fx:
		fx.repeat = false
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.global_position = pos
	fx.scale.x = -1.0 if flipped else 1.0
	var slash_rot := randf_range(0.0, TAU)
	if dtype == "slash":
		fx.rotation = slash_rot
	_pixel_fx.adopt(fx)  # 애드온 스크립트라 _on_child_entered_vfx_track 이 못 알아본다
	fx.burst()
	AudioManager.play_sfx("impact_" + (dtype if dtype != "" else "default"))
	# slash는 기존 베기 파티클에 더해 피 분출을 추가로 발동 (베기 방향으로 분출)
	if dtype == "slash":
		_spawn_blood_spray(pos, slash_rot)

# slash 명중 시 피 분출 — 기존 slash_particle.tscn 과 별개로 추가 발동
func _spawn_blood_spray(pos: Vector2, dir_angle: float = INF) -> void:
	var fx := _VFX_BLOOD_SPRAY.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.play(pos, pos, dir_angle)

# ── 번개 빔 VFX (시전자→타겟) ──────────────────────────────
# caster: BattleManager._vfx_caster — int(적 인덱스) / String(hero_id) / null
func _resolve_caster_pos(caster, target_pos: Vector2) -> Vector2:
	if caster is int:
		if caster >= 0 and caster < _enemy_char_nodes.size():
			var n = _enemy_char_nodes[caster]
			if is_instance_valid(n):
				return n.global_position
	elif caster is String:
		var n = _hero_char_nodes.get(caster)
		if is_instance_valid(n):
			return n.global_position
	# 공격자 노드 무효 — 타겟 위쪽에서 내리꽂는 fallback
	return target_pos + Vector2(0.0, -350.0)

# 사망 VFX — 죽는 대상 위치에 핏물·재·영혼 분출
func _spawn_death_dissolve(pos: Vector2) -> void:
	var fx := _VFX_DEATH_DISSOLVE.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.set_ground_anchor(pos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET))
	fx.play(pos, pos)

# 보스 전용 사망 VFX — 거대 폭발 cinematic + 왕관 추락 + slate
func _spawn_boss_death(pos: Vector2, foot_pos: Vector2) -> void:
	var fx: Node2D = _VFX_BOSS_DEATH.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		_play_screen_shake()
		AudioManager.play_sfx("impact_explosive")
	)
	fx.play(pos, pos)

# 카드 EXHAUST VFX — 카드 노드 위에 burn sweep + 잿불 + 재 + EXHAUST stamp
func _spawn_card_exhaust_for(card: Resource) -> void:
	var card_node: Control = null
	for n in _card_buttons:
		if is_instance_valid(n) and n.get_meta("_card_res", null) == card:
			card_node = n
			break
	if card_node == null:
		return
	# 카드의 실제 변환(위치/회전/스케일) 추출 — 부채꼴 손패 회전 + hover 확대 반영
	var card_xf: Transform2D = card_node.get_global_transform_with_canvas()
	var pivot: Vector2 = card_node.pivot_offset
	if pivot == Vector2.ZERO:
		pivot = card_node.size * 0.5
	var center: Vector2 = card_xf * pivot
	var card_scale: Vector2 = card_xf.get_scale()
	var fx: Node2D = _VFX_CARD_EXHAUST.new()
	_ui_add(fx)  # CanvasLayer (카드와 같은 좌표계)
	_pixel_fx.adopt(fx)
	fx.z_index = 1600  # 카드 (1500+i) 위에 표시
	fx.position = center
	fx.rotation = card_xf.get_rotation()
	if fx.has_method("set_card_size"):
		fx.set_card_size(card_node.size * card_scale)
	AudioManager.play_sfx("card_exhaust")
	# play() 의 target_pos 를 fx 의 local 원점(0,0)으로 — fx.position/rotation 이 변환 처리
	fx.play(Vector2.ZERO, Vector2.ZERO)

# 부활 VFX — 부활 대상 위치에 빛기둥·고리·빛 입자
func _spawn_revive_blessing(pos: Vector2) -> void:
	var fx := _VFX_REVIVE_BLESSING.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.set_ground_anchor(pos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET))
	AudioManager.play_sfx("revive")
	fx.play(pos, pos)

# 회복 VFX — 회복 대상 위치에 나뭇잎·반짝임·고리·십자
# screen_effect 시점(차지 끝)에 heal SFX 발동
func _spawn_heal_blessing(pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx := _VFX_HEAL_BLESSING.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		AudioManager.play_sfx("heal")
	)
	fx.play(pos, pos)

# 신성 버프 VFX — Joan 의 POWER 카드 발동 시 시전자 위치에 룬링·빛기둥·황금 깃털
# "buff" SFX 자원 없음 → impact_divine 재활용 (신성·강력 톤)
func _spawn_holy_buff(pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx := _VFX_HOLY_BUFF.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("impact_divine")
	)
	fx.play(pos, pos)

# 전사 버프 VFX — Joan 외 영웅의 POWER 카드 발동 시 분노/주황 가시링·오라·잔불
# "buff" SFX 자원 없음 → impact_blunt 재활용 (분노·강한 충격 톤)
func _spawn_warrior_buff(pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx := _VFX_WARRIOR_BUFF.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("warrior_buff")
	)
	fx.play(pos, pos)

# 임팩트 위치를 약간 흔들어 두 발 이상의 VFX 가 같은 점에 겹치지 않게
func _impact_jitter() -> Vector2:
	return Vector2(randf_range(-20.0, 20.0), randf_range(-30.0, 30.0))

# 첫 살아있는 영웅의 char_node 좌표 — 단일 타겟 적 인텐트의 시각적 대표
func _first_living_hero_pos() -> Vector2:
	for entry in _hero_nodes:
		var hid: String = entry["hero_id"]
		if hid == "" or not TeamManager.is_alive(hid):
			continue
		var hnode: Node2D = _hero_char_nodes.get(hid)
		if hnode:
			return hnode.global_position
	return Vector2.ZERO

# 첫 살아있는 영웅의 발치 좌표 — egyptian_curse ground anchor 용
func _first_living_hero_foot() -> Vector2:
	for entry in _hero_nodes:
		var hid: String = entry["hero_id"]
		if hid == "" or not TeamManager.is_alive(hid):
			continue
		var hnode: Node2D = _hero_char_nodes.get(hid)
		if hnode:
			return _foot_pos(hnode)
	return Vector2.ZERO

# 모든 살아있는 영웅의 char_node 좌표
func _all_living_hero_positions() -> Array:
	var out: Array = []
	for entry in _hero_nodes:
		var hid: String = entry["hero_id"]
		if hid == "" or not TeamManager.is_alive(hid):
			continue
		var hnode: Node2D = _hero_char_nodes.get(hid)
		if hnode:
			out.append(hnode.global_position)
	return out

# 적 인텐트 차지 시작 — battle_manager 가 미리 결정한 target_hero_id 사용.
# VFX 의 screen_effect 시점이 데미지 시그널 emit 시점과 일치 (임팩트 동기화).
func _on_passive_buff_applied(enemy_index: int, status_type: String, _value: int) -> void:
	# phase_buffs / 시그너처 등 intent 외 자동 BUFF — warrior_buff/defense_buff VFX spawn.
	# spawn 함수 내부에서 fx.screen_effect.connect 로 vfx_impact_resolved emit — battle_manager 가 await 로 동기화.
	if enemy_index < 0 or enemy_index >= _enemy_char_nodes.size():
		BattleManager.vfx_impact_resolved.emit()  # 적 무효 → 즉시 resolve
		return
	var caster_node: Node2D = _enemy_char_nodes[enemy_index]
	if caster_node == null:
		BattleManager.vfx_impact_resolved.emit()
		return
	_play_pixel(caster_node, "cast")
	var caster_pos: Vector2 = caster_node.global_position
	var caster_foot: Vector2 = _foot_pos(caster_node)
	if status_type == "block":
		_spawn_defense_buff(caster_pos, caster_foot)
	elif status_type == "speed_bonus":
		_spawn_speed_buff(caster_pos, caster_foot)
	elif _is_holy_enemy(enemy_index):
		_spawn_holy_buff(caster_pos, caster_foot)
	else:
		_spawn_warrior_buff(caster_pos, caster_foot)

# 스턴 등으로 영웅 차례 자동 종료 — 토스트 + 머리 위 별 표시
func _on_hero_turn_skipped(hero_id: String) -> void:
	var hero_node: Node2D = _hero_char_nodes.get(hero_id)
	if hero_node:
		_spawn_stun_stars(hero_node.global_position)
	var hero_name: String = hero_id
	if TeamManager != null:
		var hero_res = TeamManager.get_hero(hero_id)
		if hero_res != null and hero_res.get("hero_name") != null:
			hero_name = tr(hero_res.hero_name)
	var toast := Label.new()
	toast.text = _trf("battle.toast.stunned", hero_name)
	toast.theme_type_variation = "TitleLabel"
	toast.add_theme_font_size_override("font_size", 28)
	toast.modulate = Color(1.0, 0.85, 0.3)
	toast.z_index = 2000
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast.position = Vector2(WINDOW_W / 2.0 - 250, TOAST_Y)
	toast.size = Vector2(500, 50)
	BattleDots.attach_text(toast)
	_ui_add(toast)  # 화면 가운데 알림 — 영웅 확대 때 밀리지 않게 UI 층에
	_stack_toast(toast)
	var tw := create_tween()
	tw.tween_property(toast, "modulate:a", 1.0, 0.225)
	tw.tween_interval(1.2)
	tw.tween_property(toast, "modulate:a", 0.0, 0.45)
	tw.tween_callback(toast.queue_free)

func _on_intent_vfx_start(enemy_index: int, intent: Resource, target_hero_id: String) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_char_nodes.size():
		return
	var caster_node: Node2D = _enemy_char_nodes[enemy_index]
	if caster_node == null:
		return
	var caster_pos: Vector2 = caster_node.global_position
	var caster_foot: Vector2 = _foot_pos(caster_node)
	var ir = BattleManager.IntentRes
	var sheet: String = caster_node.sheet_id() if caster_node.has_method("sheet_id") else ""
	var strong: bool = intent.action_type == ir.ActionType.ATTACK and BattleManager.is_heavy_intent(enemy_index, intent)
	var wait := 0.0  # 죽으면서 쓰는 행동은 쓰러지는 동작과 함께 이펙트만 나온다
	if BattleManager.is_enemy_alive(enemy_index):
		wait = _play_motion(caster_node, sheet, MotionPick.for_intent(sheet, intent, strong), MotionPick.intent_flight_key(sheet, intent), BattleManager.intent_impact_delay(intent), strong, _foe_target(intent, target_hero_id))
	var origin := _attack_origin(caster_node, -INF)
	if caster_node.get("pixel") != null and caster_node.pixel.tip().is_finite():
		origin = caster_node.pixel.tip()
		caster_pos = origin
	if wait > 0.0:
		BattleManager.motion_wait = wait
		await get_tree().create_timer(wait).timeout
		if not is_instance_valid(caster_node) or not BattleManager.is_enemy_alive(enemy_index):
			return
	match intent.action_type:
		ir.ActionType.ATTACK:
			var dtype: String = intent.vfx_type()
			if intent.target == ir.TargetType.ALL:
				for hpos in _all_living_hero_positions():
					_spawn_attack_beam_simple(dtype, origin, hpos + _impact_jitter(), hpos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET), caster_node)
			else:
				var hpos: Vector2 = _hero_pos_or_first(target_hero_id)
				if hpos != Vector2.ZERO:
					_spawn_attack_beam_simple(dtype, origin, hpos + _impact_jitter(), hpos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET), caster_node)
		ir.ActionType.BUFF:
			if intent.status_type == "block":
				_spawn_defense_buff(caster_pos, caster_foot)
			elif intent.status_type == "speed_bonus":
				_spawn_speed_buff(caster_pos, caster_foot)
			elif _is_holy_enemy(enemy_index):
				_spawn_holy_buff(caster_pos, caster_foot)
			else:
				_spawn_warrior_buff(caster_pos, caster_foot)
		ir.ActionType.DEBUFF:
			var stype: String = intent.status_type
			# speed_penalty 는 빔 VFX 가 아니라 발치 효과 — slow_debuff spawn 별도 처리
			if stype == "speed_penalty":
				if intent.target == ir.TargetType.ALL:
					for hpos in _all_living_hero_positions():
						_spawn_slow_debuff(hpos, hpos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET))
				else:
					var hpos2: Vector2 = _hero_pos_or_first(target_hero_id)
					if hpos2 != Vector2.ZERO:
						_spawn_slow_debuff(hpos2, hpos2 + Vector2(0.0, _CHAR_FOOT_Y_OFFSET))
			elif stype == "taunt":
				# 도발 — 시전 적 위치에 chest impact + 영웅 화살표 + stamp
				if intent.target == ir.TargetType.ALL:
					for hpos_t in _all_living_hero_positions():
						_spawn_taunt(caster_node.global_position, caster_foot, hpos_t)
				else:
					var thpos: Vector2 = _hero_pos_or_first(target_hero_id)
					_spawn_taunt(caster_node.global_position, caster_foot, thpos)
			elif intent.damage_type != "" and _caster_beam_script(intent.damage_type) != null:
				# DEBUFF 에 damage_type 지정 + 대응 빔 존재 → 그 공격 VFX 로 전달 (전갈류: poison 부여를 needle_sting 침으로).
				# 상태 적용은 vfx_impact_resolved 동기 → splash 경로와 동일.
				# 꼬리 침은 손이 아니라 몸에서 자란다.
				var from_body: bool = intent.damage_type == "needle_sting"
				var from: Vector2 = caster_node.global_position if from_body else caster_pos
				var holder: Node2D = null if from_body else caster_node
				if intent.target == ir.TargetType.ALL:
					for hpos in _all_living_hero_positions():
						_spawn_attack_beam_simple(intent.damage_type, from, hpos + _impact_jitter(), hpos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET), holder)
				else:
					var hpos: Vector2 = _hero_pos_or_first(target_hero_id)
					if hpos != Vector2.ZERO:
						_spawn_attack_beam_simple(intent.damage_type, from, hpos + _impact_jitter(), hpos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET), holder)
			else:
				var fx_script: GDScript = _debuff_script_for_status(stype)
				if fx_script:
					if intent.target == ir.TargetType.ALL:
						for hpos in _all_living_hero_positions():
							_spawn_debuff_beam_simple(fx_script, caster_pos, hpos, stype, hpos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET), caster_node)
					else:
						var hpos: Vector2 = _hero_pos_or_first(target_hero_id)
						if hpos != Vector2.ZERO:
							_spawn_debuff_beam_simple(fx_script, caster_pos, hpos, stype, hpos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET), caster_node)
		ir.ActionType.CHARGE_UP:
			_spawn_power_up(caster_pos, caster_foot)
		ir.ActionType.SUMMON:
			_spawn_summon_circle(caster_pos, caster_foot)
		ir.ActionType.DISPEL:
			# 적이 영웅 buff 제거 — caster(적) → target(영웅) hook tendril 3가닥
			# ALL 이면 살아있는 영웅 전체에 spawn, SINGLE 이면 1명
			if caster_pos == origin:
				caster_pos += Vector2(30.0, 20.0)  # dispel.gd 가 몸 가운데에서 손까지 더하는 거리를 미리 뺀다
			if intent.target == ir.TargetType.ALL:
				for hpos in _all_living_hero_positions():
					_spawn_dispel(caster_pos, hpos)
			else:
				var dh_pos: Vector2 = _hero_pos_or_first(target_hero_id)
				if dh_pos != Vector2.ZERO:
					_spawn_dispel(caster_pos, dh_pos)
		ir.ActionType.FORM_SWITCH:
			# 폼 전환 — 시전자(적) 자기 위치에 변환 VFX (charge → shatter → reveal)
			_spawn_form_change(caster_pos, caster_foot)
		ir.ActionType.WARD:
			# 1턴 무적 — defense_buff 재사용 + 청록 modulate (BUFF.block 파랑과 구분)
			_spawn_ward_dome(caster_pos, caster_foot)
		ir.ActionType.MARK_TARGET:
			# 영웅 1명 마킹 — target_hero_id 위치에 reticle + bracket + mark glyph
			var mt_pos: Vector2 = _hero_pos_or_first(target_hero_id)
			if mt_pos != Vector2.ZERO:
				_spawn_target_marking(caster_pos, mt_pos, mt_pos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET), caster_node)
		ir.ActionType.MIMIC:
			# 영웅(반사 원본) ↔ 적(시전자) 사이 mirror arc + ripple + 황동 burst
			var mim_pos: Vector2 = _hero_pos_or_first(target_hero_id)
			if mim_pos != Vector2.ZERO:
				_spawn_mimic(caster_pos, mim_pos, mim_pos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET))
		ir.ActionType.SACRIFICE:
			# 자해 강화 — 시전자(적) 위치에 자해 VFX
			_spawn_sacrifice(caster_pos, caster_foot)
		ir.ActionType.COUNTER_PREPARE:
			# 반사 준비 — 시전자(적) 위치에 hex shield 조립 VFX
			_spawn_counter_prepare(caster_pos, caster_foot)
		ir.ActionType.SPECIAL:
			# remove_card variant 만 steal_card VFX (영웅 ↔ 적)
			var sp_v: String = intent.status_type
			if sp_v == "" or sp_v == "weak" or sp_v == "remove_card":
				var st_pos: Vector2 = _first_living_hero_pos()
				if st_pos != Vector2.ZERO:
					_spawn_steal_card(caster_pos, st_pos)
		ir.ActionType.PREPARE:
			# 효과 없는 빈 턴 — 절제된 차분 VFX (가슴 orb + 발치 ring + 머리 위 glyph)
			_spawn_prepare(caster_pos, caster_foot)
		ir.ActionType.HEAL_ALLY:
			# 동료 1마리 회복 — 가장 HP 낮은 적 위치에 heal_blessing
			var ally_idx: int = EnemyInteractionSystem.pick_lowest_hp_ally(BattleManager, enemy_index)
			if ally_idx >= 0 and ally_idx < _enemy_char_nodes.size():
				var ally_node: Node2D = _enemy_char_nodes[ally_idx]
				if ally_node:
					_spawn_heal_blessing(ally_node.global_position, _foot_pos(ally_node))
		ir.ActionType.BUFF_ALLY:
			# 동료 1마리 강화 — status_type=="block" 이면 defense_buff, 그 외 warrior_buff
			var b_ally_idx: int = EnemyInteractionSystem.pick_lowest_hp_ally(BattleManager, enemy_index) if intent.target == ir.TargetType.LOWEST_HP else EnemyInteractionSystem.pick_random_ally(BattleManager, enemy_index)
			if b_ally_idx >= 0 and b_ally_idx < _enemy_char_nodes.size():
				var b_ally_node: Node2D = _enemy_char_nodes[b_ally_idx]
				if b_ally_node:
					var b_foot: Vector2 = _foot_pos(b_ally_node)
					if intent.status_type == "block":
						_spawn_defense_buff(b_ally_node.global_position, b_foot)
					else:
						_spawn_warrior_buff(b_ally_node.global_position, b_foot)

# 독 DoT tick — 가스 VFX + impact_poison SFX
func _on_poison_tick(target: String, _amount: int) -> void:
	var pos: Vector2 = Vector2.ZERO
	if target.begins_with("enemy_"):
		var idx: int = target.substr(6).to_int()
		if idx >= 0 and idx < _enemy_char_nodes.size() and _enemy_char_nodes[idx]:
			pos = _enemy_char_nodes[idx].global_position
	else:
		var hnode: Node2D = _hero_char_nodes.get(target)
		if hnode:
			pos = hnode.global_position
	if pos == Vector2.ZERO:
		return
	var fx := _VFX_POISON_TICK.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.set_ground_anchor(pos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET))
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		AudioManager.play_sfx("impact_poison")
	)
	fx.play(pos, pos)

# target_hero_id 의 영웅 좌표 — 사망/미지정 시 첫 살아있는 영웅 fallback
func _hero_pos_or_first(hero_id: String) -> Vector2:
	if hero_id != "":
		var node: Node2D = _hero_char_nodes.get(hero_id)
		if node and TeamManager.is_alive(hero_id):
			return node.global_position
	return _first_living_hero_pos()

# 영웅 카드 차지 시작 — battle_manager 가 차지 끝나기까지 await 후 효과 적용.
func _on_card_vfx_start(card: Resource, target_enemy_index: int, target_hero_id: String) -> void:
	var owner_id: String = card.get("owner_id") if card.get("owner_id") != null else ""
	var owner_node: Node2D = _hero_char_nodes.get(owner_id)
	if owner_node == null:
		return
	var caster_pos: Vector2 = owner_node.global_position
	var caster_foot: Vector2 = _foot_pos(owner_node)
	var dtype := MotionPick.card_damage_type(card)
	var wait := _play_motion(owner_node, owner_id, MotionPick.for_card(owner_id, card), MotionPick.flight_key(card), BattleManager.card_impact_delay(card, target_enemy_index), MotionPick.is_strong(card), _rush_target(card, target_enemy_index))
	var origin := _attack_origin(owner_node, INF)  # 적은 늘 오른쪽에 선다
	var take: int = owner_node.pixel.take if owner_node.get("pixel") != null else 0
	if wait > 0.0:
		BattleManager.motion_wait = wait
		_card_motions += 1
		await get_tree().create_timer(wait).timeout
		_card_motions -= 1
	# 카드의 모든 effect 에 대해 적절한 VFX 시작 — 단, 같은 효과군은 한 번만 표시.
	# damage_type 이 명시된 effect 는 모두 ATTACK 처리 (CONDITIONAL_DMG, DAMAGE_PER_*, SACRIFICE_PAYOFF 등)
	# 효과 적용/폰트 동기화는 battle_manager._apply_card_effects 가 VFX 그룹별 impact 시점에 맞춰 처리.
	# 여러 효과군 (예: BUFF + DEBUFF) 은 순차 spawn — VFX 사이 짧은 delay.
	var _VFX_STEP_DELAY: float = BattleManager.VFX_STEP_DELAY
	var _vfx_spawn_count: int = 0
	var did_attack: bool = false   # ATTACK 빔 한 번만 (모래폭풍 = DMG ALL curse + WEAK ALL → 빔 중복 방지)
	var did_buff: bool = false     # POWER 버프 한 번만
	var did_self_aoe: bool = false # heal/block 한 번만
	var did_debuff: bool = false   # 디버프 빔 한 번만 (ATTACK 이 이미 있으면 status 추가 표시 안 함)
	for effect in card.effects:
		var spawned_this: bool = false
		if effect.damage_type != "":
			if did_attack:
				continue
			did_attack = true
			# ATTACK 이 발동되면 같은 카드의 status 빔(weak/vulnerable 등)은 중복으로 안 띄움
			did_debuff = true
			spawned_this = true
			dtype = effect.vfx_type()
			if effect.target == "ALL":
				for i in range(_enemy_char_nodes.size()):
					if BattleManager.is_enemy_alive(i) and _enemy_char_nodes[i]:
						_spawn_attack_beam_simple(dtype, origin, _enemy_char_nodes[i].global_position + _impact_jitter(), _foot_pos(_enemy_char_nodes[i]), _still_acting(owner_node, take))
			elif target_enemy_index >= 0 and target_enemy_index < _enemy_char_nodes.size() and BattleManager.is_enemy_alive(target_enemy_index):
				_spawn_attack_beam_simple(dtype, origin, _enemy_char_nodes[target_enemy_index].global_position + _impact_jitter(), _foot_pos(_enemy_char_nodes[target_enemy_index]), _still_acting(owner_node, take))
		else:
			var et = effect.effect_type
			if et == EffectResource.EffectType.APPLY_STATUS:
				if effect.status_type.begins_with("power."):
					if not did_buff:
						if owner_id == "joan_of_arc":
							_spawn_holy_buff(caster_pos, caster_foot)
						else:
							_spawn_warrior_buff(caster_pos, caster_foot)
						did_buff = true
						spawned_this = true
				else:
					# 자신 강화 (strength 등 SELF 타깃 버프) — 적 디버프 빔이 아닌 시전자 버프 VFX
					if effect.target == "SELF":
						if not did_buff:
							if owner_id == "joan_of_arc":
								_spawn_holy_buff(caster_pos, caster_foot)
							else:
								_spawn_warrior_buff(caster_pos, caster_foot)
							did_buff = true
							spawned_this = true
					# 도발 — 시전 영웅(caster_pos) 에서 chest impact + 영웅→적 화살표
					elif effect.status_type == "taunt":
						if not did_debuff:
							did_debuff = true
							spawned_this = true
							if effect.target == "ALL":
								for i in range(_enemy_char_nodes.size()):
									if BattleManager.is_enemy_alive(i) and _enemy_char_nodes[i]:
										_spawn_taunt(caster_pos, caster_foot, _enemy_char_nodes[i].global_position)
							elif target_enemy_index >= 0 and target_enemy_index < _enemy_char_nodes.size() and BattleManager.is_enemy_alive(target_enemy_index):
								_spawn_taunt(caster_pos, caster_foot, _enemy_char_nodes[target_enemy_index].global_position)
					elif not did_debuff:
						var fx_script: GDScript = _debuff_script_for_status(effect.status_type)
						if fx_script:
							did_debuff = true
							spawned_this = true
							if effect.target == "ALL":
								for i in range(_enemy_char_nodes.size()):
									if BattleManager.is_enemy_alive(i) and _enemy_char_nodes[i]:
										_spawn_debuff_beam_simple(fx_script, caster_pos, _enemy_char_nodes[i].global_position, effect.status_type, _foot_pos(_enemy_char_nodes[i]), _still_acting(owner_node, take))
							elif target_enemy_index >= 0 and target_enemy_index < _enemy_char_nodes.size() and BattleManager.is_enemy_alive(target_enemy_index):
								_spawn_debuff_beam_simple(fx_script, caster_pos, _enemy_char_nodes[target_enemy_index].global_position, effect.status_type, _foot_pos(_enemy_char_nodes[target_enemy_index]), _still_acting(owner_node, take))
			elif et == EffectResource.EffectType.MARK_ENEMY:
				# 마킹 — 시전 영웅(caster) → 적(target) 방향 target_marking VFX 재활용
				if target_enemy_index >= 0 and target_enemy_index < _enemy_char_nodes.size() and BattleManager.is_enemy_alive(target_enemy_index):
					var _me_pos: Vector2 = _enemy_char_nodes[target_enemy_index].global_position
					_spawn_target_marking(caster_pos, _me_pos, _me_pos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET), _still_acting(owner_node, take))
					spawned_this = true
			elif et == EffectResource.EffectType.CHARM:
				if not did_debuff:
					did_debuff = true
					spawned_this = true
					var charm_stacks: int = effect.value
					if effect.target == "ALL":
						for i in range(_enemy_char_nodes.size()):
							if BattleManager.is_enemy_alive(i) and _enemy_char_nodes[i]:
								_spawn_charm_or_infatuation(caster_pos, _enemy_char_nodes[i].global_position, i, charm_stacks, _foot_pos(_enemy_char_nodes[i]), _still_acting(owner_node, take))
					elif target_enemy_index >= 0 and target_enemy_index < _enemy_char_nodes.size() and BattleManager.is_enemy_alive(target_enemy_index):
						_spawn_charm_or_infatuation(caster_pos, _enemy_char_nodes[target_enemy_index].global_position, target_enemy_index, charm_stacks, _foot_pos(_enemy_char_nodes[target_enemy_index]), _still_acting(owner_node, take))
			elif et == EffectResource.EffectType.HEAL or et == EffectResource.EffectType.HEAL_ALL:
				if not did_self_aoe:
					_spawn_heal_blessing(caster_pos, caster_foot)
					did_self_aoe = true
					spawned_this = true
			elif et == EffectResource.EffectType.BLOCK:
				if not did_self_aoe:
					_spawn_defense_buff(caster_pos, caster_foot)
					did_self_aoe = true
					spawned_this = true
			elif et == EffectResource.EffectType.SUMMON_TOKEN:
				if not did_self_aoe:
					_spawn_summon_burst(owner_id, caster_pos, effect.value)
					did_self_aoe = true
					spawned_this = true
			elif et == EffectResource.EffectType.BUFF_SPEED:
				if not did_buff:
					# 대상 영웅 위치마다 spawn. SELF(card.owner) / ALLY(target_hero_id) / ALL_ALLIES
					var bs_targets: Array = []
					if effect.target == "ALL_ALLIES":
						for h in TeamManager.get_living_heroes():
							bs_targets.append(h.hero_id)
					elif effect.target == "ALLY":
						bs_targets.append(target_hero_id if target_hero_id != "" else owner_id)
					else:
						bs_targets.append(owner_id)
					for bs_hid in bs_targets:
						var bs_node: Node2D = _hero_char_nodes.get(bs_hid)
						if bs_node:
							_spawn_speed_buff(bs_node.global_position, _foot_pos(bs_node))
					did_buff = true
					spawned_this = true
			elif et == EffectResource.EffectType.SACRIFICE_HP:
				# 잔다르크 순교 카드 — 시전자 위치에 자해 강화 VFX (POWER buff 와 함께 자주 묶임)
				if not did_buff:
					_spawn_sacrifice(caster_pos, caster_foot)
					did_buff = true
					spawned_this = true
			elif et == EffectResource.EffectType.GAIN_MORALE:
				# 사기 진작 (이순신·나폴레옹·칭기즈칸) — 시전자 위치에 깃발 + trumpet VFX
				if not did_buff:
					_spawn_morale_boost(caster_pos, caster_foot)
					did_buff = true
					spawned_this = true
			elif et == EffectResource.EffectType.PURGE_STATUS:
				# 디버프 정화 — SELF / ALL (ALL_ALLIES) 대상별 spawn. self_aoe 그룹 차지
				if not did_self_aoe:
					var pg_targets: Array = []
					if effect.target == "ALL" or effect.target == "ALL_ALLIES":
						for h in TeamManager.get_living_heroes():
							pg_targets.append(h.hero_id)
					else:
						pg_targets.append(owner_id)
					for pg_hid in pg_targets:
						var pg_node: Node2D = _hero_char_nodes.get(pg_hid)
						if pg_node:
							_spawn_purge_status(pg_node.global_position, _foot_pos(pg_node))
					did_self_aoe = true
					spawned_this = true
			elif et == EffectResource.EffectType.DEBUFF_SPEED:
				if not did_debuff:
					# 대상 적 위치마다 spawn. SINGLE(target_enemy_index) / ALL
					var ds_targets: Array = []
					if effect.target == "ALL":
						for i in range(_enemy_char_nodes.size()):
							if BattleManager.is_enemy_alive(i):
								ds_targets.append(i)
					elif target_enemy_index >= 0 and target_enemy_index < _enemy_char_nodes.size() and BattleManager.is_enemy_alive(target_enemy_index):
						ds_targets.append(target_enemy_index)
					for ds_ei in ds_targets:
						var ds_node: Node2D = _enemy_char_nodes[ds_ei]
						if ds_node:
							_spawn_slow_debuff(ds_node.global_position, _foot_pos(ds_node))
					did_debuff = true
					spawned_this = true
		# 순차 spawn — 첫 spawn 은 즉시, 이후 spawn 은 _VFX_STEP_DELAY 만큼 지연
		if spawned_this:
			_vfx_spawn_count += 1
			if _vfx_spawn_count < 4:  # 최대 4 종 (attack/buff/debuff/self_aoe). 마지막엔 delay 불필요하지만 단순화.
				await get_tree().create_timer(_VFX_STEP_DELAY).timeout

# 살아있는 적 인덱스 카운트 (target=ALL 영웅 카드의 visible 적 갯수)
func _enemy_alive_visible() -> int:
	var n: int = 0
	for i in range(_enemy_char_nodes.size()):
		if _enemy_char_nodes[i] != null and BattleManager.is_enemy_alive(i):
			n += 1
	return n

# 신성 적 판정 — ATTACK intent 의 damage_type 이 holy_* 인 게 하나라도 있으면 신성.
# phase_patterns 까지 검사. BUFF intent vfx 분기 (warrior_buff vs holy_buff) 용.
func _is_holy_enemy(enemy_index: int) -> bool:
	var er: Resource = BattleManager.get_enemy(enemy_index)
	if er == null:
		return false
	for intent in er.intent_pattern:
		if intent.damage_type != "" and intent.damage_type.begins_with("holy_"):
			return true
	for phase in er.phase_patterns:
		for intent in phase:
			if intent.damage_type != "" and intent.damage_type.begins_with("holy_"):
				return true
	return false

# 디버프 status_type → VFX 스크립트
func _debuff_script_for_status(stype: String) -> GDScript:
	if stype == "weak":
		return _VFX_WEAKEN
	elif stype == "vulnerable":
		return _VFX_VULNERABLE
	elif stype == "charm":
		return _VFX_CHARM_KISS
	elif stype == "enthrall":
		return _VFX_INFATUATION
	elif stype == "poison":
		return _VFX_POISON_SPLASH
	return null

# dtype → 명중 SFX 키 (VFX 에 SFX_IMPACT 상수가 없을 때의 폴백).
# projectile(화살)은 impact_arrow, bullet(총탄)은 총소리(impact_projectile) — 혼동 금지.
func _sfx_for_dtype(dtype: String) -> String:
	match dtype:
		"lightning":   return "impact_lightning"
		"ice":         return "impact_ice"
		"fire":        return "impact_fire"
		"holy_fire":   return "impact_fire"
		"poison":      return "poison_splash"
		"acid_spray":  return "acid_spray_splat"
		"needle_sting": return "needle_sting_stab"
		"bite_attack": return "bite_attack"
		"claw_attack": return "claw_attack"
		"projectile":  return "impact_arrow"
		"holy_bolt", "holy_arrow": return "impact_arrow"
		"explosive":   return "impact_explosive"
		"blunt":       return "impact_blunt"
		"holy_blunt":  return "impact_blunt"
		"holy_strike": return "impact_blunt"
		"bullet":      return "impact_projectile"
		"slash":       return "impact_slash"
		"holy_slash":  return "impact_slash"
		"curse":       return "impact_curse"
		"charm":       return "charm_kiss"
		_:             return "impact_default"

# status_type → SFX 키. 디버프/매혹 전용 SFX 가 없으면 curse/divine 재활용.
func _sfx_for_status(stype: String) -> String:
	match stype:
		"weak", "vulnerable":   return "impact_curse"
		"charm":                return "charm_kiss"
		"enthrall":             return "infatuation"
		"poison":               return "poison_splash"
		_:                       return "impact_curse"

# 단순 빔 spawn — screen_effect 시점에 SFX/flash/shake 발동
# 캐릭터 노드의 발 좌표 (바닥 VFX anchor 용).
func _make_enemy_fallback(slot_pos: Vector2) -> Node2D:
	# VFX, hit feedback and death animations share a Node2D character contract.
	# Preserve the fallback rectangle's visual placement inside that contract.
	var character := Node2D.new()
	character.position = Vector2(slot_pos.x + SLOT_W / 2.0 - 30, slot_pos.y + 40)
	character.z_index = int(slot_pos.y + SLOT_H)
	var body := ColorRect.new()
	body.color = Color(0.45, 0.45, 0.5, 0.6)
	body.size = Vector2(60, 120)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	character.add_child(body)
	return character

func _foot_pos(char_node: Node2D) -> Vector2:
	if char_node == null:
		return Vector2.ZERO
	return char_node.global_position + Vector2(0.0, _CHAR_FOOT_Y_OFFSET)

func _spawn_attack_beam_simple(dtype: String, caster_pos: Vector2, target_pos: Vector2, target_foot: Vector2 = Vector2.ZERO, shooter: Node2D = null) -> void:
	var beam_script := _caster_beam_script(dtype)
	if beam_script == null:
		return
	var fx: Node2D = beam_script.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	# 바닥 글리프 가진 vfx (holy_strike 등) 만 발 위치로 anchor
	if target_foot != Vector2.ZERO and fx.has_method("set_ground_anchor"):
		fx.set_ground_anchor(target_foot)
	# SFX 는 VFX 에 귀속 — SFX_LAUNCH(발사 시)·SFX_IMPACT(명중 시) 상수, 없으면 dtype 폴백.
	if "SFX_LAUNCH" in beam_script and beam_script.SFX_LAUNCH != "":
		if fx.has_signal("launched"):  # 시위 소리는 조준이 끝나고 화살이 떠날 때
			fx.connect("launched", AudioManager.play_sfx.bind(beam_script.SFX_LAUNCH))
		else:
			AudioManager.play_sfx(beam_script.SFX_LAUNCH)
	if dtype == "projectile" and shooter != null and shooter.get("pixel") != null:
		fx.connect("launched", shooter.pixel.release.bind(fx))  # 놓는 자세도 그 순간에
	var sfx_key: String = beam_script.SFX_IMPACT if "SFX_IMPACT" in beam_script else _sfx_for_dtype(dtype)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		_play_screen_shake()
		AudioManager.play_sfx(sfx_key)
	)
	if "at_mouth" in fx and shooter != null and shooter.get("pixel") != null:
		fx.at_mouth = shooter.pixel.hand().is_finite()
	fx.play(caster_pos, target_pos)
	_carry_fx(fx, shooter)
	if shooter != null and shooter.get("pixel") != null:
		shooter.pixel.veil(fx)

# 투사체와 주문은 영웅의 손(활은 화살촉)에서 나간다.
# 기다리는 사이 다음 카드의 동작이 시작됐으면 그 손에는 쥐여 주지 않는다.
func _still_acting(node: Node2D, take: int) -> Node2D:
	return node if is_instance_valid(node) and node.get("pixel") != null and node.pixel.take == take else null

func _carry_fx(fx: Node2D, shooter: Node2D) -> void:
	if shooter != null and shooter.get("pixel") != null:
		shooter.pixel.carry(fx)

# 매혹 카드용 — 이 적이 charm 누적으로 enthrall 발동할지 판정 후 charm_kiss / infatuation 분기
func _spawn_charm_or_infatuation(caster_pos: Vector2, target_pos: Vector2, enemy_index: int, charm_stacks: int, target_foot: Vector2 = Vector2.ZERO, shooter: Node2D = null) -> void:
	if BattleManager.will_enthrall_enemy(enemy_index, charm_stacks):
		_spawn_debuff_beam_simple(_VFX_INFATUATION, caster_pos, target_pos, "enthrall", target_foot, shooter)
	else:
		_spawn_debuff_beam_simple(_VFX_CHARM_KISS, caster_pos, target_pos, "charm", target_foot, shooter)

# 시너지 반격 VFX — 시전자→적 빔. 카드/인텐트 차지와 무관 → vfx_impact_resolved 는 emit 안 함.
# 임팩트(screen_effect) 시점에 on_impact 콜백으로 상태이상 적용 → status_applied → 폰트 동기.
func _spawn_synergy_beam(beam_script: GDScript, caster_pos: Vector2, target_pos: Vector2, stype: String, target_foot: Vector2, on_impact: Callable) -> void:
	var fx: Node2D = beam_script.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if target_foot != Vector2.ZERO and fx.has_method("set_ground_anchor"):
		fx.set_ground_anchor(target_foot)
	var sfx_key: String = _sfx_for_status(stype)
	fx.screen_effect.connect(func() -> void:
		_play_screen_shake()
		AudioManager.play_sfx(sfx_key)
		if on_impact.is_valid():
			on_impact.call()
	)
	fx.play(caster_pos, target_pos)

# 단순 디버프 spawn — screen_effect 시점에 SFX
func _spawn_debuff_beam_simple(beam_script: GDScript, caster_pos: Vector2, target_pos: Vector2, stype: String, target_foot: Vector2 = Vector2.ZERO, shooter: Node2D = null) -> void:
	var fx: Node2D = beam_script.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if target_foot != Vector2.ZERO and fx.has_method("set_ground_anchor"):
		fx.set_ground_anchor(target_foot)
	var sfx_key: String = _sfx_for_status(stype)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_shake()
		AudioManager.play_sfx(sfx_key)
	)
	fx.play(caster_pos, target_pos)
	_carry_fx(fx, shooter)

# lightning/ice 등 시전자→타겟 빔 VFX 공통 생성기 (구버전 — beam 동적 사망 지연용으로 일부 코드에서 유지).
# 빔이 명중을 알리는 screen_effect 시점에 화면 효과·SFX·피격 피드백을 동기화한다.
func _spawn_caster_beam(beam_script: GDScript, caster_pos: Vector2, target_pos: Vector2,
		dtype: String, on_impact: Callable) -> Node2D:
	var fx: Node2D = beam_script.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	# SFX 는 VFX 에 귀속 — SFX_LAUNCH(발사 시)·SFX_IMPACT(명중 시) 상수, 없으면 dtype 폴백.
	if "SFX_LAUNCH" in beam_script and beam_script.SFX_LAUNCH != "":
		if fx.has_signal("launched"):  # 시위 소리는 조준이 끝나고 화살이 떠날 때
			fx.connect("launched", AudioManager.play_sfx.bind(beam_script.SFX_LAUNCH))
		else:
			AudioManager.play_sfx(beam_script.SFX_LAUNCH)
	var sfx_key: String = beam_script.SFX_IMPACT if "SFX_IMPACT" in beam_script else _sfx_for_dtype(dtype)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		_play_screen_shake()
		AudioManager.play_sfx(sfx_key)
		on_impact.call()
	)
	fx.play(caster_pos, target_pos)
	return fx

# dtype에 대응하는 시전자→타겟 빔 스크립트 (없으면 null)
func _caster_beam_script(dtype: String) -> GDScript:
	match dtype:
		"lightning":
			return _VFX_LIGHTNING_BEAM
		"ice":
			return _VFX_ICE_SHARDS
		"fire":
			return _VFX_FIRE_BLAST
		"poison":
			return _VFX_POISON_SPLASH
		"acid_spray":
			return _VFX_ACID_SPRAY
		"needle_sting":
			return _VFX_NEEDLE_STING
		"bite_attack":
			return _VFX_BITE_ATTACK
		"claw_attack":
			return _VFX_CLAW_ATTACK
		"projectile":
			return _VFX_ARROW_SHOT
		"explosive":
			return _VFX_EXPLOSION_BLAST
		"blunt":
			return _VFX_BLUNT_SMASH
		"bullet":
			return _VFX_BULLET_SHOT
		"holy_strike":
			return _VFX_HOLY_STRIKE
		"holy_slash":
			return _VFX_HOLY_SLASH
		"holy_bolt", "holy_arrow":  # 카드는 holy_bolt, 적은 holy_arrow 로 부른다
			return _VFX_HOLY_ARROW
		"holy_fire":
			return _VFX_HOLY_FIRE
		"holy_blunt":
			return _VFX_HOLY_BLUNT
		"charm":
			return _VFX_CHARM_KISS
		"curse":
			return _VFX_DEBUFF_HEX  # curse 공격 = debuff hex 빔 (시각만 통일, 실제 데미지는 그대로)
		_:
			return null

func _play_screen_flash() -> void:
	# 비활성화 — 매 스킬마다 전체 화면 번쩍임이 너무 강함 (사용자 피드백)
	pass

func _play_screen_shake() -> void:
	if has_meta("_lit_shake"):
		var prev = get_meta("_lit_shake")
		if prev is Tween and prev.is_valid():
			prev.kill()
		position = get_meta("_lit_shake_orig", position)
	var orig := position
	set_meta("_lit_shake_orig", orig)
	var tw := create_tween()
	for i in range(8):
		var mag := 6.0 * (1.0 - float(i) / 8.0)
		tw.tween_property(self, "position",
			orig + Vector2(randf_range(-mag, mag), randf_range(-mag, mag)), 0.045)
	tw.tween_property(self, "position", orig, 0.045)
	set_meta("_lit_shake", tw)

func _on_hero_healed(hero_id: String, amount: int) -> void:
	_update_hero_ui(hero_id)
	for entry in _hero_nodes:
		if entry["hero_id"] == hero_id and entry["panel"].visible:
			var panel: ColorRect = entry["panel"]
			var popup_pos := panel.position + Vector2(SLOT_W / 2.0 - 20.0, SLOT_H / 3.0)
			_spawn_heal_popup(popup_pos, amount, hero_id)
			break
	# heal_blessing VFX 가 screen_effect 시점에 SFX 직접 발동 (이중 호출 방지)

func _on_hero_block_gained(hero_id: String, _amount: int) -> void:
	# defense_buff VFX 가 screen_effect 시점에 SFX 직접 발동 (이중 호출 방지)
	# 단 UI 는 갱신해야 block_lbl 텍스트가 표시됨
	_update_hero_ui(hero_id)

# 시너지 등으로 영웅 방어도 획득 — defense_buff VFX (방어도 ↑ → block VFX 발동)
func _on_hero_block_vfx(hero_id: String) -> void:
	var node: Node2D = _hero_char_nodes.get(hero_id)
	if node == null:
		return
	_spawn_defense_buff(node.global_position, _foot_pos(node))

# 시너지 데미지/상태이상 — 지정 시전자 영웅에서 적에게 VFX 빔 발사
func _on_synergy_effect_vfx(caster_hero_id: String, vfx_status: String, enemy_indices: Array) -> void:
	var caster: Node2D = _hero_char_nodes.get(caster_hero_id)
	if caster == null:
		return
	var beam: GDScript = _debuff_script_for_status(vfx_status)
	if beam == null:
		return
	for idx in enemy_indices:
		if idx >= 0 and idx < _enemy_char_nodes.size() and _enemy_char_nodes[idx] != null and BattleManager.is_enemy_alive(idx):
			var enemy_node: Node2D = _enemy_char_nodes[idx]
			_spawn_debuff_beam_simple(beam, caster.global_position, enemy_node.global_position, vfx_status, _foot_pos(enemy_node))

# 시너지 반격 — 지정 시전자(예: 독침 반격 = 클레오파트라)가 적에게 VFX 발사.
# VFX 임팩트 시점에 상태이상 적용 → status_applied → 데미지/상태 폰트가 임팩트에 맞춰 표시.
func _on_synergy_counter_vfx(caster_hero_id: String, target_enemy_index: int, status_type: String, stacks: int) -> void:
	var caster: Node2D = _hero_char_nodes.get(caster_hero_id)
	if not is_instance_valid(caster):
		return
	if target_enemy_index < 0 or target_enemy_index >= _enemy_char_nodes.size():
		return
	var enemy_node: Node2D = _enemy_char_nodes[target_enemy_index]
	if not is_instance_valid(enemy_node) or not BattleManager.is_enemy_alive(target_enemy_index):
		return
	var beam: GDScript = _debuff_script_for_status(status_type)
	if beam == null:
		return
	_spawn_synergy_beam(beam, caster.global_position, enemy_node.global_position, status_type, _foot_pos(enemy_node),
		func() -> void: BattleManager.apply_synergy_status_to_enemy(target_enemy_index, status_type, stacks, caster_hero_id))

# 시너지 생명 흡수 VFX — 적 위치에서 각 아군에게 빔 (신의 원정/성스러운 독).
# 각 빔의 임팩트 시점에 해당 영웅 회복 적용 → 회복 폰트가 흡수 임팩트에 동기.
func _on_synergy_drain_vfx(hero_ids: Array, value: int, target_enemy_index: int) -> void:
	if target_enemy_index < 0 or target_enemy_index >= _enemy_nodes.size():
		# 적 좌표 없음 — heal 폴백
		_on_synergy_ally_vfx("heal", hero_ids, value, 0)
		return
	var _enemy_entry: Dictionary = _enemy_nodes[target_enemy_index]
	var enemy_char_node: Node2D = _enemy_char_nodes[target_enemy_index] if target_enemy_index < _enemy_char_nodes.size() else null
	if not is_instance_valid(enemy_char_node):
		_on_synergy_ally_vfx("heal", hero_ids, value, 0)
		return
	var enemy_pos: Vector2 = enemy_char_node.global_position
	var enemy_foot: Vector2 = _foot_pos(enemy_char_node)
	for hid in hero_ids:
		var node: Node2D = _hero_char_nodes.get(hid)
		if not is_instance_valid(node):
			continue
		var hero_pos: Vector2 = node.global_position
		var hero_foot: Vector2 = _foot_pos(node)
		var _hid: String = hid
		var fx: Node2D = _VFX_LIFE_DRAIN.new()
		add_child(fx)
		fx.z_index = _Z_VFX
		fx.position = Vector2.ZERO
		if fx.has_method("set_ground_anchors"):
			fx.set_ground_anchors(hero_foot, enemy_foot)
		fx.screen_effect.connect(func() -> void:
			AudioManager.play_sfx("life_drain")
			BattleManager.apply_synergy_ally_effect("heal", _hid, value, 0)
		)
		# caster = 흡수자(아군), target = 피해 대상(적)
		fx.play(hero_pos, enemy_pos)

# 시너지 아군 효과 VFX — 회복(신의 원정)·속도버프(희생의 칼날) 등. 대상 전원에게 VFX 재생,
# 각 VFX 임팩트 시점에 그 영웅에게 효과 적용 → 회복/상태 폰트가 VFX 임팩트에 동기.
func _on_synergy_ally_vfx(vfx_kind: String, hero_ids: Array, value: int, duration: int) -> void:
	var vfx_script: GDScript
	var sfx: String
	match vfx_kind:
		"heal":
			vfx_script = _VFX_HEAL_BLESSING
			sfx = "heal"
		"speed_buff":
			vfx_script = _VFX_SPEED_BUFF
			sfx = "speed_bonus"
		"morale":
			vfx_script = _VFX_MORALE_BOOST
			sfx = "impact_divine"
		_:
			return
	for hid in hero_ids:
		var node: Node2D = _hero_char_nodes.get(hid)
		if not is_instance_valid(node):
			continue
		var pos: Vector2 = node.global_position
		var _hid: String = hid
		_spawn_synergy_self_vfx(vfx_script, pos, pos + Vector2(0.0, _CHAR_FOOT_Y_OFFSET), sfx,
			func() -> void: BattleManager.apply_synergy_ally_effect(vfx_kind, _hid, value, duration))

# 시너지 아군 VFX 단일 spawn — 대상 위치에 self VFX. 임팩트 시점에 SFX·on_impact.
# 카드/인텐트 차지와 무관 → vfx_impact_resolved 는 emit 안 함.
func _spawn_synergy_self_vfx(vfx_script: GDScript, pos: Vector2, foot: Vector2, sfx: String, on_impact: Callable) -> void:
	var fx: Node2D = vfx_script.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot != Vector2.ZERO and fx.has_method("set_ground_anchor"):
		fx.set_ground_anchor(foot)
	fx.screen_effect.connect(func() -> void:
		AudioManager.play_sfx(sfx)
		if on_impact.is_valid():
			on_impact.call()
	)
	fx.play(pos, pos)

# 방어도 버프 VFX — BLOCK 획득 시 6각 dome + barrier + 룬링
# screen_effect 시점(차지 끝)에 block SFX 발동
func _spawn_defense_buff(pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx := _VFX_DEFENSE_BUFF.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		AudioManager.play_sfx("block")
	)
	fx.play(pos, pos)

# 병사 소환 VFX — 영웅 위치 callRing + 새 토큰 슬롯들에 spawnPillar + 병사 등장 모션
# count = 이번 카드로 소환되는 토큰 수. 현재 토큰 수 다음 슬롯부터 배치.
# 만석(현재 + count > max_stack)이라 추가될 병사가 없으면 VFX·모션 모두 skip.
# (battle_manager 의 _await_vfx_impact 는 fallback timer 가 있어 hang 없음.)
func _spawn_summon_burst(hero_id: String, caster_pos: Vector2, count: int) -> void:
	if count <= 0:
		return
	var hero_node: Node2D = _hero_char_nodes.get(hero_id)
	if hero_node == null:
		return
	var cur: int = BattleManager._hero_status.get(hero_id, {}).get("tokens", 0)
	var max_stack: int = BattleManager.get_token_cap(hero_id)
	var effective_count: int = mini(count, max_stack - cur)
	if effective_count <= 0:
		return  # 만석 — VFX·모션 skip
	var area_pos := _summon_area_pos(_SHARED_TOKEN_GRID_AREA_IDX)
	var pillar_positions: Array = range(effective_count).map(func(i: int) -> Vector2: return SoldierSquad.slot(area_pos, cur + i, hero_id))  # 빛기둥 발치 = 병사 발치
	var fx := _VFX_SUMMON_BURST.new()
	fx.set_spawn_positions(pillar_positions)
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("summon")
		_soldiers.summon(hero_id, cur, effective_count)
	)
	fx.play(caster_pos, pillar_positions[0])

# 보스 phase 전환 — 보스 위치 build-up → core erupt + 6겹 shockwave + 화면 flash·shake
func _spawn_boss_phase_change(target_pos: Vector2, foot_pos: Vector2, _phase_num: int) -> void:
	var fx: Node2D = _VFX_BOSS_PHASE.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		_play_screen_shake()
		AudioManager.play_sfx("boss_phase")
	)
	# build 단계 SFX — impact 전 긴장감 (심장 박동)
	AudioManager.play_sfx("boss_phase_build")
	fx.play(target_pos, target_pos)
	# build 단계 rumble — 0.1s 간격으로 약한 shake 4회 (긴장감)
	for i in range(4):
		await get_tree().create_timer(0.1).timeout
		if is_inside_tree():
			_play_screen_shake()
	# 화면 위아래 띠와 PHASE 자막은 사용자 요청으로 뺐다

# 일반 몬스터 phase 전환 — 가벼운 시각 (inward motes + 작은 충격파 + 지면 ring) + 전용 SFX
func _spawn_monster_phase_change(target_pos: Vector2, foot_pos: Vector2, _phase_num: int) -> void:
	var fx: Node2D = _VFX_MONSTER_PHASE.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.play(target_pos, foot_pos)
	AudioManager.play_sfx("monster_phase_changed")

# 적 PREPARE intent — 자기 위치에 작은 orb + 발치 ring + 머리 위 glyph (절제된 차분 VFX)
func _spawn_prepare(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_PREPARE.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	# PREPARE 는 효과 없는 빈 턴 — vfx_impact_resolved 동기화 불필요 (battle_manager 그대로 진행)
	fx.play(target_pos, target_pos)

# 영웅 카드 GAIN_MORALE — 자기 위치에 깃대 + flag + 3겹 trumpet ring + 머리 위 sigil
func _spawn_morale_boost(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_MORALE_BOOST.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("impact_divine")
	)
	fx.play(target_pos, target_pos)

# 영웅 카드 PURGE_STATUS — 자기/팀 위치에 정화 core + 3겹 wave + 머리 위 halo
func _spawn_purge_status(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_PURGE_STATUS.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("impact_divine")
	)
	fx.play(target_pos, target_pos)

# 적 DISPEL intent — caster(적) → target(영웅) hook tendril 로 buff orb 부숨.
# screen_effect = windup 끝(impact). SFX = impact_curse (디버프 톤).
func _spawn_dispel(caster_pos: Vector2, target_pos: Vector2) -> void:
	var fx: Node2D = _VFX_DISPEL.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_shake()
		AudioManager.play_sfx("card_steal")
	)
	fx.play(caster_pos, target_pos)

# 적 FORM_SWITCH intent — 시전자(적) 자기 위치에 폼 변환 VFX.
# ground 레이어 = 캐릭터 발 뒤 (halo · ring · pillar 베이스 · dust)
# glow 레이어 = 캐릭터 앞 (cracks · shock · shards · sparks)
# screen_effect = SHATTER 시점 (charge 끝 + pillar + crack 후).
func _spawn_form_change(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_FORM_CHANGE.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		_play_screen_shake()
		AudioManager.play_sfx("form_change")
	)
	fx.play(target_pos, target_pos)

# 카운터 발동 VFX — 영웅(caster) → 적(target) parry flash + streak + hit burst.
# is_major: charge_up 무효 변형 (더 큰 효과 + crimson vignette + steel chip).
# 일반: counter_pending 반사. SFX = impact_slash / major = impact_divine + shake 강함.
func _spawn_counter(caster_pos: Vector2, target_pos: Vector2, is_major: bool) -> void:
	var fx: Node2D = _VFX_COUNTER.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.set_is_major(is_major)
	fx.screen_effect.connect(func() -> void:
		if is_major:
			_play_screen_flash()
			_play_screen_shake()
			AudioManager.play_sfx("impact_divine")
		else:
			AudioManager.play_sfx("impact_slash")
	)
	fx.play(caster_pos, target_pos)

# 적 SPECIAL remove_card — 영웅 손 빨간 mark → 카드 비행 영웅→적 → 적 catch + hook sigil
func _spawn_steal_card(caster_pos: Vector2, target_pos: Vector2) -> void:
	var fx: Node2D = _VFX_STEAL_CARD.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("card_steal")
	)
	fx.play(caster_pos, target_pos)

# 적 COUNTER_PREPARE — 자기 위치에 황동 hex shield 조립 + 발치 ring + 머리 위 sigil
func _spawn_counter_prepare(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_COUNTER_PREPARE.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		AudioManager.play_sfx("block")
	)
	fx.play(target_pos, target_pos)

# 적 SACRIFICE intent + 영웅(잔다르크) SACRIFICE_HP 카드 — 자기 위치에 자해 강화 VFX
func _spawn_sacrifice(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_SACRIFICE.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_shake()
		AudioManager.play_sfx("impact_slash")
	)
	fx.play(target_pos, target_pos)

# 적 MIMIC — 시전자(적) ↔ 영웅(반사 원본) mirror arc + 적 ripple + 황동 burst
func _spawn_mimic(caster_pos: Vector2, target_pos: Vector2, target_foot: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_MIMIC.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if target_foot != Vector2.ZERO:
		fx.set_ground_anchor(target_foot)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("impact_divine")
	)
	fx.play(caster_pos, target_pos)

# 적 MARK_TARGET — 시전자→영웅 tracer + reticle travel + corner brackets + 머리 위 mark glyph
func _spawn_target_marking(caster_pos: Vector2, target_pos: Vector2, target_foot: Vector2 = Vector2.ZERO, shooter: Node2D = null) -> void:
	var fx: Node2D = _VFX_TARGET_MARKING.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if target_foot != Vector2.ZERO:
		fx.set_ground_anchor(target_foot)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_shake()
		AudioManager.play_sfx("impact_curse")
	)
	fx.play(caster_pos, target_pos)
	_carry_fx(fx, shooter)

# 적 WARD (1턴 무적) — defense_buff 재사용 + 청록 modulate (BUFF.block 파랑과 구분)
func _spawn_ward_dome(pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx := _VFX_DEFENSE_BUFF.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.modulate = Color(0.4, 1.0, 0.8)  # 청록 — 결계 컨셉
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		AudioManager.play_sfx("block")
	)
	fx.play(pos, pos)

# speed_penalty 부여 시 — 타겟 위치에 goop puddle + 역chevron ring + spiral motes (감속).
func _spawn_slow_debuff(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_SLOW_DEBUFF.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		AudioManager.play_sfx("speed_penalty")
	)
	fx.play(target_pos, target_pos)

# speed_bonus 부여 시 — 타겟 위치에 chevron ring + sonic shock + sparks (캐릭터 뒤/앞 분리).
func _spawn_speed_buff(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_SPEED_BUFF.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("speed_bonus")
	)
	fx.play(target_pos, target_pos)

# 적 SUMMON intent — 시전자 발치에 마법진 + 빛기둥 + 솟는 motes/rune. peak 시 SFX/플래시.
func _spawn_summon_circle(caster_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_SUMMON_CIRCLE.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("summon")
	)
	fx.play(caster_pos, caster_pos)

# 적 CHARGE_UP intent — 외곽에서 적으로 inflow + 발치 aura + 솟구치는 streak. peak 시 SFX/플래시.
# foot_pos 는 캐릭터 발 위치 (바닥 aura·dust 가 발 밑 + 캐릭터 뒤로 렌더링되게 z anchor).
func _spawn_power_up(caster_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_POWER_UP.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void: BattleManager.vfx_impact_resolved.emit(), CONNECT_ONE_SHOT)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("charge_up")
	)
	fx.play(caster_pos, caster_pos)

# 신화 시그너처 VFX 디스패치 — _on_signature_fired 가 호출.
# 신화별 spawn 위치·SFX·screen effect 분기.
func _spawn_signature_vfx(enemy_index: int, signature_name: String, target_hero_id: String = "") -> void:
	var caster_node: Node2D = null
	if enemy_index >= 0 and enemy_index < _enemy_char_nodes.size():
		caster_node = _enemy_char_nodes[enemy_index]
	var caster_pos: Vector2 = caster_node.global_position if caster_node else Vector2(WINDOW_W / 2.0, WINDOW_H / 2.0)
	var foot_pos: Vector2 = _foot_pos(caster_node) if caster_node else caster_pos + Vector2(0.0, 60.0)
	match signature_name:
		"hubris": _spawn_sig_hubris(caster_pos, foot_pos)
		"ragnarok": _spawn_sig_ragnarok()
		"karma": _spawn_sig_karma(caster_pos, foot_pos)
		"yin_yang": _spawn_sig_yin_yang(caster_pos, foot_pos)
		"egyptian_curse":
			# 저주는 피격 영웅에 vulnerable 부여 → VFX 도 그 타겟 머리 위에 (없으면 첫 영웅 폴백)
			var c_node: Node2D = _hero_char_nodes.get(target_hero_id)
			if c_node != null:
				_spawn_sig_egyptian_curse(c_node.global_position, _foot_pos(c_node))
			else:
				_spawn_sig_egyptian_curse(_first_living_hero_pos(), _first_living_hero_foot())
		"kekkai": _spawn_sig_kekkai(caster_pos, foot_pos)

# 그리스 휴브리스 — 적 위치에 황금 halo + zigzag 번개
func _spawn_sig_hubris(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_SIG_HUBRIS.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("impact_lightning")
	)
	fx.play(target_pos, target_pos)

# 북유럽 라그나로크 — 살아있는 모든 적 위치에 각자 좁은 범위 ember + 그라데이션 spawn
func _spawn_sig_ragnarok() -> void:
	var first := true
	for i in range(_enemy_char_nodes.size()):
		if not BattleManager.is_enemy_alive(i):
			continue
		var node: Node2D = _enemy_char_nodes[i]
		if node == null:
			continue
		var pos: Vector2 = node.global_position
		var foot: Vector2 = _foot_pos(node)
		var fx: Node2D = _VFX_SIG_RAGNAROK.new()
		add_child(fx)
		fx.z_index = _Z_VFX
		fx.position = Vector2.ZERO
		fx.set_ground_anchor(foot)
		# screen flash/shake/SFX 는 첫 인스턴스만 — 중복 방지
		if first:
			first = false
			fx.screen_effect.connect(func() -> void:
				_play_screen_flash()
				_play_screen_shake()
				AudioManager.play_sfx("impact_explosive")
			)
		fx.play(pos, pos)

# 불교 인과응보 — 시체(적)→모든 영웅 다중 빔
func _spawn_sig_karma(caster_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_SIG_KARMA.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	var heroes: Array = _all_living_hero_positions()
	if heroes.is_empty():
		heroes = [_first_living_hero_pos()]
	fx.set_hero_positions(heroes)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("impact_divine")
	)
	fx.play(caster_pos, heroes[0])

# 도교 음양 — 적 위치 머리 위 회전 태극 (짧고 가벼움, SFX 없음 — 매 턴 발동)
func _spawn_sig_yin_yang(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_SIG_YIN_YANG.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.play(target_pos, target_pos)

# 이집트 저주 — 피해 입은 영웅 머리 위 호루스의 눈 stamp. (SFX 없음 — 매 공격마다 발동이라 무음)
func _spawn_sig_egyptian_curse(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	if target_pos == Vector2.ZERO:
		return
	var fx: Node2D = _VFX_SIG_EGYPTIAN_CURSE.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.play(target_pos, target_pos)

# 일본 결계 — 적 위치에 4 ofuda + 6각 hex barrier + 結 kanji
func _spawn_sig_kekkai(target_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_SIG_KEKKAI.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("impact_divine")
	)
	fx.play(target_pos, target_pos)

# 도발 VFX — 시전 적 가슴에서 chest impact + shockwave + glyph + 한글 word + 파티클.
# foot_pos: ground crack + dust 위치 anchor (정확한 발 위치).
# target_pos: 도발 대상 영웅 위치 — 시전자→영웅 화살표 + 영웅 머리 위 stamp.
func _spawn_taunt(caster_pos: Vector2, foot_pos: Vector2 = Vector2.ZERO, target_pos: Vector2 = Vector2.ZERO) -> void:
	var fx: Node2D = _VFX_TAUNT.new()
	add_child(fx)
	fx.z_index = _Z_VFX - 20
	fx.position = Vector2.ZERO
	if foot_pos != Vector2.ZERO:
		fx.set_ground_anchor(foot_pos)
	fx.screen_effect.connect(func() -> void:
		_play_screen_flash()
		AudioManager.play_sfx("impact_blunt")
	)
	fx.play(caster_pos, target_pos)

func _on_hero_damaged(hero_id: String, amount: int, dtype: String = "", is_crit: bool = false) -> void:
	# VFX 는 _on_intent_vfx_start / _on_card_vfx_start 가 이미 차지 시작.
	# 데미지 시그널은 임팩트 시점이므로 — 피격 피드백 즉시 (UI·팝업·플래시·틴트·hurt 애니).
	# 빔이 없는 dtype (slash 등 impact-only) 은 별도 _spawn_impact_particles.
	if BattleManager.intent_look != "":
		dtype = BattleManager.intent_look
	_update_hero_ui(hero_id)
	for entry in _hero_nodes:
		if entry["hero_id"] == hero_id and entry["panel"].visible:
			var panel: ColorRect = entry["panel"]
			var popup_pos := panel.position + Vector2(SLOT_W / 2.0 - 20.0, SLOT_H / 3.0)
			if is_crit and amount > 0:
				# 치명타 popup — 노랑/오렌지 + "CRIT" 텍스트 + 큰 폰트
				_spawn_popup(popup_pos, "CRIT %d" % amount, Color(1.0, 0.85, 0.3), 48, hero_id)
			else:
				_spawn_damage_popup(popup_pos, amount, amount == 0, hero_id)
			break
	var char_node = _hero_char_nodes.get(hero_id)
	if char_node:
		_play_hit_flash(char_node)
		_play_hit_shake(char_node, amount, -1)  # 영웅 — 좌측으로 밀림
		if amount > 0:
			_play_pixel(char_node, "hurt")
		if dtype == "ice":
			_apply_frozen_tint(char_node)
		elif dtype == "fire":
			_apply_scorched_tint(char_node)
		elif dtype == "poison" or dtype == "acid_spray":
			_apply_poisoned_tint(char_node)
		elif dtype == "explosive":
			_apply_scorched_tint(char_node)
		if char_node.has_node("AnimationPlayer"):
			var ap: AnimationPlayer = char_node.get_node("AnimationPlayer")
			if ap.has_animation("hurt"):
				ap.play("hurt")
	# 빔 VFX 가 없는 dtype 은 impact-only 파티클로 보강
	if amount > 0 and char_node and _caster_beam_script(dtype) == null:
		var hero_spark_pos: Vector2 = char_node.global_position + _impact_jitter()
		_spawn_impact_particles(hero_spark_pos, amount, true, dtype)

const _SHARED_TOKEN_GRID_AREA_IDX := 1  # SummonArea2 (중앙) 공유

# 토큰 공격 피격 피드백 핸드오프 슬롯 — _on_token_attack_fired 가 dict 를 넣고
# 직후 _on_enemy_damaged 가 데미지 정보를 채운 뒤 비운다. VFX 명중 콜백이 그 dict 를 읽는다.
var _token_hit_slot = null
var _token_hit_wait := _SHOT_TIMEOUT  # 그 발을 늦어도 언제까지 기다릴지 (앞에 밀린 발이 있으면 길다)

# 적 번호 → 아직 맞지 않은 발들. 피해 계산은 쏘는 순간 끝나므로, 그 적의 체력 막대와 쓰러지는 연출은 마지막 발이 맞을 때까지 늦춘다.
var _shots_flying: Dictionary = {}
var _held_deaths: Dictionary = {}  # 적 번호 → 미뤄 둔 사망 연출
const _SHOT_TIMEOUT := 6.0  # 병사가 사라지는 등으로 명중 신호가 오지 않을 때, 쏠 차례가 지나고 기다리는 시간

func _land_shot(info: Dictionary) -> void:
	var index: int = info["index"]
	var flying: Array = _shots_flying.get(index, [])
	if not flying.any(func(s: Dictionary) -> bool: return is_same(s, info)):
		return  # 기다리다 이미 정리한 발
	_shots_flying[index] = flying.filter(func(s: Dictionary) -> bool: return not is_same(s, info))
	_update_enemy_ui(index)
	_apply_enemy_hit_feedback(index, info["amount"], info["dtype"], info["is_crit"])
	if _shots_flying[index].is_empty():
		_shots_flying.erase(index)
		if _held_deaths.has(index):
			var death_fx: Callable = _held_deaths[index]
			_held_deaths.erase(index)
			death_fx.call()

var _soldiers: SoldierSquad

func _on_token_attack_fired(hero_id: String, token_index: int, enemy_index: int) -> void:
	# 병사는 _on_token_squad_called 때 이미 나와 서 있다. 일제 사격 카드처럼 갑자기 쏘면 이때 달려 나온다.
	if enemy_index < 0 or enemy_index >= _enemy_char_nodes.size():
		return
	var target_node = _enemy_char_nodes[enemy_index]
	if not is_instance_valid(target_node):
		return
	if not _hero_char_nodes.has(hero_id):
		return
	var hero_node: Node2D = _hero_char_nodes[hero_id]
	if not is_instance_valid(hero_node):
		return
	_play_pixel(hero_node, "cast")  # 병사에게 사격 신호
	_show_soldier_stage()
	# 병사 토큰 발사 VFX·SFX — 영웅별 분기 (나폴레옹: 총탄 / 이순신: 함포 폭발 / 칭기즈칸: 화살)
	var token_vfx = _VFX_BULLET_SHOT
	var token_dtype := "bullet"
	if hero_id == "yi_sun_sin":
		token_vfx = _VFX_EXPLOSION_BLAST
		token_dtype = "explosive"
	elif hero_id == "genghis_khan":
		token_vfx = _VFX_ARROW_SHOT
		token_dtype = "projectile"
	# 피격 피드백(데미지 폰트·플래시·셰이크)을 VFX 명중 시점에 동기화 —
	# _on_enemy_damaged 가 직후 이 dict 를 채우고, 명중 콜백이 읽어 _apply_enemy_hit_feedback 호출.
	var hit_info: Dictionary = {}
	_token_hit_slot = hit_info
	var aim_time: float = token_vfx.DRAW_TIME if "DRAW_TIME" in token_vfx else 0.0  # 포탄은 조준선 없이 바로 난다
	_token_hit_wait = _SHOT_TIMEOUT + _soldiers.fire(hero_id, token_index, aim_time, func(soldier: Node2D) -> void:
		var muzzle: Vector2 = soldier.muzzle()
		if token_vfx == _VFX_EXPLOSION_BLAST:
			_soldiers.cannon_blast(muzzle)
		var aim: Vector2 = target_node.global_position if is_instance_valid(target_node) else muzzle + Vector2(700.0, 0.0)
		muzzle.y += token_vfx.HAND_LIFT  # 효과가 스스로 올리는 만큼 내려, 총구·촉·포구에서 정확히 시작한다
		var fx := _spawn_caster_beam(token_vfx, muzzle, aim, token_dtype, func() -> void:
			if not hit_info.is_empty():
				_land_shot(hit_info)
		)
		if fx.has_signal("launched"):
			fx.connect("launched", soldier.release)
		else:
			soldier.release()
	)

# 병사와 적이 함께 보이게 카메라를 뺀다 — VFX 종료 시 자동 복귀
func _show_soldier_stage() -> void:
	if _cam_state == CamState.HERO_FOCUS:
		_cam_state = CamState.VFX_PLAYING
		_cam_zoom_out()
		_start_enemy_sidebar_transition(0.0)

func _on_token_squad_called(hero_id: String, count: int) -> void:
	_show_soldier_stage()
	_soldiers.deploy(hero_id, count)

func _on_enemy_damaged(index: int, amount: int, dtype: String = "", is_crit: bool = false) -> void:
	# 토큰(병사) 공격 — 피격 피드백을 VFX 명중 시점으로 지연 (_on_token_attack_fired 가 슬롯 설정).
	# 화살·총탄이 날아가는 동안 데미지 폰트가 먼저 뜨던 타이밍 어긋남 해소.
	if _token_hit_slot != null:
		_token_hit_slot["index"] = index
		_token_hit_slot["amount"] = amount
		_token_hit_slot["dtype"] = dtype
		_token_hit_slot["is_crit"] = is_crit
		var hp_now: int = BattleManager.get_enemy_hp(index)
		var seen: int = _enemy_nodes[index].get("hp_seen", hp_now) if index < _enemy_nodes.size() else hp_now
		_token_hit_slot["lost"] = maxi(0, seen - hp_now)
		var info: Dictionary = _token_hit_slot
		_token_hit_slot = null
		_shots_flying.get_or_add(index, []).append(info)
		get_tree().create_timer(_token_hit_wait).timeout.connect(_land_shot.bind(info))
		_update_enemy_ui(index)
		return
	_update_enemy_ui(index)
	_apply_enemy_hit_feedback(index, amount, BattleManager.hit_look if BattleManager.hit_look != "" else dtype, is_crit)

# 적 피격 피드백 — 데미지 팝업·플래시·셰이크·틴트·임팩트 파티클.
# 카드 공격은 즉시, 토큰 공격은 VFX 명중 콜백에서 호출 (SFX·데미지 폰트 동기화).
func _apply_enemy_hit_feedback(index: int, amount: int, dtype: String, is_crit: bool) -> void:
	if index < _enemy_nodes.size() and _enemy_nodes[index]["panel"].visible:
		var panel: ColorRect = _enemy_nodes[index]["panel"]
		var popup_pos := panel.position + Vector2(SLOT_W / 2.0 - 20.0, SLOT_H / 3.0)
		if is_crit and amount > 0:
			_spawn_popup(popup_pos, "CRIT %d" % amount, Color(1.0, 0.85, 0.3), 48, "enemy_%d" % index)
		else:
			_spawn_damage_popup(popup_pos, amount, amount == 0, "enemy_%d" % index)
	var char_node = _enemy_char_nodes[index] if index < _enemy_char_nodes.size() else null
	if char_node:
		_play_hit_flash(char_node)
		_play_hit_shake(char_node, amount, 1)  # 몬스터 — 영웅이 친 방향 (우측) 으로 밀림
		if amount > 0:
			_play_pixel(char_node, "hurt")
		if dtype == "ice":
			_apply_frozen_tint(char_node)
		elif dtype == "fire":
			_apply_scorched_tint(char_node)
		elif dtype == "poison" or dtype == "acid_spray":
			_apply_poisoned_tint(char_node)
		elif dtype == "explosive":
			_apply_scorched_tint(char_node)
		if char_node.has_node("AnimationPlayer"):
			var ap: AnimationPlayer = char_node.get_node("AnimationPlayer")
			if ap.has_animation("hurt"):
				ap.play("hurt")
	if amount > 0 and char_node and _caster_beam_script(dtype) == null:
		var spark_pos: Vector2 = char_node.global_position + _impact_jitter()
		_spawn_impact_particles(spark_pos, amount, false, dtype)

# ── 킬캠 + parallax sway (M7.5 깊이감) ──────────────────────────────
# 킬캠: 처치/사망 시 슬로우 + 카메라 줌인. GameSettings.kill_cam_enabled 옵션.
# parallax sway: ParallaxBackground.scroll_offset 직접 변경 — 카메라 미사용 → UI/캐릭터 안 흔들림
var _camera: Camera2D = null
const _KC_HOME_POS := Vector2(960, 540)
var _kill_cam_active: bool = false
var _kill_cam_previous_time_scale: float = 1.0
var _scene_bg: Node2D = null  # SceneBackground (Node2D, _back/_front 두 ParallaxBackground 보유)
var _weather_fx: Node2D = null

# ── 차례 카메라 줌 시스템 (영웅 차례 줌인 / 드래그·VFX 줌아웃 / 적 차례 멀리) ──
enum CamState { IDLE_FAR, HERO_FOCUS, DRAGGING, VFX_PLAYING }
var _cam_state: int = CamState.IDLE_FAR
const CAM_ZOOM_HERO := Vector2(1.5, 1.5)  # 픽셀 그림의 점 하나가 화면 3픽셀이 되는 배율
const CAM_ZOOM_FAR := Vector2.ONE
const CAM_TWEEN_TIME := 0.3
const CAM_VFX_TIMEOUT := 3.0  # VFX 카운터 fallback (모든 VFX 가 가장 오래 가도 3s 안에 끝남)
var _cam_tween: Tween = null
var _active_vfx_count: int = 0
var _card_motions: int = 0       # 무기가 닿기를 기다리는 카드 수

func _is_vfx_node(node: Node) -> bool:
	var script = node.get_script()
	return script != null and script.resource_path.contains("scenes/vfx/")

func _on_child_entered_vfx_track(node: Node) -> void:
	if _is_vfx_node(node):
		_active_vfx_count += 1
		_pixel_fx.adopt(node)

func _on_child_exited_vfx_track(node: Node) -> void:
	if not _is_vfx_node(node):
		return
	_active_vfx_count -= 1
	if _active_vfx_count <= 0:
		_active_vfx_count = 0
		# 모든 VFX 노드 종료 — 카메라 복귀 시도 (DRAGGING 으로 전환됐으면 _cam_on_vfx_ended 안에서 skip)
		_cam_on_vfx_ended()

func _cam_tween_time() -> float:
	# 시간 = base / speed_multiplier (값이 클수록 빨라짐)
	var gs := get_node_or_null("/root/GameSettings")
	var mul: float = gs.cam_zoom_speed_multiplier if gs else 1.0
	if mul <= 0.0:
		mul = 1.0
	return CAM_TWEEN_TIME / mul

func _hero_zoom_disabled() -> bool:
	var gs := get_node_or_null("/root/GameSettings")
	return gs != null and not gs.hero_zoom_enabled

func _cam_zoom_to_hero(hid: String) -> void:
	if _kill_cam_active or _camera == null:
		return
	# 영웅 줌인 옵션 off — 줌아웃 유지
	if _hero_zoom_disabled():
		_cam_zoom_out()
		return
	if not _hero_char_nodes.has(hid):
		return
	var node: Node2D = _hero_char_nodes[hid]
	if not is_instance_valid(node):
		return
	if _cam_tween:
		_cam_tween.kill()
	var t: float = _cam_tween_time()
	_cam_tween = create_tween().set_parallel(true)
	_cam_tween.tween_property(_camera, "zoom", CAM_ZOOM_HERO, t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_cam_tween.tween_property(_camera, "position", _hero_focus_cam_pos(node.global_position), t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# 영웅 줌인 시 카메라 위치. 영웅을 가운데 두되, 화면 오른쪽 끝에 반쯤 걸리는 적 칸이 있으면
# 그 칸이 다 보이도록 카메라를 옮긴다. 그러면 영웅 칸이 화면 밖으로 밀릴 때는 대신 그 칸을 화면 밖으로 뺀다.
func _hero_focus_cam_pos(hero_pos: Vector2) -> Vector2:
	var half_w: float = WINDOW_W * 0.5 / CAM_ZOOM_HERO.x
	var hero_left: float = hero_pos.x - SLOT_W / 2.0
	var lefts: Array = []
	for i in range(_enemy_nodes.size()):
		var entry: Dictionary = _enemy_nodes[i]
		if not entry.is_empty() and entry.has("base_positions") and BattleManager.is_enemy_alive(i):
			lefts.append(float(entry["base_positions"]["panel"].x))
	lefts.sort()
	var cam_x: float = hero_pos.x
	for left in lefts:
		var right: float = left + SLOT_W
		if left >= cam_x + half_w or right <= cam_x + half_w:
			continue  # 화면 밖이거나 이미 다 보임
		if right - 2.0 * half_w <= hero_left:
			cam_x = right - half_w
		else:
			cam_x = left - half_w
			break
	return Vector2(cam_x, hero_pos.y)

func _cam_zoom_out() -> void:
	if _kill_cam_active or _camera == null:
		return
	if _cam_tween:
		_cam_tween.kill()
	var t: float = _cam_tween_time()
	_cam_tween = create_tween().set_parallel(true)
	_cam_tween.tween_property(_camera, "zoom", CAM_ZOOM_FAR, t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_cam_tween.tween_property(_camera, "position", _KC_HOME_POS, t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func _cam_on_hero_turn_start(hid: String) -> void:
	# PRE 단계 토큰(병사) VFX 가 아직 재생 중이면 — 영웅 줌인을 보류하고 전체 뷰 유지.
	# VFX 종료 시 _on_child_exited_vfx_track → _cam_on_vfx_ended → _cam_try_return_to_hero 가 줌인 처리.
	if _active_vfx_count > 0 or _soldiers.busy():
		_cam_state = CamState.VFX_PLAYING
		_cam_try_return_to_hero()
		return
	_cam_state = CamState.HERO_FOCUS
	_cam_zoom_to_hero(hid)
	_start_enemy_sidebar_transition(0.0 if _hero_zoom_disabled() else 1.0)

func _cam_on_enemy_turn_start() -> void:
	_cam_state = CamState.IDLE_FAR
	_cam_zoom_out()
	_start_enemy_sidebar_transition(0.0)

func _cam_on_drag_started() -> void:
	# VFX 중에 새 드래그 시작 — DRAGGING 우선 (VFX 종료 후 영웅 복귀 안 됨)
	_cam_state = CamState.DRAGGING
	_cam_zoom_out()
	_start_enemy_sidebar_transition(0.0)

func _cam_on_drag_canceled() -> void:
	# 카드 사용 안 됐을 때 — DRAGGING 상태일 때만 영웅 복귀
	if _cam_state != CamState.DRAGGING:
		return
	var hid: String = BattleManager.get_current_hero_id()
	if hid != "":
		_cam_state = CamState.HERO_FOCUS
		_cam_zoom_to_hero(hid)
		_start_enemy_sidebar_transition(0.0 if _hero_zoom_disabled() else 1.0)
	else:
		_cam_state = CamState.IDLE_FAR
		_cam_zoom_out()
		_start_enemy_sidebar_transition(0.0)

func _cam_on_card_played() -> void:
	# 카드 사용 직후 — VFX 재생 상태로 전환 (이미 줌아웃 유지)
	_cam_state = CamState.VFX_PLAYING
	# 짧은 fallback — VFX 가 아예 생성 안 되는 카드 (POWER 등) 대비. 0.5s 후 카운터 0 이면 복귀.
	get_tree().create_timer(0.5).timeout.connect(_cam_check_vfx_complete, CONNECT_ONE_SHOT)

func _cam_check_vfx_complete() -> void:
	# VFX 카운터가 0 이고 아직 VFX_PLAYING 이면 즉시 복귀 (비-VFX 카드 사용 후)
	if _active_vfx_count == 0 and _cam_state == CamState.VFX_PLAYING:
		_cam_try_return_to_hero()

func _cam_on_vfx_ended() -> void:
	# 모든 VFX 노드 종료 — VFX_PLAYING 상태일 때만 복귀 (DRAGGING 우선)
	if _cam_state == CamState.VFX_PLAYING:
		_cam_try_return_to_hero()

func _cam_try_return_to_hero() -> void:
	# 아직 VFX 진행 중이면 skip (child_exited 가 종료 시 다시 호출)
	if _active_vfx_count > 0:
		return
	# DRAGGING 으로 전환됐으면 skip — 새 드래그 우선
	if _cam_state != CamState.VFX_PLAYING:
		return
	# 영웅의 무기가 아직 닿지 않았거나 병사가 아직 쏘지 않았으면 조금 뒤 다시 본다 (그동안은 이펙트가 없다)
	if _card_motions > 0 or _soldiers.busy():
		get_tree().create_timer(0.2).timeout.connect(_cam_check_vfx_complete, CONNECT_ONE_SHOT)
		return
	var hid: String = BattleManager.get_current_hero_id()
	if hid != "":
		_cam_state = CamState.HERO_FOCUS
		_cam_zoom_to_hero(hid)
		_start_enemy_sidebar_transition(0.0 if _hero_zoom_disabled() else 1.0)
	else:
		_cam_state = CamState.IDLE_FAR
		_cam_zoom_out()
		_start_enemy_sidebar_transition(0.0)

# ── 적 패널 일부 UI 사이드바 트윈 (영웅 줌인 시) ──
# 화면 좌표 → self(BattleScene) 좌표 — 카메라 zoom/position 역변환
func _screen_to_self(screen_pos: Vector2) -> Vector2:
	if _camera == null:
		return screen_pos
	var vp_center := Vector2(WINDOW_W, WINDOW_H) * 0.5
	return (screen_pos - vp_center) / _camera.zoom + _camera.position

func _update_enemy_sidebar_positions() -> void:
	if _kill_cam_active:
		return  # 킬캠 중에는 사이드바 갱신 정지 (마지막 위치 freeze)
	for i in range(_enemy_nodes.size()):
		var entry: Dictionary = _enemy_nodes[i]
		if entry.is_empty() or not entry.has("base_positions"):
			continue
		_apply_enemy_sidebar_to_entry(entry, i)

var _sidebar_count: int = 0  # 목록에 있는 적의 수 (칸 사이 거리를 정한다)
var _sidebar_status_x: Dictionary = {}  # 목록 칸 번호 → 상태 줄 왼쪽 끝 (화면 좌표)

func _sidebar_panel_pos(idx: int, count: int) -> Vector2:
	var gap: float = clampf((SIDEBAR_X - SIDEBAR_LEFT) / maxf(1.0, count - 1.0), SIDEBAR_SLOT_HSPACE_MIN, SIDEBAR_SLOT_HSPACE_MAX)
	return Vector2(maxf(SIDEBAR_X, SIDEBAR_LEFT + (count - 1) * gap) - idx * gap, SIDEBAR_Y)

func _apply_enemy_sidebar_to_entry(entry: Dictionary, slot_idx: int) -> void:
	var bp: Dictionary = entry["base_positions"]
	var panel_base: Vector2 = bp.get("panel", Vector2.ZERO)
	# 적별 transition_t — visible 적은 0 유지 (base), 안 보이는 적만 1 (사이드바)
	var t: float = entry.get("transition_t", 0.0)
	# 사이드바 활성 시 적 base panel/btn 의 mouse hit 차단 비활성 (사이드바 노드 hover 위해)
	var sidebar_mode: bool = t > 0.5
	var panel_node = entry.get("panel")
	if panel_node != null and is_instance_valid(panel_node):
		panel_node.mouse_filter = Control.MOUSE_FILTER_IGNORE if sidebar_mode else Control.MOUSE_FILTER_STOP
	var btn_node = entry.get("btn")
	if btn_node != null and is_instance_valid(btn_node):
		btn_node.mouse_filter = Control.MOUSE_FILTER_IGNORE if sidebar_mode else Control.MOUSE_FILTER_STOP
	# 사이드바 가는 적의 sequential 인덱스 (entry["sidebar_slot_idx"]) 우선. 빈칸 없이 오른쪽부터 한 줄로 놓는다.
	var sb_idx: int = entry.get("sidebar_slot_idx", slot_idx)
	var sidebar_panel_screen := _sidebar_panel_pos(sb_idx, _sidebar_count)
	var inv_zoom: Vector2 = Vector2.ONE
	if _camera != null and abs(_camera.zoom.x) > 0.001:
		inv_zoom = Vector2.ONE / _camera.zoom
	var scale_now: Vector2 = Vector2.ONE.lerp(inv_zoom, t)
	for key in ["name_lbl", "hp_bar", "hp_lbl", "block_lbl", "intent_lbl", "intent_box", "status_box", "sig_icon"]:
		var node = entry.get(key)
		if node == null or not is_instance_valid(node):
			continue
		if not bp.has(key):
			continue
		var base_pos: Vector2 = bp[key]
		# sidebar 에서 node 위치 = sidebar_panel + (node.base - panel.base)
		var sb_screen: Vector2 = sidebar_panel_screen + (base_pos - panel_base)
		if key == "status_box" and t > 0.0:  # 화면에 남은 적은 예전 칸 번호를 들고 있으니 뺀다
			# 칩이 많으면 상태 줄이 화면 오른쪽 밖이나 오른쪽 칸의 상태 줄까지 나간다. 넘친 만큼만 왼쪽으로 당긴다
			# (목록에서는 화면 배율 1 로 그려진다). 칩은 줄의 왼쪽부터 놓인다. 줄의 size 는 한번 늘면 줄지 않으니
			# 칩이 실제로 차지하는 너비로 잰다. 오른쪽 칸이 먼저 계산된다 (칸 번호는 적 번호 순).
			var limit: float = WINDOW_W if sb_idx == 0 else float(_sidebar_status_x.get(sb_idx - 1, WINDOW_W))
			sb_screen.x = minf(sb_screen.x, maxf(0.0, limit - SIDEBAR_EDGE_PAD - node.get_combined_minimum_size().x))
			_sidebar_status_x[sb_idx] = sb_screen.x
		var sb_self: Vector2 = _screen_to_self(sb_screen)
		node.position = base_pos.lerp(sb_self, t)
		node.scale = scale_now
		if key == "status_box":  # 목록으로 가지 않고 화면에 남은 적도 영웅 확대 때 긴 상태 줄이 오른쪽 밖으로 나간다
			var edge: float = _screen_to_self(Vector2(WINDOW_W - SIDEBAR_EDGE_PAD, 0.0)).x
			node.position.x = minf(node.position.x, edge - node.get_combined_minimum_size().x * scale_now.x)

func _start_enemy_sidebar_transition(target_t_global: float) -> void:
	if _enemy_sidebar_tween != null:
		_enemy_sidebar_tween.kill()
	var dur: float = _cam_tween_time()
	_enemy_sidebar_tween = create_tween().set_parallel(true)
	var hero_pos: Vector2 = _hero_focus_cam_pos(_get_current_hero_world_pos())
	# 목록으로 가는 적이 있을 때, 화면에 남는 적의 이름·HP·행동 표시가 그 목록 밑에 깔리면 함께 목록으로 보낸다
	var visible_after: Array = _enemy_nodes.map(func(e: Dictionary) -> bool: return target_t_global > 0.5 and _is_enemy_visible_after_zoom(e, hero_pos))
	var moved: bool = visible_after.has(false)
	while moved:  # 하나를 보내면 목록이 왼쪽으로 길어지니 더 없을 때까지 본다
		moved = false
		for i in range(_enemy_nodes.size()):
			if visible_after[i] and _is_enemy_label_under_sidebar(_enemy_nodes[i], hero_pos, visible_after.count(false)):
				visible_after[i] = false
				moved = true
	if target_t_global > 0.5:
		_sidebar_count = visible_after.count(false)  # 돌아갈 때는 그대로 두어 출발한 자리가 튀지 않게 한다
	var sidebar_slot_counter: int = 0  # 사이드바 가는 적 sequential 카운터 (빈칸 없이 오른쪽부터)
	for i in range(_enemy_nodes.size()):
		var entry: Dictionary = _enemy_nodes[i]
		var target_t: float = target_t_global
		# 줌인 활성 시도 + 적이 화면 안 fully visible → base 유지 (사이드바 X)
		if target_t_global > 0.5 and visible_after[i]:
			target_t = 0.0
		if target_t > 0.5:
			entry["sidebar_slot_idx"] = sidebar_slot_counter
			sidebar_slot_counter += 1
		var captured_idx: int = i
		_enemy_sidebar_tween.tween_method(
			func(v: float): _enemy_nodes[captured_idx]["transition_t"] = v,
			float(entry.get("transition_t", 0.0)), target_t, dur
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _get_current_hero_world_pos() -> Vector2:
	var hid: String = BattleManager.get_current_hero_id()
	if hid == "" or not _hero_char_nodes.has(hid):
		return _KC_HOME_POS
	var node: Node2D = _hero_char_nodes[hid]
	return node.global_position if is_instance_valid(node) else _KC_HOME_POS

# 영웅 줌인 후 카메라 가정 (_hero_focus_cam_pos + CAM_ZOOM_HERO) 으로 적 panel 이 화면 안 fully visible
func _is_enemy_visible_after_zoom(entry: Dictionary, hero_pos: Vector2) -> bool:
	var bp: Dictionary = entry["base_positions"]
	var panel_base: Vector2 = bp.get("panel", Vector2.ZERO)
	var center_self: Vector2 = panel_base + Vector2(SLOT_W, SLOT_H) / 2.0
	var vp_center := Vector2(WINDOW_W, WINDOW_H) * 0.5
	var center_screen: Vector2 = (center_self - hero_pos) * CAM_ZOOM_HERO + vp_center
	var half_w: float = SLOT_W * CAM_ZOOM_HERO.x * 0.5
	var half_h: float = SLOT_H * CAM_ZOOM_HERO.y * 0.5
	# 키가 큰 적은 이름표가 머리 위로 올라가 맨 윗줄(차례 문구, 책·설정 단추)에 닿는다. 그때도 목록으로 보낸다.
	var top_screen: float = (bp.get("intent_box", panel_base).y - hero_pos.y) * CAM_ZOOM_HERO.y + vp_center.y
	return (center_screen.x - half_w >= 0.0
			and center_screen.x + half_w <= WINDOW_W
			and top_screen >= TOP_BAR_H
			and center_screen.y + half_h <= WINDOW_H)

func _is_enemy_label_under_sidebar(entry: Dictionary, hero_pos: Vector2, count: int) -> bool:
	var bp: Dictionary = entry["base_positions"]
	var to_screen := func(p: Vector2) -> Vector2: return (p - hero_pos) * CAM_ZOOM_HERO + Vector2(WINDOW_W, WINDOW_H) * 0.5
	var right: float = to_screen.call(bp["panel"] + Vector2(SLOT_W, 0.0)).x
	var top: float = to_screen.call(bp.get("intent_box", bp["panel"])).y
	return right > _sidebar_panel_pos(count - 1, count).x and top < SIDEBAR_Y + SIDEBAR_HEIGHT

# 설정 변경 즉시 반영 — 영웅 줌인 옵션 on/off
func _on_hero_zoom_setting_changed(enabled: bool) -> void:
	if not enabled:
		# 줌인 → 줌아웃 (현재 상태와 무관하게)
		_cam_zoom_out()
		_start_enemy_sidebar_transition(0.0)
		return
	# 줌아웃 → 영웅 차례 중이면 즉시 줌인
	var hid: String = BattleManager.get_current_hero_id()
	if hid != "" and _cam_state == CamState.HERO_FOCUS:
		_cam_zoom_to_hero(hid)
		_start_enemy_sidebar_transition(1.0)

# 화면 픽셀화 — 배경과 이펙트를 캐릭터와 같은 점 크기로 보이게 한다. 이름·HP·카드는 이 위에 그려져 또렷하다.
var _pixel_pass: BackBufferCopy = null
var _pixel_fx: Node2D = null  # 이펙트를 도트로 바꿔 그리는 겹 (scenes/vfx/pixel_fx.gd)

func _setup_pixel_pass() -> void:
	_pixel_pass = BackBufferCopy.new()  # 반격 이펙트도 화면을 읽으므로, 이펙트까지 그려진 화면을 새로 담는다
	_pixel_pass.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_pixel_pass.z_index = 1199
	var rect := ColorRect.new()
	rect.position = Vector2(-WINDOW_W, -WINDOW_H)  # 킬캠이 구석을 비춰도 빈 곳이 없게 넉넉히
	rect.size = Vector2(WINDOW_W, WINDOW_H) * 3.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = ShaderMaterial.new()
	rect.material.shader = _PIXEL_PASS_SHADER
	_pixel_pass.add_child(rect)
	_pixel_fx = _PixelFx.new()
	_pixel_fx.setup(_ui_layer if _ui_layer else self)
	_pixel_pass.add_child(_pixel_fx)
	add_child(_pixel_pass)
	_update_pixel_pass()

# 점 격자를 월드에 붙인다 — 카메라가 움직이거나 커져도 점이 캐릭터의 점과 맞는다.
func _update_pixel_pass() -> void:
	_pixel_pass.visible = PixelSprite.enabled
	var xf: Transform2D = get_viewport().get_final_transform() * get_canvas_transform()
	var mat: ShaderMaterial = _pixel_pass.get_child(0).material
	mat.set_shader_parameter("dot_px", PixelSprite.DOT * xf.get_scale().x)
	mat.set_shader_parameter("origin", xf.origin)

func _setup_kill_cam() -> void:
	_camera = Camera2D.new()
	_camera.position = _KC_HOME_POS
	_camera.zoom = Vector2.ONE
	add_child(_camera)
	_camera.make_current()  # tree 에 attach 후 호출

# 배틀 인트로 — 1초 줌아웃 유지 + 타이틀 라벨에 "전투!" 표시
func _play_battle_intro() -> void:
	if _message_label:
		_message_label.text = tr("battle.msg_intro")
	await get_tree().create_timer(1.0).timeout
	if _message_label:
		_message_label.text = ""

# Shift+Y 디버그 — 모든 fg sprite + 캐릭터 노드 박스 + (x,y,z) 라벨 표시/숨김
var _bg_debug_overlay: Node2D = null

func toggle_bg_debug() -> void:
	if _bg_debug_overlay and is_instance_valid(_bg_debug_overlay):
		_bg_debug_overlay.queue_free()
		_bg_debug_overlay = null
		return
	_bg_debug_overlay = Node2D.new()
	_bg_debug_overlay.z_index = 5000
	add_child(_bg_debug_overlay)
	# 재귀로 모든 Sprite2D 잡기 — fg(직접 자식) + _back ParallaxLayer 안 SVG(large/medium) 도 포함
	# critter(bird) 는 제외 — Sprite2D 지만 _critters Node2D 자식 (재귀로 잡지만 라벨 구분)
	_collect_bg_sprites(self)
	# 캐릭터 노드들
	for hero_id in _hero_char_nodes:
		var n: Node2D = _hero_char_nodes[hero_id]
		if is_instance_valid(n):
			_draw_bg_debug_box(n, "HERO_%s" % hero_id, Color(0.4, 0.85, 1.0))
	for i in _enemy_char_nodes.size():
		var en: Node2D = _enemy_char_nodes[i]
		if is_instance_valid(en):
			_draw_bg_debug_box(en, "ENEMY_%d" % i, Color(1.0, 0.4, 0.4))

# 재귀로 모든 Sprite2D 수집 — debug overlay/critter sprite 자체는 제외
func _collect_bg_sprites(node: Node) -> void:
	for child in node.get_children():
		if child == _bg_debug_overlay:
			continue
		if child is Sprite2D:
			# SVG 오브젝트만 표시 (texture path 가 backgrounds/objects/ 이거나 직접 자식 fg)
			var spr := child as Sprite2D
			var tex_path := ""
			if spr.texture and spr.texture.resource_path:
				tex_path = spr.texture.resource_path
			if tex_path.contains("backgrounds/objects") or tex_path.contains("pixel/bg/"):
				var tag := "BG"
				if child.get_parent() == self:
					tag = "FG"
				_draw_bg_debug_box(child, tag, Color(1.0, 0.85, 0.2))
		# 재귀 (CanvasLayer, Node2D, ParallaxBackground/Layer 등)
		if child.get_child_count() > 0:
			_collect_bg_sprites(child)

# 노드의 시각 박스 그리기 — Sprite2D 는 get_rect()(centered/offset 자동 보정) 사용,
# 그 외 Node2D 는 추정 박스 (panel 영역).
func _draw_bg_debug_box(node: Node2D, label: String, color: Color) -> void:
	var r: Rect2
	if node is Sprite2D:
		var lr: Rect2 = (node as Sprite2D).get_rect()  # local (centered/offset 적용)
		r = Rect2(node.global_position + lr.position * node.scale, lr.size * node.scale)
	else:
		# Node2D — 예상 박스 (영웅/적 panel 240×280 가정, 발 = position.y + 96)
		r = Rect2(node.global_position - Vector2(60, 96), Vector2(120, 192))
	# 외곽선 Line2D
	var line := Line2D.new()
	line.points = PackedVector2Array([
		r.position, Vector2(r.end.x, r.position.y),
		r.end, Vector2(r.position.x, r.end.y), r.position,
	])
	line.default_color = color
	line.width = 2.0
	_bg_debug_overlay.add_child(line)
	# 라벨 — 상단에 (x, y, z, foot)
	var foot_y := int(r.end.y)
	var lbl := Label.new()
	lbl.text = "%s\nx=%d  pos.y=%d  z=%d  foot=%d" % [
		label, int(node.global_position.x), int(node.global_position.y), node.z_index, foot_y,
	]
	lbl.position = Vector2(r.position.x, r.position.y - 50)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	_bg_debug_overlay.add_child(lbl)

# 캐릭터 영역 Rect2 array — fg 충돌 검사용 (UI 는 z_index 1000 이라 fg 가 가릴 수 없음 → 제외).
# anchor_y < rect.end.y 인 sprite 는 캐릭터 뒤(z 작음)라 어차피 안 가려서 통과됨.
func _build_bg_occupied_rects() -> Array:
	var rects: Array = []
	for i in 3:
		var p: Vector2 = (get_node("HeroSlot%d" % (i + 1)) as Marker2D).position
		rects.append(Rect2(p.x, p.y, SLOT_W, SLOT_H))
	for i in 6:
		var p: Vector2 = (get_node("EnemySlot%d" % (i + 1)) as Marker2D).position
		rects.append(Rect2(p.x, p.y, SLOT_W, SLOT_H))
	return rects

# 타원 그림자 (Polygon2D 24각형). target 의 자식으로 추가. 생성된 노드 반환 (캐릭터 사망 시 제거용).
func _add_ground_shadow(target: Node, pos: Vector2, rx: float, ry: float, alpha: float, z_idx: int) -> Polygon2D:
	var shadow := Polygon2D.new()
	shadow.color = Color(0, 0, 0, alpha)
	var pts := PackedVector2Array()
	for i in 24:
		var a: float = TAU * float(i) / 24.0
		pts.append(pos + Vector2(cos(a) * rx, sin(a) * ry))
	shadow.polygon = pts
	shadow.z_index = z_idx
	target.add_child(shadow)
	return shadow


# 현재 act 의 신화 키 (parallax 배경 팔레트용)
func _current_mythology() -> String:
	var gm := get_node_or_null("/root/GameManager")
	if gm == null:
		return "greek"
	var act_idx: int = gm.current_act - 1
	var pool: Array = gm.act_mythologies
	if act_idx >= 0 and act_idx < pool.size():
		return pool[act_idx]
	return "greek"

func _update_camera_sway(_delta: float) -> void:
	# parallax 보정 비활성화 — 캐릭터/바닥은 안 움직이는데 fg/bg 만 움직이면 어색.
	# 평상시 sway X, shake 시 모든 자식 같이 이동 (battle_scene.position 변경 효과).
	pass

# 디버그용 — kill_cam_enabled 설정 무관하게 강제 실행 (Shift+K 단축키)
func debug_play_kill_cam(target_pos: Vector2) -> void:
	if _kill_cam_active or _camera == null:
		return
	_run_kill_cam(target_pos)

func _play_kill_cam(target_pos: Vector2) -> void:
	# autoload 안전 접근 (CLI 테스트 환경 회피)
	var gs := get_node_or_null("/root/GameSettings")
	if gs == null or not gs.kill_cam_enabled:
		return
	if _kill_cam_active or _camera == null:
		return
	_run_kill_cam(target_pos)

func _run_kill_cam(target_pos: Vector2) -> void:
	_kill_cam_active = true
	_kill_cam_previous_time_scale = Engine.time_scale
	Engine.time_scale = 0.3
	# 균일 줌 — 2D parallax 만으로 dolly 효과 흉내는 ground/sky 좌표계 변형 야기. HD-2D 까지 가야 함.
	var tw_in := create_tween().set_parallel(true)
	tw_in.tween_property(_camera, "zoom", Vector2.ONE * 1.5, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_in.tween_property(_camera, "position", target_pos, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw_in.finished
	# slowmo 유지 (scaled 0.18s ≈ unscaled 0.6s)
	await get_tree().create_timer(0.18).timeout
	# 줌아웃 — 정상 속도로 복귀
	Engine.time_scale = _kill_cam_previous_time_scale
	var tw_out := create_tween().set_parallel(true)
	tw_out.tween_property(_camera, "zoom", Vector2.ONE, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw_out.tween_property(_camera, "position", _KC_HOME_POS, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await tw_out.finished
	_kill_cam_active = false

func _exit_tree() -> void:
	# Leaving a lesson during the death camera cancels this scene's coroutine.
	# Restore the global speed even when its normal cleanup never resumes.
	if _kill_cam_active:
		Engine.time_scale = _kill_cam_previous_time_scale

# lightning 빔을 사망 연출 지연용으로 등록 — 빔이 사라지면 자동 정리
func _register_lit_death_beam(key: String, beam: Node2D) -> void:
	_lit_death_beam[key] = beam
	beam.tree_exited.connect(func() -> void:
		if _lit_death_beam.get(key) == beam:
			_lit_death_beam.erase(key))

# lightning으로 죽은 경우 사망 연출을 빔 임팩트 시점까지 지연, 아니면 즉시 실행
func _run_or_defer_death(key: String, death_fx: Callable) -> void:
	var beam = _lit_death_beam.get(key)
	if is_instance_valid(beam):
		beam.screen_effect.connect(death_fx)
	else:
		death_fx.call()

func _fade_out_ground_shadow(char_node: Node) -> void:
	if char_node == null or not char_node.has_meta("ground_shadow"):
		return
	var sh: Node = char_node.get_meta("ground_shadow")
	if not is_instance_valid(sh):
		return
	var tw := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(sh, "modulate:a", 0.0, 0.4)
	tw.tween_callback(sh.queue_free)
	char_node.remove_meta("ground_shadow")

func _on_enemy_died(index: int) -> void:
	var char_node = _enemy_char_nodes[index] if index < _enemy_char_nodes.size() else null
	var enemy_res: Resource = BattleManager.get_enemy(index)
	var is_boss: bool = enemy_res != null and enemy_res.grade == EnemyResource.Grade.BOSS
	var death_fx := func() -> void:
		AudioManager.play_sfx("enemy_death")
		_update_enemy_ui(index)
		_update_persistent_enthrall_vfx("enemy_%d" % index, 0)  # 반함 중 사망 — 하트 오라 정리
		_update_persistent_stun_vfx("enemy_%d" % index, 0)  # 스턴 중 사망 — 별 정리
		_fade_out_ground_shadow(char_node)
		if char_node:
			if is_boss:
				_spawn_boss_death(char_node.global_position, _foot_pos(char_node))
			else:
				_spawn_death_dissolve(char_node.global_position)
			# AnimationPlayer 'death' 는 sprite 를 안 보이게 만들기 때문에 호출하지 않음.
			# dissolve VFX 와 병행해 sprite 를 부드럽게 회색조로 (시체로 남김)
			_play_pixel(char_node, "death")
			if char_node.has_method("set_dead_grayscale"):
				char_node.set_dead_grayscale(0.6)
		# 처치 순간 킬캠 (옵션 켜져있으면)
		if char_node:
			_play_kill_cam(char_node.global_position)
	if _shots_flying.has(index):
		_held_deaths[index] = death_fx
	else:
		_run_or_defer_death("enemy_%d" % index, death_fx)

func _on_hero_died(hero_id: String) -> void:
	var death_fx := func() -> void:
		AudioManager.play_sfx("hero_death")
		_update_hero_ui(hero_id)
		_update_persistent_stun_vfx(hero_id, 0)  # 스턴 중 사망 — 별 정리
		var hand: Array = DeckManager.hand
		for i in range(min(_card_buttons.size(), hand.size())):
			if hand[i].owner_id == hero_id:
				_card_buttons[i].set_owner_dead(true)
		# 패널 흰 섬광 → 회색 페이드
		for entry in _hero_nodes:
			if entry["hero_id"] != hero_id:
				continue
			var panel: ColorRect = entry["panel"]
			panel.modulate = Color(1.5, 1.5, 1.5)
			var tw := panel.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(panel, "modulate", Color(0.4, 0.4, 0.4), 0.5)
			break
		# 스프라이트: death 애니메이션 없으면 코드 페이드아웃
		var char_node = _hero_char_nodes.get(hero_id)
		if char_node:
			_fade_out_ground_shadow(char_node)
			_spawn_death_dissolve(char_node.global_position)
			# 영웅 사망 순간 킬캠 (옵션 켜져있으면)
			_play_kill_cam(char_node.global_position)
			# 사망 스프라이트 — 페이드아웃(투명화) 대신 부드럽게 회색조 (디졸브 VFX 와 병행, 시체로 남김)
			_play_pixel(char_node, "death")
			if char_node.has_method("set_dead_grayscale"):
				char_node.set_dead_grayscale(0.6)
	_run_or_defer_death(hero_id, death_fx)

func _on_hero_revived(hero_id: String) -> void:
	# 해당 영웅 슬롯을 다시 표시하고 HP/상태 갱신
	for entry in _hero_nodes:
		if entry["hero_id"] != hero_id:
			continue
		entry["panel"].visible = true
		entry["panel"].modulate = Color(1.0, 1.0, 1.0)  # 사망 시 회색화 복원
		var rchar = _hero_char_nodes.get(hero_id)
		if rchar and rchar.has_method("clear_grayscale"):
			rchar.clear_grayscale()  # 스프라이트 회색조 원색 복구
			_play_pixel(rchar, "idle")
		entry["name_lbl"].visible = true
		entry["hp_bar"].visible = true
		entry["hp_lbl"].visible = true
		entry["block_lbl"].visible = true
		entry["status_box"].visible = true
		_update_hero_ui(hero_id)
		break
	# 스프라이트 복원 (death 애니메이션 트랙 리셋 후 idle 재생)
	var char_node = _hero_char_nodes.get(hero_id)
	if char_node != null:
		char_node.visible = true
		char_node.modulate = Color(1, 1, 1)  # 사망 페이드아웃 복원
		_spawn_revive_blessing(char_node.global_position)
		if char_node.has_node("AnimationPlayer"):
			var ap: AnimationPlayer = char_node.get_node("AnimationPlayer")
			ap.stop()
			if ap.has_animation("idle"):
				ap.play("idle")

func _spawn_banner_icon(tex: Texture2D, grad: Array, center: Vector2, sz: float, hold: float) -> void:
	if tex == null:
		return
	var ic := _disc_icon(tex, grad, int(sz))
	ic.modulate = Color(1, 1, 1, 0.0)  # fade(a)만 — 자식(원반+글리프)에 전파
	ic.z_index = 50  # _ui_layer(layer 5) 내 상단 — 암전 오버레이(layer 10/100)는 위라 함께 덮임
	ic.position = center - Vector2(sz, sz) * 0.5
	ic.size = Vector2(sz, sz)
	_ui_add(ic)
	var tw := create_tween()
	tw.tween_property(ic, "modulate:a", 1.0, 0.3)
	tw.tween_interval(hold)
	tw.tween_property(ic, "modulate:a", 0.0, 0.5)
	tw.tween_callback(ic.queue_free)

func _on_battle_won() -> void:
	_message_label.text = tr("battle.msg_victory")
	_spawn_banner_icon(IconUtils.get_toast_icon("victory"), [Color(1.0, 0.89, 0.48), Color(0.88, 0.6, 0.12)], Vector2(WINDOW_W / 2.0, 132.0), 92.0, 1.5)
	_set_end_turn_btn_disabled(true)
	# 튜토리얼 승리 — 보상 화면 대신 배운 것을 정리해 보여 준다
	if _tutorial != null:
		if _drag_card != null:
			_cleanup_drag()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_tutorial.finish()
		return
	_selected_card = null
	# 드래그 중 전투 종료 시 마우스 hidden 잔존 방지 — 드래그 정리
	if _drag_card != null:
		_cleanup_drag()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for entry in _enemy_nodes:
		entry["btn"].disabled = true
	while not _shots_flying.is_empty():  # 날아가는 발이 다 맞고 적이 쓰러진 뒤부터 센다
		await get_tree().process_frame
		if not is_inside_tree():
			return
	# 마지막 적 사망 연출 — 보스면 boss_death VFX 전체 시퀀스(약 4.5s) 대기, 일반은 1.5s
	var has_boss: bool = false
	for i in range(BattleManager.get_enemy_count()):
		var e: Resource = BattleManager.get_enemy(i)
		if e != null and e.grade == EnemyResource.Grade.BOSS:
			has_boss = true
			break
	var wait_t: float = 4.5 if has_boss else 1.5
	await get_tree().create_timer(wait_t).timeout
	if not is_inside_tree():
		return
	# 1.5s 대기 중 새 드래그 시도로 mouse HIDDEN 됐을 수 있음 — 씬 전환 직전 보험
	if _drag_card != null:
		_cleanup_drag()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameManager.complete_battle(true)

func _on_battle_lost() -> void:
	if _lose_played:
		return
	_lose_played = true
	# 튜토리얼 패배 — 결과 화면 대신 다시 할지 묻는다
	if _tutorial != null:
		if _drag_card != null:
			_cleanup_drag()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_set_end_turn_btn_disabled(true)
		_tutorial.fail()
		return
	AudioManager.play_sfx("battle_lost")
	# 드래그 중 전투 종료 시 마우스 hidden 잔존 방지
	if _drag_card != null:
		_cleanup_drag()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_end_turn_btn_disabled(true)
	_selected_card = null
	for entry in _enemy_nodes:
		entry["btn"].disabled = true
	# 영웅 사망 트윈이 보이도록 대기
	await get_tree().create_tween().tween_interval(0.6).finished
	# 화면 어두워지기 + 패배 라벨 페이드인
	await _play_defeat_overlay()
	# 라벨이 잠시 머문 뒤 결과 화면으로 넘어간다
	await get_tree().create_tween().tween_interval(1.0).finished
	GameManager.complete_battle(false)

func _play_defeat_overlay() -> Signal:
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.name = "_DefeatOverlay"
	add_child(layer)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.0)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)

	var lbl := Label.new()
	lbl.text = tr("battle.msg_defeat")
	lbl.theme_type_variation = "TitleLabel"
	lbl.add_theme_font_size_override("font_size", 72)
	lbl.add_theme_color_override("font_color", SacredPalette.BLOOD_300)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	lbl.offset_left  = -400.0
	lbl.offset_right =  400.0
	lbl.offset_top   =  -60.0
	lbl.offset_bottom =  60.0
	lbl.modulate.a = 0.0
	lbl.scale = Vector2(1.2, 1.2)
	layer.add_child(lbl)

	var dsk := _disc_icon(IconUtils.get_toast_icon("defeat"), [Color(0.85, 0.23, 0.25), Color(0.62, 0.62, 0.66)], 104)
	dsk.modulate = Color(1, 1, 1, 0.0)  # 흰색 — fade(a)만 (자식 전파)
	dsk.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dsk.offset_left = -52.0
	dsk.offset_right = 52.0
	dsk.offset_top = -168.0
	dsk.offset_bottom = -64.0
	layer.add_child(dsk)
	var dtw := create_tween()
	dtw.tween_interval(0.3)
	dtw.tween_property(dsk, "modulate:a", 0.9, 0.6)

	var tw := layer.create_tween().set_parallel(true)
	tw.tween_property(dim, "color:a", 0.88, 0.6)
	tw.tween_property(lbl, "modulate:a", 1.0, 0.5).set_delay(0.2)
	tw.tween_property(lbl, "scale", Vector2(1.0, 1.0), 0.5) \
		.set_delay(0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tw.finished

# ─────────────────────────────────────────────
# 카드 효과 텍스트 헬퍼
# ─────────────────────────────────────────────

func _signature_still_active(myth: String, enemy_status: Dictionary) -> bool:
	# 1회성 시그니처는 발동 후 숨김 (norse 라그나로크). 나머지는 alive 동안 항상 활성.
	match myth:
		"norse":
			return not enemy_status.get("norse_ragnarok_fired", false)
		_:
			return true

func _format_death_rattle_tooltip(dt: Resource) -> String:
	# 동적 툴팁: death_trigger IntentResource 효과 설명
	var prefix: String = tr("status.death_rattle.prefix")
	var v: int = dt.value
	var target_all: bool = dt.target == IntentRes.TargetType.ALL
	match dt.action_type:
		IntentRes.ActionType.DEBUFF:
			var sname: String = tr("status.%s.name" % dt.status_type)
			var tgt: String = tr("battle.target.all_hero") if target_all else tr("battle.target.hero")
			return "%s %s %s +%d" % [prefix, tgt, sname, v]
		IntentRes.ActionType.ATTACK:
			var tgt2: String = tr("battle.target.all_hero") if target_all else tr("battle.target.hero")
			return "%s %s %d %s" % [prefix, tgt2, v, tr("battle.damage")]
		IntentRes.ActionType.BUFF_ALLY:
			var sname2: String = tr("status.%s.name" % dt.status_type)
			return "%s %s %s +%d" % [prefix, tr("battle.target.ally"), sname2, v]
		_:
			return tr("status.death_rattle.desc")

# 적 enemy_index → 한글 적 이름 (tooltip 표시용). 적이 사망/이상 시 "?" 폴백.
func _get_enemy_name_for_tooltip(enemy_index: int) -> String:
	var er: Resource = BattleManager.get_enemy(enemy_index)
	if er == null:
		return "?"
	var name_key: String = er.enemy_name
	return tr(name_key) if name_key != "" else "?"

# 영웅 hero_id → 한글 영웅 이름 (tooltip 표시용).
func _get_hero_name_for_tooltip(hero_id: String) -> String:
	if TeamManager == null:
		return hero_id
	for hero in TeamManager.heroes:
		if hero.hero_id == hero_id:
			return tr(hero.hero_name) if hero.hero_name != "" else hero_id
	return hero_id

func _make_status_label(key: String, val: int, status: Dictionary) -> Control:
	var tex: Texture2D = IconUtils.get_status_icon(key)
	# placeholder 가 1개 (단일 val) 인 status 만 default format. 2개 이상은 elif 분기가 처리 (charm_resistance 등).
	var raw_desc: String = tr("status.%s.desc" % key)
	var n_placeholders: int = raw_desc.count("%d") + raw_desc.count("%s") + raw_desc.count("%f")
	var tooltip: String = raw_desc.replace("%%", "%")
	if n_placeholders == 1:
		tooltip = raw_desc % val
	# speed_bonus / speed_penalty — 각 instance 별 "+N/M턴" list tooltip
	if key in ["speed_bonus", "speed_penalty"] and typeof(status.get(key, null)) == TYPE_ARRAY:
		var lines: Array[String] = []
		var sign_str: String = "+" if key == "speed_bonus" else "-"
		for ins in status[key]:
			if ins.get("dur", 0) == -1:
				lines.append(tr("effect.v3.permanent_speed").replace("{amount}", str(ins.get("value", 0))))
			else:
				lines.append(tr("status.speed_instance_format") % [sign_str, int(ins.get("value", 0)), int(ins.get("dur", 0))])
		tooltip = "%s\n  " % _trf("status.%s.desc" % key, val) + "\n  ".join(lines)
	# taunt — 부여자(source) 에 따라 tooltip 의 이름 분기.
	# - 영웅 status 에 적용: source = enemy_index (int) → 적 이름 표시
	# - 적 status 에 적용: source = hero_id (string) → 영웅 이름 표시
	# 양쪽 다 "X 의 도발 — 시전자만 공격 가능" 의미. 게이머 UI 통일.
	elif key == "taunt":
		var src = status.get("taunt_source", null)
		var src_name: String = ""
		if typeof(src) == TYPE_STRING and src != "":
			src_name = _get_hero_name_for_tooltip(src)
		elif typeof(src) == TYPE_INT and src >= 0:
			src_name = _get_enemy_name_for_tooltip(src)
		if src_name != "":
			tooltip = tr("status.taunt.desc.locked") % src_name
		else:
			tooltip = tr("status.taunt.desc")
	# charm_resistance — 저항값과 함께 동적으로 계산된 매혹 임계값 표시
	elif key == "charm_resistance":
		var threshold: int = BattleManager.charm_threshold_for_resistance(val)
		tooltip = tr("status.charm_resistance.desc") % [val, threshold]
	# poison_dmg — 피해량 + 남은 지속 턴 수 동적 표시
	elif key == "poison_dmg":
		var dur: int = status.get("poison_dur", 0)
		tooltip = tr("status.poison_dmg.desc") % [val, dur]
	elif key == "duel_lock":
		var duelist := _get_hero_name_for_tooltip(status.get("duel_lock_owner", ""))
		tooltip = tr("status.duel_lock.desc") % [duelist, val]
	# marked_by — Array. 적용 대상 (영웅/적) 으로 desc 분기.
	# - 영웅 status: Array of enemy_index → 적 공격이 그 영웅에 치명타 +30%
	# - 적 status: Array of hero_id → 모든 영웅 공격이 그 적에 치명타 +30%
	elif key == "marked_by":
		var arr_m: Array = status.get("marked_by", [])
		if arr_m.size() > 0:
			# arr 원소 타입으로 판단 — int (영웅 status) vs string (적 status)
			var first = arr_m[0]
			if typeof(first) == TYPE_STRING:
				tooltip = tr("status.marked_by.desc.on_enemy")
			else:
				tooltip = tr("status.marked_by.desc.on_hero")

	if tex != null:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 1)
		hbox.custom_minimum_size = Vector2(0, 20)
		hbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hbox.mouse_filter = Control.MOUSE_FILTER_STOP
		SacredTheme.attach_tooltip(hbox, tooltip)

		var icon := TextureRect.new()
		icon.texture = tex
		IconUtils.fit_icon(icon, 20.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(icon)

		# counter_pending — 중첩 X binary status. 수치 표시 안 함.
		if key != "counter_pending":
			var lbl := Label.new()
			if key == "poison_dmg":
				var dur: int = status.get("poison_dur", 0)
				lbl.text = "%d/%d" % [val, dur]
			elif key == "charm":
				# 조종 덱: 반함까지 남은 양이 보이도록 현재 매혹/임계치
				lbl.text = "%d/%d" % [val, BattleManager.charm_threshold_for_resistance(int(status.get("charm_resistance", 0)))]
			else:
				lbl.text = "%d" % val
			lbl.theme_type_variation = "EyebrowLabel"
			# 하늘·달처럼 밝은 배경 위에서도 읽히게 체력 숫자와 같은 밝은 글자 + 어두운 외곽선
			_outline_hud_label(lbl, SacredPalette.BONE_100)
			lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.add_child(lbl)
			BattleDots.attach_text(lbl)

		return hbox

	# 아이콘 없으면 이모지 fallback
	var fallback_lbl := Label.new()
	if key == "poison_dmg":
		var dur: int = status.get("poison_dur", 0)
		fallback_lbl.text = "☠%d/%d" % [val, dur]
	elif key == "charm":
		fallback_lbl.text = "♥%d/%d" % [val, BattleManager.charm_threshold_for_resistance(int(status.get("charm_resistance", 0)))]
	else:
		fallback_lbl.text = "%s%d" % [STATUS_EMOJI.get(key, key), val]
	fallback_lbl.theme_type_variation = "EyebrowLabel"
	_outline_hud_label(fallback_lbl, SacredPalette.BONE_100)
	SacredTheme.attach_tooltip(fallback_lbl, tooltip)
	fallback_lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	fallback_lbl.custom_minimum_size = Vector2(0, 18)
	fallback_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fallback_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fallback_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	return fallback_lbl

# 장치가 상태 Dictionary 에 둔 내부 값(mech_…)은 아이콘으로 그리지 않는다.
# 약점(weakness_…)은 hero_weakness 장치가 있으면 그 장치의 표시 칩이 대신 그린다.
func _is_mech_status(key: String) -> bool:
	return key.begins_with("mech_") or (key.begins_with("weakness_") and BattleManager.mech_has_global("hero_weakness"))

func _refresh_status_icons_hero(hero_id: String) -> void:
	var box: HBoxContainer = _hero_status_containers.get(hero_id)
	if box == null:
		return
	for child in box.get_children():
		child.queue_free()
	var status: Dictionary = BattleManager.get_hero_status(hero_id)
	# T3-MARK: marked_by Array — 비어있지 않으면 마커 아이콘 별도 표시
	var marked_by: Array = status.get("marked_by", [])
	if marked_by.size() > 0:
		box.add_child(_make_status_label("marked_by", marked_by.size(), status))
	for r: Dictionary in BattleManager.mech_hero_readouts(hero_id):
		box.add_child(_make_readout_chip(r))
	for key in status:
		if key in STATUS_INTERNAL_KEYS or key == "marked_by" or _is_mech_status(key):
			continue
		# speed_bonus / speed_penalty — Array of {value, dur}. 합산값으로 label 생성
		if key in ["speed_bonus", "speed_penalty"] and typeof(status[key]) == TYPE_ARRAY:
			var total: int = 0
			for ins in status[key]:
				total += int(ins.get("value", 0))
			if total > 0:
				box.add_child(_make_status_label(key, total, status))
			continue
		if typeof(status[key]) != TYPE_INT:
			continue
		var val: int = status[key]
		if val <= 0:
			continue
		box.add_child(_make_status_label(key, val, status))

func _refresh_status_icons_enemy(index: int) -> void:
	if index >= _enemy_status_containers.size():
		return
	var box: HBoxContainer = _enemy_status_containers[index]
	if box == null:
		return
	for child in box.get_children():
		child.queue_free()
	# 카드 카운터를 먼저 표시 (발동 순서 고정)
	var cinfo: Dictionary = BattleManager.get_enemy_counter(index)
	if not cinfo.is_empty():
		var hbox := HBoxContainer.new()
		hbox.custom_minimum_size = Vector2(0, 18)
		hbox.mouse_filter = Control.MOUSE_FILTER_STOP
		SacredTheme.attach_tooltip(hbox, _counter_tooltip_text(cinfo))
		var icon_tex := IconUtils.get_counter_icon()
		if icon_tex != null:
			var icon := TextureRect.new()
			icon.texture = icon_tex
			IconUtils.fit_icon(icon, 20.0)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.modulate = Color.WHITE if IconUtils.is_pixel_icon(icon_tex) else Color(1.0, 0.75, 0.3)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.add_child(icon)
		var lbl := Label.new()
		lbl.text = _trf("battle.counter.label", [cinfo["count"], cinfo["threshold"]])
		lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.modulate = Color(1.0, 0.75, 0.3)
		hbox.add_child(lbl)
		box.add_child(hbox)
	var gray: float = 0.0
	for r: Dictionary in BattleManager.mech_enemy_readouts(index):
		box.add_child(_make_readout_chip(r))
		gray = maxf(gray, float(r.get("gray", 0.0)))
	_apply_mech_gray(index, gray)
	var status: Dictionary = BattleManager.get_enemy_status(index)
	# dynamic_resistance — current_weakness 가 설정된 적은 이번 턴 통하는 약점 속성 표시
	var cur_weak: String = status.get("current_weakness", "")
	if cur_weak != "":
		var weak_lbl := Label.new()
		weak_lbl.text = _trf("battle.weakness.label", [_i18n_dtype(cur_weak)])
		weak_lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
		weak_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		weak_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		weak_lbl.modulate = Color(1.0, 0.85, 0.3)  # 황금색 — 강조
		SacredTheme.attach_tooltip(weak_lbl, tr("battle.weakness.tooltip"))
		box.add_child(weak_lbl)
	# DEATH-RATTLE 보유 + 신화 시그니처 활성 표시 (살아있을 때만)
	var enemy_res: Resource = BattleManager.get_enemy(index)
	if enemy_res != null and BattleManager.is_enemy_alive(index):
		# DEATH-RATTLE: 사망 시 1회 발동 (사망하면 enemy 자체가 dim 처리됨)
		if enemy_res.get("death_trigger") != null:
			var dr_lbl: Control = _make_status_label("death_rattle", 1, {})
			SacredTheme.attach_tooltip(dr_lbl, _format_death_rattle_tooltip(enemy_res.death_trigger))
			box.add_child(dr_lbl)
		# 신화 시그니처 배지는 상태이상 줄에서 제거 — 별도 시그니처 패널이 상시 표시함
	# marked_by — Array (영웅 ID list). 비어있지 않으면 아이콘 + 부여 영웅 수 표시.
	var marked_by_arr: Array = status.get("marked_by", [])
	if marked_by_arr.size() > 0:
		box.add_child(_make_status_label("marked_by", marked_by_arr.size(), status))
	for key in status:
		if key in STATUS_INTERNAL_KEYS or key == "marked_by" or _is_mech_status(key):
			continue
		# speed_bonus / speed_penalty — Array 합산
		if key in ["speed_bonus", "speed_penalty"] and typeof(status[key]) == TYPE_ARRAY:
			var total: int = 0
			for ins in status[key]:
				total += int(ins.get("value", 0))
			if total > 0:
				box.add_child(_make_status_label(key, total, status))
			continue
		if typeof(status[key]) != TYPE_INT:
			continue
		var val: int = status[key]
		if val <= 0:
			continue
		box.add_child(_make_status_label(key, val, status))

func _on_morale_changed(hero_id: String, _new_value: int) -> void:
	_update_hero_ui(hero_id)

func _on_active_powers_changed() -> void:
	if _active_powers_box == null:
		return
	for child in _active_powers_box.get_children():
		child.queue_free()
	var powers: Dictionary = BattleManager.get_all_active_powers()
	for power_key in powers:
		var power: Dictionary = powers[power_key]
		var base_key: String = power_key.split(":")[0] if ":" in power_key else power_key
		var v: int = power.get("value", 0)
		var owner_id: String = power.get("owner_id", "")
		_active_powers_box.add_child(_make_power_item(base_key, v, owner_id, power.get("params", {})))
	# strength_player 변경 시 카드 데미지 표시 갱신
	_refresh_hand_card_damage()

func _make_power_item(base_key: String, v: int, owner_id: String = "", params: Dictionary = {}) -> Control:
	var visual_key := base_key
	if base_key == "power.limited_team_heal":
		visual_key = "power.heal_team_per_turn"
	elif base_key == "power.on_kill_energy_once":
		visual_key = "power.on_kill_energy"
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	hbox.custom_minimum_size = Vector2(0, 24)
	hbox.mouse_filter = Control.MOUSE_FILTER_STOP
	# tooltip — 시전자(영웅) 이름. 옆 라벨이 이미 효과 설명이라 desc 중복은 제거.
	# __global__ 같은 비-영웅 owner 는 부착 안 함.
	if owner_id != "" and TeamManager.has_hero(owner_id):
		var hero: Resource = TeamManager.get_hero(owner_id)
		SacredTheme.attach_tooltip(hbox, tr(hero.hero_name))

	var tex: Texture2D = IconUtils.get_power_icon(visual_key)
	if tex != null:
		var icon := TextureRect.new()
		icon.texture = tex
		IconUtils.fit_icon(icon, 22.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(icon)

	var lbl := Label.new()
	var label_fmt: String = tr(visual_key + ".label")
	if base_key == "power.every_nth_attack_bonus":
		lbl.text = label_fmt % [params.get("bonus_value", 3), v] if label_fmt.contains("%") else label_fmt
	else:
		lbl.text = label_fmt % v if label_fmt.contains("%") else label_fmt
	# 예약된 보너스는 누가 받는지 보여야 한다 (같은 줄이 영웅마다 생긴다).
	if base_key.begins_with("power.queued_") and owner_id != "" and TeamManager.has_hero(owner_id):
		lbl.text = "%s: %s" % [tr(TeamManager.get_hero(owner_id).hero_name), lbl.text]
	if params.has("upgrade_tick_period"):
		var period: int = int(params.upgrade_tick_period)
		lbl.text += " [%d/%d +%d]" % [int(params.get("_upgrade_tick_count", 0)) % period, period, int(params.get("upgrade_tick_bonus", 0))]
	lbl.theme_type_variation = "EyebrowLabel"
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.modulate = Color(0.75, 0.45, 1.0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(lbl)
	lbl.set_meta("dot_color", Color.WHITE)
	BattleDots.attach_text(lbl, true)
	return hbox

func _on_status_applied(target: String, status_type: String, _stacks: int) -> void:
	var flash_color: Color = Color.WHITE
	if _STATUS_POPUP_INFO.has(status_type):
		flash_color = _STATUS_POPUP_INFO[status_type][1]
	if _stacks > 0 and _STATUS_MOTION.has(status_type) and not BattleManager.status_dropping:
		var body: Node2D = _hero_char_nodes.get(target)
		if target.begins_with("enemy_"):
			var at := target.substr(6).to_int()
			body = _enemy_char_nodes[at] if at < _enemy_char_nodes.size() else null
		_play_pixel(body, _STATUS_MOTION[status_type])
	if target.begins_with("enemy_"):
		var idx := target.substr(6).to_int()
		_refresh_status_icons_enemy(idx)
		# strength/weak/counter_pool 등 변경 시 intent 표시값 갱신
		_update_enemy_ui(idx)
		if idx < _enemy_nodes.size() and _enemy_nodes[idx]["panel"].visible and _stacks > 0:
			var panel: ColorRect = _enemy_nodes[idx]["panel"]
			_spawn_status_popup(panel.position + Vector2(SLOT_W / 2.0 - 20.0, SLOT_H / 3.0), status_type, target)
		var char_node: Node2D = _enemy_char_nodes[idx] if idx < _enemy_char_nodes.size() else null
		if flash_color != Color.WHITE:
			_play_status_flash(char_node, flash_color)
	else:
		_refresh_status_icons_hero(target)
		for entry in _hero_nodes:
			if entry["hero_id"] == target and entry["panel"].visible and _stacks > 0:
				var panel: ColorRect = entry["panel"]
				_spawn_status_popup(panel.position + Vector2(SLOT_W / 2.0 - 20.0, SLOT_H / 3.0), status_type, target)
				break
		var char_node: Node2D = _hero_char_nodes.get(target)
		if flash_color != Color.WHITE:
			_play_status_flash(char_node, flash_color)
		# counter_pending 부여 시 영웅 위치에 counter_prepare VFX 발동
		if status_type == "counter_pending" and _stacks > 0 and char_node != null:
			var cp_scene = load("res://scenes/vfx/counter_prepare.gd")
			if cp_scene != null:
				var fx: Node2D = cp_scene.new()
				add_child(fx)
				fx.position = Vector2.ZERO
				fx.z_as_relative = false
				fx.z_index = char_node.z_index + 1  # 영웅 sprite 위에 표시
				fx.play(char_node.global_position, char_node.global_position)
	# weak/vulnerable/charm/enthrall VFX 는 _on_intent_vfx_start / _on_card_vfx_start 가 차지 시작.
	# 여기서는 상태 아이콘 갱신·status_popup·tint flash 만 (임팩트 시점 동기).
	# 카드 데미지 표시는 hero strength/weak (자기) + 적 vulnerable (드래그 호버 시) 반영.
	if status_type in ["weak", "vulnerable", "strength"]:
		_refresh_hand_card_damage()
	# 스턴 — 영웅/적 모두 stun stacks 동안 머리 위 별 지속 (해제 시 fade out)
	if status_type == "stun":
		_update_persistent_stun_vfx(target, _stacks)
	# 반함 — 적 enthrall stacks 동안 머리 위 하트 지속 (해제 시 fade out)
	if status_type == "enthrall":
		_update_persistent_enthrall_vfx(target, _stacks)
	# 강력 CC — 신규 부여 또는 stack 증가 시 큰 한글 popup
	_maybe_strong_cc_popup(target, status_type, _stacks)

func _maybe_strong_cc_popup(target: String, status_type: String, stacks: int) -> void:
	if not _STRONG_CC_LABELS.has(status_type):
		return
	var key: String = "%s:%s" % [target, status_type]
	var prev: int = _strong_cc_prev_stacks.get(key, 0)
	_strong_cc_prev_stacks[key] = stacks
	if stacks <= prev:
		return  # 감소 또는 동일 — popup 없음 (재부여만 트리거)
	var char_node: Node2D = null
	if target.begins_with("enemy_"):
		var idx: int = target.substr(6).to_int()
		if idx >= 0 and idx < _enemy_char_nodes.size():
			char_node = _enemy_char_nodes[idx]
	else:
		char_node = _hero_char_nodes.get(target)
	if char_node == null:
		return
	var color: Color = Color(1.0, 0.85, 0.45)
	if _STATUS_POPUP_INFO.has(status_type):
		color = _STATUS_POPUP_INFO[status_type][1]
	_spawn_popup(char_node.global_position + Vector2(0.0, -110.0),
		tr(_STRONG_CC_LABELS[status_type]) + "!", color, 64, "strong_cc:%s" % target)

func _spawn_stun_stars(pos: Vector2) -> void:
	# 일회성 burst (skip turn 토스트 등에서 사용)
	AudioManager.play_sfx("stun")
	var fx: Node2D = _VFX_STUN_STARS.new()
	add_child(fx)
	fx.z_index = _Z_VFX
	fx.position = Vector2.ZERO
	fx.play(pos, pos)

# 스턴 상태 지속 VFX — 노드를 따라다니며 stun 해제될 때까지 머리 위 별 표시.
# stacks > 0 시 spawn (기존 vfx 있으면 무시), stacks <= 0 시 stop() fade out.
var _stun_vfx_by_target: Dictionary = {}

func _update_persistent_stun_vfx(target: String, stacks: int) -> void:
	var existing: Node = _stun_vfx_by_target.get(target, null)
	if stacks > 0:
		if existing != null and is_instance_valid(existing):
			return  # 이미 표시 중
		var node: Node2D = null
		var head_y: float = -120.0
		if target.begins_with("enemy_"):
			var idx: int = target.substr(6).to_int()
			if idx >= 0 and idx < _enemy_char_nodes.size():
				node = _enemy_char_nodes[idx]
				head_y = -100.0
		else:
			node = _hero_char_nodes.get(target)
		if node == null:
			return
		AudioManager.play_sfx("stun")
		var fx: Node2D = _VFX_STUN_STARS.new()
		add_child(fx)
		fx.z_index = _Z_VFX
		fx.position = Vector2.ZERO
		fx.set_persistent(true)
		fx.set_target_node(node, head_y)
		fx.play(node.global_position, node.global_position)
		_stun_vfx_by_target[target] = fx
	else:
		if existing != null and is_instance_valid(existing):
			existing.stop()
		_stun_vfx_by_target.erase(target)

# 반함 상태 지속 VFX — 노드를 따라다니며 enthrall 해제될 때까지 머리 위 하트 표시.
# stacks > 0 시 spawn (기존 vfx 있으면 무시), stacks <= 0 시 stop() fade out.
var _enthrall_vfx_by_target: Dictionary = {}

func _update_persistent_enthrall_vfx(target: String, stacks: int) -> void:
	var existing: Node = _enthrall_vfx_by_target.get(target, null)
	if stacks > 0:
		if existing != null and is_instance_valid(existing):
			return  # 이미 표시 중
		var node: Node2D = null
		if target.begins_with("enemy_"):
			var idx: int = target.substr(6).to_int()
			if idx >= 0 and idx < _enemy_char_nodes.size():
				node = _enemy_char_nodes[idx]
		else:
			node = _hero_char_nodes.get(target)
		if node == null:
			return
		var fx: Node2D = _VFX_ENTHRALL_AURA.new()
		add_child(fx)
		fx.z_index = _Z_VFX
		fx.position = Vector2.ZERO
		fx.set_persistent(true)
		fx.set_target_node(node, -100.0)
		fx.play(node.global_position, node.global_position)
		_enthrall_vfx_by_target[target] = fx
	else:
		if existing != null and is_instance_valid(existing):
			existing.stop()
		_enthrall_vfx_by_target.erase(target)

func _refresh_hand_card_damage() -> void:
	_refresh_card_readout()
	for btn in _card_buttons:
		if is_instance_valid(btn) and btn.has_method("refresh"):
			btn.refresh()

func _refresh_debug_badge() -> void:
	if _debug_badge == null:
		return
	var parts: Array[String] = []
	if BattleManager.debug_hero_invincible:
		parts.append("INV")
	if DeckManager.debug_unlimited_energy:
		parts.append("E∞")
	if _debug_grid_visible:
		parts.append("GRID")
	if parts.is_empty():
		_debug_badge.visible = false
	else:
		_debug_badge.text = "[DEBUG: " + ", ".join(parts) + "]"
		_debug_badge.visible = true


func _refresh_synergy_hud() -> void:
	_refresh_hud()

func _input(event: InputEvent) -> void:
	if _ally_step_enemy >= 0:
		_ally_step_input(event)
		return
	# 카드 드래그 중 우클릭 → 사용 취소 (핸드 드랍과 동일 처리)
	if _drag_card != null and event is InputEventMouseButton \
			and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_cleanup_drag()
		get_viewport().set_input_as_handled()
		return
	# [DEBUG] 히어로 패널 클릭 → HP 설정
	if _debug_hp_target_mode and OS.is_debug_build() \
			and event is InputEventMouseButton \
			and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for entry in _hero_nodes:
			var panel: ColorRect = entry["panel"]
			if panel.get_global_rect().has_point(event.global_position):
				_debug_hp_target_mode = false
				_message_label.text = ""
				_open_hero_slot_hp_dialog(entry["hero_id"])
				get_viewport().set_input_as_handled()
				return
	# 드래그 처리는 card_scene 시그널(_on_card_drag_*)로 위임됨
	if event is InputEventKey and event.keycode == KEY_ESCAPE and event.pressed:
		if _deck_viewer != null:
			_close_deck_viewer()

# ─────────────────────────────────────────────
# 덱뷰어 (전투 중)
# ─────────────────────────────────────────────

func _show_deck_viewer_in_battle() -> void:
	if _deck_viewer != null:
		return

	var canvas := CanvasLayer.new()
	canvas.layer = 10
	add_child(canvas)

	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(overlay)

	var bg_rect := ColorRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.color = Color(0.0, 0.0, 0.0, 0.72)
	bg_rect.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close_deck_viewer()
	)
	overlay.add_child(bg_rect)

	const _DECK_W := 1300.0
	const _DECK_H := 680.0
	var panel_x: float = (WINDOW_W - _DECK_W) / 2.0
	var panel_y: float = (WINDOW_H - _DECK_H) / 2.0

	var group := Control.new()
	group.set_anchors_preset(Control.PRESET_FULL_RECT)
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.pivot_offset = Vector2(960, 540)
	group.scale = Vector2(0.9, 0.9)
	group.modulate.a = 0.0
	overlay.add_child(group)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(_DECK_W, _DECK_H)
	panel.position = Vector2(panel_x, panel_y)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = SacredPalette.INK_900
	panel_style.border_color = SacredPalette.BRASS_700
	panel_style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", panel_style)
	group.add_child(panel)

	# 코너 브라켓은 group 위 별도 Control에 올려 PanelContainer 레이아웃 간섭 방지
	var bracket_host := Control.new()
	bracket_host.position = Vector2(panel_x, panel_y)
	bracket_host.size = Vector2(_DECK_W, _DECK_H)
	bracket_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_child(bracket_host)
	SacredTheme.add_corner_brackets(bracket_host, SacredPalette.BRASS_700, 20, 8, 2)

	var hl := TextureRect.new()
	hl.texture = SacredTheme.make_top_fade_tex()
	hl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hl.stretch_mode = TextureRect.STRETCH_SCALE
	hl.position = Vector2(panel_x, panel_y)
	hl.size = Vector2(_DECK_W, 80)
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_child(hl)

	var hdiv := TextureRect.new()
	hdiv.texture = SacredTheme.make_center_bright_h_tex()
	hdiv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hdiv.stretch_mode = TextureRect.STRETCH_SCALE
	hdiv.position = Vector2(panel_x + 24, panel_y + 58)
	hdiv.size = Vector2(_DECK_W - 48, 2)
	hdiv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_child(hdiv)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	margin.clip_children = Control.CLIP_CHILDREN_ONLY
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.text = tr("ui.battle.btn_deck_view")
	title_lbl.theme_type_variation = "TitleLabel"
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title_lbl)

	var close_btn := Button.new()
	close_btn.theme_type_variation = "IconButton"
	close_btn.text = "✕"
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.custom_minimum_size = Vector2(40, 40)
	close_btn.pressed.connect(_close_deck_viewer)
	group.add_child(close_btn)
	close_btn.position = Vector2(panel_x + _DECK_W - 56, panel_y + 16)
	close_btn.size     = Vector2(40, 40)
	SacredTheme.animate_button(close_btn)

	# 영웅별 탭 — 각 탭 = 그 영웅의 draw / discard / exhaust 3 컬럼
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 탭 라벨 폰트/색 — _add_deck_column 헤더 라벨 (AccentLabel) 과 통일
	var accent_font: Font = SacredTheme.theme.get_font("font", "AccentLabel") if SacredTheme.theme else null
	if accent_font:
		tabs.add_theme_font_override("font", accent_font)
	tabs.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	tabs.add_theme_color_override("font_selected_color", SacredPalette.BRASS_400)
	tabs.add_theme_color_override("font_unselected_color", SacredPalette.BRASS_700)
	tabs.add_theme_color_override("font_hovered_color", SacredPalette.BRASS_300)
	# 선택/미선택 탭 stylebox 통일 — 크기 일관성 + 배경색은 패널과 동일 (INK_900)
	# 선택 탭만 위쪽 BRASS_400 2px 라인 추가
	const _TAB_PAD_X := 16.0
	const _TAB_PAD_Y := 8.0
	var _tab_sel := StyleBoxFlat.new()
	_tab_sel.bg_color = SacredPalette.INK_900
	_tab_sel.border_color = SacredPalette.BRASS_400
	_tab_sel.set_border_width_all(0)
	_tab_sel.border_width_top = 2
	_tab_sel.content_margin_left = _TAB_PAD_X
	_tab_sel.content_margin_right = _TAB_PAD_X
	_tab_sel.content_margin_top = _TAB_PAD_Y
	_tab_sel.content_margin_bottom = _TAB_PAD_Y
	tabs.add_theme_stylebox_override("tab_selected", _tab_sel)
	var _tab_unsel := StyleBoxFlat.new()
	_tab_unsel.bg_color = Color.TRANSPARENT
	_tab_unsel.set_border_width_all(0)
	_tab_unsel.content_margin_left = _TAB_PAD_X
	_tab_unsel.content_margin_right = _TAB_PAD_X
	_tab_unsel.content_margin_top = _TAB_PAD_Y
	_tab_unsel.content_margin_bottom = _TAB_PAD_Y
	tabs.add_theme_stylebox_override("tab_unselected", _tab_unsel)
	var _tab_hov := _tab_unsel.duplicate()
	tabs.add_theme_stylebox_override("tab_hovered", _tab_hov)
	vbox.add_child(tabs)

	# 기본 활성 탭 — 현재 영웅 / 없으면 마지막 차례 영웅 / 둘 다 없으면 첫 영웅
	var hero_ids: Array = DeckManager._heroes.keys()
	var focus_hid: String = BattleManager.get_current_hero_id()
	if focus_hid == "":
		focus_hid = _last_hero_actor_id
	var default_tab: int = hero_ids.find(focus_hid)
	if default_tab < 0:
		default_tab = 0

	for hid in hero_ids:
		var hero_name: String = hid
		if TeamManager != null:
			var hero_res = TeamManager.get_hero(hid)
			if hero_res != null:
				hero_name = tr(hero_res.hero_name)
		var page := Control.new()
		page.name = hero_name
		tabs.add_child(page)

		var page_columns := HBoxContainer.new()
		page_columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page_columns.add_theme_constant_override("separation", 8)
		page.add_child(page_columns)

		var draw_h: Array = (DeckManager._heroes[hid]["draw"] as Array).duplicate()
		draw_h.shuffle()
		var discard_h: Array = (DeckManager._heroes[hid]["discard"] as Array).duplicate()
		var exhaust_h: Array = (DeckManager._heroes[hid]["exhaust"] as Array).duplicate()

		_add_deck_column(page_columns, tr("ui.battle.deck_viewer.draw")    + " (%d)" % draw_h.size(),    draw_h)
		_add_v_divider(page_columns)
		_add_deck_column(page_columns, tr("ui.battle.deck_viewer.discard") + " (%d)" % discard_h.size(), discard_h)
		_add_v_divider(page_columns)
		_add_deck_column(page_columns, tr("ui.battle.deck_viewer.exhaust") + " (%d)" % exhaust_h.size(), exhaust_h)
	tabs.current_tab = default_tab

	_deck_group  = group
	_deck_viewer = canvas
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(group, "scale", Vector2.ONE, 0.15)
	tw.parallel().tween_property(group, "modulate:a", 1.0, 0.15)


func _add_v_divider(parent: HBoxContainer) -> void:
	var div := TextureRect.new()
	div.texture = SacredTheme.make_center_bright_v_tex()
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_SCALE
	div.custom_minimum_size = Vector2(2, 0)
	div.size_flags_vertical = Control.SIZE_EXPAND_FILL
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(div)

func _add_deck_column(parent: HBoxContainer, header: String, cards: Array) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	parent.add_child(col)

	var lbl := Label.new()
	lbl.text = header
	lbl.theme_type_variation = "AccentLabel"
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	col.add_child(lbl)

	var clip_box := Control.new()
	clip_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_box.clip_children = Control.CLIP_CHILDREN_ONLY
	col.add_child(clip_box)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode   = ScrollContainer.SCROLL_MODE_AUTO
	clip_box.add_child(scroll)
	SacredTheme.style_sacred_scrollbar(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)

	if cards.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = tr("ui.battle.deck_viewer.empty")
		empty_lbl.theme_type_variation = "SubLabel"
		empty_lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
		grid.add_child(empty_lbl)
		return

	var card_w := 194.0
	var card_scale := card_w / 140.0
	var card_h := 200.0 * card_scale
	var _base_scale := Vector2(card_scale, card_scale)
	# pivot(70,200) 기준 스케일로 비주얼이 래퍼 좌·상단 밖으로 밀리는 만큼 보정
	var base_pos := Vector2(70.0 * (card_scale - 1.0), 200.0 * (card_scale - 1.0))

	for card_res in cards:
		var wrapper := Control.new()
		wrapper.custom_minimum_size = Vector2(card_w, card_h)
		wrapper.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(wrapper)

		var card_node: Control = _make_card()
		GameSettings.apply_card_transform(card_node, base_pos, Vector2(70.0, 200.0), card_scale)
		card_node.setup(card_res, card_node.Mode.REWARD)
		wrapper.add_child(card_node)

func _close_deck_viewer() -> void:
	if _deck_viewer != null:
		var viewer := _deck_viewer
		var group  := _deck_group
		_deck_viewer = null
		_deck_group  = null
		if is_instance_valid(group):
			var tw := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(group, "scale", Vector2(0.9, 0.9), 0.12)
			tw.parallel().tween_property(group, "modulate:a", 0.0, 0.12)
			tw.tween_callback(func(): if is_instance_valid(viewer): viewer.queue_free())
		else:
			if is_instance_valid(viewer): viewer.queue_free()


# ─────────────────────────────────────────────
# 버리기 카드 선택 모달
# ─────────────────────────────────────────────

func _on_card_pick_requested(action: String, _draw_count: int) -> void:
	if _card_pick_in_progress:
		return
	_pick_is_optional = action == "discard_optional"
	_pick_owner_id = BattleManager.get_pending_discard_owner()
	var selectable_hand: Array = DeckManager.get_hand(_pick_owner_id) if _pick_owner_id != "" else DeckManager.hand
	# 명상은 빈 손에서도 사용 가능하다. 고를 카드가 없으면 즉시 건너뛴다.
	if selectable_hand.is_empty():
		if _pick_is_optional:
			BattleManager.resolve_pending_discard_pick(null)
		return
	_card_pick_in_progress = true
	_picked_card = null
	for node in _card_buttons:
		if is_instance_valid(node):
			var card_res: Resource = node.get_meta("_card_res", null)
			var allowed: bool = card_res != null and (_pick_owner_id == "" or card_res.owner_id == _pick_owner_id)
			node.set_disabled(not allowed)
			node.set_pick_selectable(allowed)
	_show_discard_pick_overlay()

func _show_discard_pick_overlay() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 5
	add_child(canvas)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(root)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	root.add_child(vbox)
	vbox.position = Vector2(WINDOW_W / 2.0 - 100.0, BOTTOM_Y - 360.0)

	var lbl := Label.new()
	lbl.text = tr("ui.battle.modal.discard_optional.title") if _pick_is_optional else tr("ui.battle.modal.discard_pick.title")
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	lbl.add_theme_font_size_override("font_size", 18)
	vbox.add_child(lbl)
	BattleDots.attach_text(lbl)

	var btn := Button.new()
	btn.text = tr("ui.battle.modal.discard_pick.confirm")
	btn.theme_type_variation = "PrimaryButton"
	btn.custom_minimum_size = Vector2(200, 44)
	btn.disabled = true
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(btn)
	SacredTheme.animate_button(btn)
	btn.pressed.connect(_on_pick_confirmed)
	if _pick_is_optional:
		var skip_btn := Button.new()
		skip_btn.text = tr("ui.battle.modal.discard_optional.skip")
		skip_btn.custom_minimum_size = Vector2(200, 36)
		skip_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vbox.add_child(skip_btn)
		SacredTheme.animate_button(skip_btn)
		skip_btn.pressed.connect(_on_optional_pick_skipped)

	_pick_confirm_btn = btn
	_pick_overlay = canvas

func _on_pick_confirmed() -> void:
	if _picked_card == null:
		return
	var picked := _picked_card
	_close_discard_pick_overlay()
	BattleManager.resolve_pending_discard_pick(picked)

func _on_optional_pick_skipped() -> void:
	if not _pick_is_optional:
		return
	_close_discard_pick_overlay()
	BattleManager.resolve_pending_discard_pick(null)

func _close_discard_pick_overlay() -> void:
	_card_pick_in_progress = false
	_picked_card = null
	_pick_confirm_btn = null
	_pick_owner_id = ""
	_pick_is_optional = false
	for node in _card_buttons:
		if is_instance_valid(node):
			node.set_pick_selectable(false)
			node.hide_glow()
	if _pick_overlay != null:
		var overlay := _pick_overlay
		_pick_overlay = null
		if is_instance_valid(overlay):
			overlay.queue_free()

func _unhandled_key_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.pressed and not event.echo:
		if event.keycode == KEY_Q and event.shift_pressed:
			BattleManager.debug_instant_win()
		elif event.keycode == KEY_I and event.shift_pressed:
			BattleManager.debug_hero_invincible = not BattleManager.debug_hero_invincible
			_refresh_debug_badge()
		elif event.keycode == KEY_E and event.shift_pressed:
			DeckManager.debug_unlimited_energy = not DeckManager.debug_unlimited_energy
			_refresh_debug_badge()
		elif event.keycode == KEY_D and event.shift_pressed:
			# 현재 차례 영웅에게 1장 draw (개체 차례 시스템)
			var cur_hid: String = BattleManager.get_current_hero_id()
			if cur_hid != "":
				DeckManager.draw_cards_h(cur_hid, 1)
			else:
				DeckManager.draw_cards(1)  # fallback — 첫 영웅
		elif event.keycode == KEY_H and event.shift_pressed:
			_debug_hp_target_mode = not _debug_hp_target_mode
			if _debug_hp_target_mode:
				_message_label.text = "[DEBUG] 적 또는 영웅 슬롯을 클릭해 HP를 설정하세요 (다시 Shift+H 취소)"
			else:
				_message_label.text = ""
		elif event.keycode == KEY_G and event.shift_pressed:
			_debug_grid_visible = not _debug_grid_visible
			_refresh_debug_grid()
			_refresh_debug_badge()
		elif event.keycode == KEY_O and event.shift_pressed:
			if BattleManager.debug_add_dummy_enemy(MAX_ENEMY_COUNT):
				_setup_enemies()
		elif event.keycode == KEY_S and event.shift_pressed:
			var living := TeamManager.get_living_heroes()
			if not living.is_empty():
				_debug_token_hero_idx = _debug_token_hero_idx % living.size()
				var hero_id: String = living[_debug_token_hero_idx].hero_id
				BattleManager.debug_add_dummy_token(hero_id)
				_refresh_token_tiles(hero_id)
				_debug_token_hero_idx += 1

func _refresh_debug_grid() -> void:
	for node in _debug_grid_nodes:
		node.queue_free()
	_debug_grid_nodes.clear()
	if not _debug_grid_visible:
		return

	# 영웅 슬롯 외곽선 (파란색)
	for i in range(_hero_nodes.size()):
		var sp := _hero_slot_pos(i)
		for border in _make_border_rects(int(sp.x), int(sp.y), SLOT_W, SLOT_H, Color(0.3, 0.6, 1.0, 0.8)):
			add_child(border)
			_debug_grid_nodes.append(border)

	# 소환물 공유 그리드 (노란색) — SummonArea2 1곳만
	var ap := _summon_area_pos(_SHARED_TOKEN_GRID_AREA_IDX)
	for r in range(TOKEN_ROWS):
		for c in range(TOKEN_COLS):
			var cx: int = int(ap.x) + c * (TOKEN_TILE_W + TOKEN_TILE_GAP)
			var cy: int = int(ap.y) + r * (TOKEN_TILE_H + TOKEN_TILE_GAP)
			var cell := ColorRect.new()
			cell.color = Color(0.8, 0.8, 0.2, 0.12)
			cell.size = Vector2(TOKEN_TILE_W, TOKEN_TILE_H)
			cell.position = Vector2(cx, cy)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(cell)
			_debug_grid_nodes.append(cell)
			for border in _make_border_rects(cx, cy, TOKEN_TILE_W, TOKEN_TILE_H, Color(0.9, 0.9, 0.3, 0.6)):
				add_child(border)
				_debug_grid_nodes.append(border)

	# 적 슬롯 외곽선 (빨간색)
	var total: int = _enemy_nodes.size()
	for i in range(total):
		var pos: Vector2 = _enemy_slot_pos(i, total)
		for border in _make_border_rects(int(pos.x), int(pos.y), SLOT_W, SLOT_H, Color(1.0, 0.3, 0.3, 0.8)):
			add_child(border)
			_debug_grid_nodes.append(border)

func _on_enemy_counter_changed(enemy_index: int) -> void:
	_refresh_enemy_counter(enemy_index)

func _refresh_enemy_counter(enemy_index: int) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_nodes.size():
		return
	_refresh_status_icons_enemy(enemy_index)

func _counter_tooltip_text(info: Dictionary) -> String:
	var tkey: String = info.get("tooltip_key", "")
	if tkey != "":
		var localized: String = tr(tkey)
		if localized != tkey:
			return localized
	# tooltip_key 없는 경우 동적 생성 (fallback)
	var card_type: int = info.get("card_type", -1)
	var threshold: int = info.get("threshold", 0)
	var intent: Resource = info.get("intent")
	var card_name: String
	match card_type:
		CardResource.CardType.ATTACK: card_name = tr("card_type.attack.name")
		CardResource.CardType.SKILL:  card_name = tr("card_type.skill.name")
		CardResource.CardType.POWER:  card_name = tr("card_type.power.name")
		_: card_name = "?"
	var effect_desc: String = "?"
	if intent != null:
		var target_str: String
		match int(intent.target):
			IntentRes.TargetType.ALL:       target_str = tr("battle.target.all_ally")
			IntentRes.TargetType.LOWEST_HP: target_str = tr("battle.target.lowest_hp_ally")
			IntentRes.TargetType.RANDOM:    target_str = tr("battle.target.random_ally")
			_:                              target_str = tr("battle.target.ally")
		match intent.action_type:
			IntentRes.ActionType.ATTACK:
				effect_desc = _trf("battle.counter.effect.attack", [target_str, intent.value])
			IntentRes.ActionType.DEBUFF:
				var sname: String = tr("status.%s.name" % intent.status_type)
				effect_desc = _trf("battle.counter.effect.debuff", [target_str, sname, intent.value])
			IntentRes.ActionType.BUFF:
				var sname: String = tr("status.%s.name" % intent.status_type)
				effect_desc = _trf("battle.counter.effect.buff", [sname, intent.value])
	return _trf("battle.counter.tooltip.format", [card_name, threshold, effect_desc])

func _make_border_rects(x: int, y: int, w: int, h: int, color: Color) -> Array:
	var rects: Array = []
	var thickness: int = 1
	for data in [[x, y, w, thickness], [x, y+h-thickness, w, thickness],
				  [x, y, thickness, h], [x+w-thickness, y, thickness, h]]:
		var r := ColorRect.new()
		r.color = color
		r.position = Vector2(data[0], data[1])
		r.size = Vector2(data[2], data[3])
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rects.append(r)
	return rects

func _card_target_type(card: Resource) -> String:
	# "enemy" / "ally" / "enemy_ally" / "dead_ally" / "none"
	if card.card_type == CardResource.CardType.POWER:
		return "none"
	var has_enemy_target := false
	var has_ally_target := false
	var has_dead_ally_target := false
	for effect in card.effects:
		# rule_id 효과는 기존 EffectType을 확장한다. 표적이 필요한 규칙은 여기서
		# 일반 효과와 같은 선택 흐름으로 합친다.
		match effect.rule_id:
			"heal_ally_if_owner_hp_below", "block_ally_if_owner_survives", "ally_attack_discount", "ally_next_card_free":
				has_ally_target = true
			"revive_or_heal":
				for entry in _hero_nodes:
					if entry["panel"].visible and not TeamManager.is_alive(entry["hero_id"]):
						has_dead_ally_target = true
						break
				if not has_dead_ally_target:
					has_ally_target = true
		match effect.effect_type:
			EffectRes.EffectType.DAMAGE:
				if effect.target == "SINGLE":
					has_enemy_target = true
			EffectRes.EffectType.APPLY_STATUS:
				if effect.target == "SINGLE":
					has_enemy_target = true
			EffectRes.EffectType.CHARM:
				if effect.target == "SINGLE":
					has_enemy_target = true
			EffectRes.EffectType.MARK_ENEMY:
				if effect.target == "SINGLE":
					has_enemy_target = true
			EffectRes.EffectType.COUNTER_BLOCK, \
			EffectRes.EffectType.CONSUME_MORALE, \
			EffectRes.EffectType.POISON_BURST, \
			EffectRes.EffectType.CONDITIONAL_DMG, \
			EffectRes.EffectType.DAMAGE_PER_BLOCK, \
			EffectRes.EffectType.DAMAGE_PER_HAND_SIZE, \
			EffectRes.EffectType.DAMAGE_PER_DEAD_ALLY, \
			EffectRes.EffectType.ENERGY_TO_DAMAGE, \
			EffectRes.EffectType.DAMAGE_PER_TOKEN, \
			EffectRes.EffectType.DAMAGE_PER_TEAM_MORALE, \
				EffectRes.EffectType.DAMAGE_PER_TEAM_TOKEN:
				has_enemy_target = true
			EffectRes.EffectType.STATUS_DOUBLE:
				if effect.target != "ALL":
					has_enemy_target = true
			EffectRes.EffectType.HEAL, EffectRes.EffectType.BLOCK:
				if effect.target == "SINGLE" or effect.target == "ALLY":
					has_ally_target = true
			EffectRes.EffectType.REVIVE:
				has_dead_ally_target = true
			EffectRes.EffectType.BUFF_SPEED:
				if effect.target == "ALLY":
					has_ally_target = true
			EffectRes.EffectType.DEBUFF_SPEED:
				if effect.target == "SINGLE":
					has_enemy_target = true
	if has_dead_ally_target:
		return "dead_ally"
	if has_enemy_target and has_ally_target:
		return "enemy_ally"
	if has_enemy_target:
		return "enemy"
	if has_ally_target:
		return "ally"
	return "none"

func _start_drag(card: Resource) -> void:
	if _card_pick_in_progress:
		return
	# 전투 종료 중(승리·패배 연출 1.5s 대기) 새 드래그 차단 — mouse HIDDEN 잔존 방지
	if not BattleManager.is_battle_active or not BattleManager.is_player_turn:
		return
	# 드래그 중 커서를 grabbing 으로 교체 (화살표 머리 역할). 화살표 몸통(chevron) 만 별도 렌더.
	SacredTheme.set_named_cursor("grabbing")
	_reset_hand_fan()
	_drag_card = card
	_show_card_readout(card)
	_selected_card = null
	match _card_target_type(card):
		"enemy", "enemy_ally":
			_message_label.text = tr("battle.drag_enemy")
			for i in range(_enemy_nodes.size()):
				if _enemy_nodes[i]["panel"].visible and BattleManager.is_enemy_alive(i):
					_start_target_bloom(_enemy_nodes[i]["panel"], Color(2.0, 0.6, 0.3))
		"ally":
			_message_label.text = tr("battle.drag_ally")
			for entry in _hero_nodes:
				if entry["panel"].visible:
					_start_target_bloom(entry["panel"], Color(0.4, 2.0, 0.6))
		"dead_ally":
			_message_label.text = tr("battle.drag_dead_ally")
			for entry in _hero_nodes:
				if entry["panel"].visible and not TeamManager.is_alive(entry["hero_id"]):
					_start_target_bloom(entry["panel"], Color(1.0, 0.4, 2.0))
		"none":
			_message_label.text = tr("battle.drag_release")

func _finish_drag(drop_pos: Vector2) -> void:
	if drop_pos.y >= BOTTOM_Y:
		_cleanup_drag()
		return
	match _drag_target_type():
		"enemy":
			for i in range(_enemy_nodes.size()):
				var panel: ColorRect = _enemy_nodes[i]["panel"]
				if not panel.visible or not BattleManager.is_enemy_alive(i):
					continue
				if panel.get_global_rect().has_point(drop_pos):
					_last_card_play_pos = drop_pos
					BattleManager.play_card(_drag_card, i)
					_cleanup_drag()
					return
			_cleanup_drag()
		"enemy_ally":
			for i in range(_enemy_nodes.size()):
				var dual_panel: ColorRect = _enemy_nodes[i]["panel"]
				if not dual_panel.visible or not BattleManager.is_enemy_alive(i):
					continue
				if dual_panel.get_global_rect().has_point(drop_pos):
					_last_card_play_pos = drop_pos
					if _needs_ally_step(_drag_card):
						_start_ally_step(i)
						return
					BattleManager.play_card(_drag_card, i)
					_cleanup_drag()
					return
			_cleanup_drag()
		"ally":
			for entry in _hero_nodes:
				if not entry["panel"].visible:
					continue
				var hero_id: String = entry["hero_id"]
				if not TeamManager.is_alive(hero_id):
					continue
				if entry["panel"].get_global_rect().has_point(drop_pos):
					_last_card_play_pos = drop_pos
					BattleManager.play_card(_drag_card, -1, hero_id)
					_cleanup_drag()
					return
			_cleanup_drag()
		"dead_ally":
			for entry in _hero_nodes:
				if not entry["panel"].visible:
					continue
				var hero_id: String = entry["hero_id"]
				if TeamManager.is_alive(hero_id):
					continue
				if entry["panel"].get_global_rect().has_point(drop_pos):
					_last_card_play_pos = drop_pos
					BattleManager.play_card(_drag_card, -1, hero_id)
					_cleanup_drag()
					return
			_cleanup_drag()
		"none":
			BattleManager.play_card(_drag_card, -1)
			_cleanup_drag()

# ── 적과 아군을 모두 고르는 카드(혈전) ──
# 적에게 놓으면 화살표가 그 적에서 이어지고, 빛나는 아군을 클릭하면 카드를 쓴다.
# 다른 곳 클릭·우클릭·ESC는 취소이고, 그때까지 손패와 에너지는 그대로다.

func _drag_target_type() -> String:
	return "ally" if _ally_step_enemy >= 0 else _card_target_type(_drag_card)

# 회복이 일어나지 않거나 고를 아군이 하나뿐이면 묻지 않는다.
func _needs_ally_step(card: Resource) -> bool:
	if TeamManager.get_living_heroes().size() <= 1:
		return false
	for effect in card.effects:
		if effect.rule_id == "heal_ally_if_owner_hp_below":
			var owner_res: Resource = TeamManager.get_hero(card.owner_id)
			var hp_percent := int(effect.rule_params.get("hp_percent", 100))
			if owner_res != null and TeamManager.get_current_hp(card.owner_id) * 100 > owner_res.max_hp * hp_percent:
				return false
	return true

func _start_ally_step(enemy_index: int) -> void:
	_ally_step_enemy = enemy_index
	var enemy_panel: ColorRect = _enemy_nodes[enemy_index]["panel"]
	_drag_start_pos = enemy_panel.get_global_rect().get_center()
	for entry in _enemy_nodes:
		if entry["panel"].visible:
			_stop_target_bloom(entry["panel"])
	for entry in _hero_nodes:
		if entry["panel"].visible and TeamManager.is_alive(entry["hero_id"]):
			_start_target_bloom(entry["panel"], Color(0.4, 2.0, 0.6))
	_message_label.text = _drag_hint_text()
	SacredTheme.set_named_cursor(_drag_cursor_for(_drag_end_pos))

func _cancel_ally_step() -> void:
	_cleanup_drag()
	_cam_on_drag_canceled()

func _ally_step_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_drag_end_pos = event.global_position
		SacredTheme.set_named_cursor(_drag_cursor_for(_drag_end_pos))
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_LEFT:
			for entry in _hero_nodes:
				if entry["panel"].visible and TeamManager.is_alive(entry["hero_id"]) \
						and entry["panel"].get_global_rect().has_point(event.global_position):
					_last_card_play_pos = event.global_position
					BattleManager.play_card(_drag_card, _ally_step_enemy, entry["hero_id"])
					_cancel_ally_step()  # 카드가 나갔으면 카메라는 이미 이펙트 상태라 그대로 있다
					return
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_cancel_ally_step()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_cancel_ally_step()

func _cleanup_drag() -> void:
	_hide_card_readout()
	SacredTheme.clear_named_cursor()
	for spr in _drag_chevrons:
		if is_instance_valid(spr):
			spr.queue_free()
	_drag_chevrons.clear()
	_drag_t_offset = 0.0
	for btn in _card_buttons:
		if is_instance_valid(btn):
			var card_res: Resource = btn.get_meta("_card_res", null)
			if card_res != null:
				_apply_card_state(btn, card_res)
			if btn.has_method("set_target_enemy_index"):
				btn.set_target_enemy_index(-1)
	_drag_card = null
	_ally_step_enemy = -1
	_selected_card = null
	_message_label.text = tr("battle.msg_player_turn") if BattleManager.is_player_turn else ""
	for entry in _enemy_nodes:
		if entry["panel"].visible:
			_stop_target_bloom(entry["panel"])
	for entry in _hero_nodes:
		if entry["panel"].visible:
			_stop_target_bloom(entry["panel"])

func _create_drag_arrow(start_pos: Vector2) -> void:
	_drag_end_pos = start_pos
	_drag_t_offset = 0.0

	if not _drag_no_chevron:
		for i in range(8):
			var chev := Sprite2D.new()
			chev.texture = IconUtils.get_ui_icon("arrow_chevron")
			chev.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if IconUtils.is_pixel_icon(chev.texture) else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			chev.scale = Vector2(0.15 if i % 2 == 0 else -0.15, 0.15)
			chev.modulate = Color(1.0, 1.0, 1.0, 0.0)
			chev.z_index = 1550  # 카드 드래그 arrow chevron
			_ui_add(chev)  # CanvasLayer — 카메라 zoom 영향 없음
			_drag_chevrons.append(chev)

	# 화살표 머리는 grabbing 커서로 대체 (Sacred Cursors). 별도 Sprite 생성 불필요.
	_update_drag_arrow(start_pos)

const _ARROW_GOLD := Color(0.788, 0.659, 0.298)   # #c9a84c
const _ARROW_GRAY := Color(0.45, 0.45, 0.45)

# 드래그 중 위치·카드 타겟 유형에 따른 커서 결정 — Sacred Cursors 매핑.
# enemy 카드가 적 위 → attack, ally 카드가 아군 위 → ally, 취소 zone·잘못된 타겟 → denied, 그 외 → grabbing.
func _drag_cursor_for(pos: Vector2) -> String:
	if _drag_card == null:
		return "grabbing"
	if _drag_cancel_ready and pos.y >= BOTTOM_Y:
		return "denied"
	match _drag_target_type():
		"enemy", "enemy_ally":
			for i in range(_enemy_nodes.size()):
				var panel: ColorRect = _enemy_nodes[i]["panel"]
				if panel.visible and BattleManager.is_enemy_alive(i) \
						and panel.get_global_rect().has_point(pos):
					return "attack"
			return "denied"
		"ally":
			for entry in _hero_nodes:
				if entry["panel"].visible and TeamManager.is_alive(entry["hero_id"]) \
						and entry["panel"].get_global_rect().has_point(pos):
					return "ally"
			return "denied"
		"dead_ally":
			for entry in _hero_nodes:
				if entry["panel"].visible and not TeamManager.is_alive(entry["hero_id"]) \
						and entry["panel"].get_global_rect().has_point(pos):
					return "ally"
			return "denied"
		"none":
			return "grabbing"
	return "grabbing"

func _drag_arrow_color(pos: Vector2) -> Color:
	if _drag_card == null:
		return _ARROW_GOLD
	if pos.y >= BOTTOM_Y:
		return _ARROW_GRAY
	match _drag_target_type():
		"enemy", "enemy_ally":
			for i in range(_enemy_nodes.size()):
				var panel: ColorRect = _enemy_nodes[i]["panel"]
				if panel.visible and BattleManager.is_enemy_alive(i) \
						and panel.get_global_rect().has_point(pos):
					return _ARROW_GOLD
			return _ARROW_GRAY
		"ally":
			for entry in _hero_nodes:
				if entry["panel"].visible and TeamManager.is_alive(entry["hero_id"]) \
						and entry["panel"].get_global_rect().has_point(pos):
					return _ARROW_GOLD
			return _ARROW_GRAY
		"dead_ally":
			for entry in _hero_nodes:
				if entry["panel"].visible and not TeamManager.is_alive(entry["hero_id"]) \
						and entry["panel"].get_global_rect().has_point(pos):
					return _ARROW_GOLD
			return _ARROW_GRAY
		"none":
			return _ARROW_GOLD
	return _ARROW_GOLD

func _update_drag_arrow(_end_pos: Vector2) -> void:
	# 화살표 머리는 grabbing 커서로 대체 — 커서는 OS 가 마우스 위치를 따라가므로 별도 업데이트 불필요.
	pass

func _update_drag_chevrons() -> void:
	if _drag_chevrons.is_empty():
		return
	var start := _drag_start_pos
	var end_pos := _drag_end_pos
	var ctrl := (start + end_pos) * 0.5 + Vector2(0, -200.0)
	var base := _drag_arrow_color(end_pos)
	var n := _drag_chevrons.size()
	for i in range(n):
		var t_raw: float = fmod(_drag_t_offset + float(i) / float(n), 1.0)
		var t: float = t_raw * 0.88
		var p: Vector2 = (1.0-t)*(1.0-t)*start + 2.0*(1.0-t)*t*ctrl + t*t*end_pos
		var tangent: Vector2 = (2.0*(1.0-t)*(ctrl - start) + 2.0*t*(end_pos - ctrl)).normalized()
		var alpha: float = t_raw
		var scale_factor: float = lerp(0.08, 0.5, t_raw)
		var chev: Sprite2D = _drag_chevrons[i]
		chev.position = p.round()
		if PixelSprite.enabled:
			chev.texture = BattleDots.chevron(roundi(lerpf(3.0, 11.0, t_raw)), tangent.angle())
			chev.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			chev.position = (p * 0.5).round() * 2.0
			chev.rotation = 0.0
			chev.scale = Vector2(2, 2)
			chev.modulate = Color(base.r, base.g, base.b, minf(alpha * 1.4, 1.0))
			continue
		chev.rotation = tangent.angle()
		chev.scale = Vector2.ONE * scale_factor * ARROW_CHEVRON_TEX.get_width() / chev.texture.get_width()
		chev.modulate = Color(base.r, base.g, base.b, alpha)
