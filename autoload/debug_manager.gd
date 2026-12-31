# autoload/debug_manager.gd
# 디버그 빌드에서만 쓰는 단축키. 키마다 할 일은 _space_commands·_shift_commands 표에 있다.
extends Node

const Dialogs := preload("res://scenes/debug/debug_dialogs.gd")
const FrameProfiler := preload("res://scenes/debug/frame_profiler.gd")
const RectOverlay := preload("res://scenes/debug/rect_overlay.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const EnemyFactory := preload("res://autoload/run/enemy_factory.gd")
const EventPool := preload("res://autoload/run/event_pool.gd")
const CommonCards := preload("res://resources/cards/cards_common.gd")

const MAX_ENEMIES := 6
const GREY := Color(0.55, 0.55, 0.55)
const PILOT_ENEMIES := ["satyr", "ice_wolf", "snake"]
const RARITY_COLORS := {
	CardResource.Rarity.COMMON: Color(1.0, 1.0, 1.0),
	CardResource.Rarity.UNCOMMON: Color(0.3, 0.6, 1.0),
	CardResource.Rarity.RARE: Color(0.7, 0.3, 1.0),
	CardResource.Rarity.LEGENDARY: Color(1.0, 0.6, 0.1),
	CardResource.Rarity.DIVINE: Color(1.0, 0.2, 0.2),
}
const _SHORTCUT_TEXT := """── 전투 전용 ──
[Shift+Q]  전투 즉시 승리
[Shift+I]  무적 토글 (영웅 피해 차단)
[Shift+E]  무한 코스트 토글
[Shift+D]  카드 1장 드로우
[Shift+H]  HP 설정 → 적/영웅 클릭
[Shift+G]  그리드 토글
[Shift+O]  더미 몬스터 추가
[Shift+S]  더미 소환수 추가 (1번 영웅)
[Shift+K]  마우스 위치로 킬캠 줌인/줌아웃
── 전체 공통 ──
[Shift+T]  번역 키 표시 토글
[Shift+B]  영웅 HP 조정
[Shift+W]  현재 챕터 즉시 클리어
[Shift+F]  현재 Act 클리어 → 다음 Act 진입
[Shift+P]  파티에 영웅 추가
[Shift+A]  카드 추가 창
[Shift+R]  덱 편집기 (카드 제거)
[Shift+U]  카드 강화
[Shift+N]  영웅 즉시 해금 창
[Shift+L]  렐릭 추가 창
[Shift+X]  렐릭 제거 창
[Shift+Y]  배경 sprite/캐릭터 박스+xyz 오버레이
[Shift+J]  픽셀 그림 ↔ 옛 일러스트
[Shift+C]  목록 고정/해제
── 씬 이동 ──
[Shift+M]  몬스터 선택 전투
[Shift+V]  이벤트 씬 입장
[Space+S]  상점 즉시 입장
[Space+G]  골드 추가 창
[Space+L]  레이블 렉트 표시 토글
[Space+B]  버튼 렉트 표시 토글
[Space+R]  휴식 씬 입장
[Space+P]  프레임 스파이크 프로파일러 토글
[Space+1]  픽셀 시범 전투 (연습 판, 저장 안 됨)
[Space+2]  픽셀 시범 보스 (연습 판, 저장 안 됨)
[Space+3]  픽셀 영웅 전투 — 이순신·클레오파트라·잔 다르크 (연습 판)
[Space+4]  픽셀 영웅 전투 — 칭기즈 칸·무사시·나폴레옹 (연습 판)
[Space+5]  병사 전투 — 나폴레옹·이순신·칭기즈 칸, 병사 셋씩 (연습 판)"""

var _pinned_label: Label = null
var _hover_lbl: Label = null
var _show_keys: bool = false
var _saved_translations: Array = []
var _space_held: bool = false
var _label_rects: CanvasLayer = null
var _button_rects: CanvasLayer = null
var _profiler: FrameProfiler = null
var _profiler_indicator: Label = null

# Space를 누른 채 누르는 키 (Shift+S/G는 전투 전용이라 충돌 방지)
var _space_commands := {
	KEY_S: _enter_shop,
	KEY_G: _open_gold_dialog,
	KEY_L: _toggle_label_rects,
	KEY_B: _toggle_button_rects,
	KEY_R: GameManager.request_scene.bind("res://scenes/rest/rest_scene.tscn"),
	KEY_P: _toggle_profiler,
	KEY_1: _start_pixel_pilot.bind(PILOT_ENEMIES),
	KEY_2: _start_pixel_pilot.bind(["hydra"]),
	KEY_3: _start_pixel_pilot.bind(PILOT_ENEMIES, ["yi_sun_sin", "cleopatra", "joan_of_arc"]),
	KEY_4: _start_pixel_pilot.bind(PILOT_ENEMIES, ["genghis_khan", "musashi", "napoleon"]),
	KEY_5: _start_soldier_pilot,
}
# Shift와 함께 누르는 키
var _shift_commands := {
	KEY_C: _toggle_pinned_list,
	KEY_Y: _call_on_scene.bind("toggle_bg_debug"),
	KEY_J: _toggle_pixel_look,
	KEY_K: _play_kill_cam_at_mouse,
	KEY_T: _toggle_key_mode,
	KEY_W: GameManager.win_run,
	KEY_F: _clear_act,
	KEY_A: _open_card_add_dialog,
	KEY_R: _open_card_remove_dialog,
	KEY_U: _open_card_upgrade_dialog,
	KEY_P: _open_hero_add_dialog,
	KEY_N: _open_hero_unlock_dialog,
	KEY_L: _open_relic_add_dialog,
	KEY_X: _open_relic_remove_dialog,
	KEY_M: _open_monster_pick_dialog,
	KEY_B: _open_hero_hp_dialog,
	KEY_V: _open_event_enter_dialog,
}


func _ready() -> void:
	if not OS.is_debug_build():
		return
	var layer := CanvasLayer.new()
	layer.layer = 100

	var hover_lbl := Label.new()
	hover_lbl.text = "🛠 디버그 단축키"
	hover_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hover_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hover_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hover_lbl.offset_left = -160
	hover_lbl.offset_top = -30
	hover_lbl.add_theme_font_size_override("font_size", 13)
	hover_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	hover_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	hover_lbl.tooltip_text = _SHORTCUT_TEXT
	layer.add_child(hover_lbl)
	_hover_lbl = hover_lbl
	_apply_key_mode_style()

	_pinned_label = Label.new()
	_pinned_label.text = "🛠 디버그 단축키\n" + _SHORTCUT_TEXT
	_pinned_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_pinned_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_pinned_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_pinned_label.offset_left = -220
	_pinned_label.offset_top = -260
	_pinned_label.add_theme_font_size_override("font_size", 12)
	_pinned_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3, 0.85))
	_pinned_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pinned_label.visible = false
	layer.add_child(_pinned_label)

	add_child(layer)

	_profiler_indicator = Label.new()
	_profiler_indicator.text = "● PROFILER ON"
	_profiler_indicator.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_profiler_indicator.offset_left = 8.0
	_profiler_indicator.offset_top = 8.0
	_profiler_indicator.add_theme_font_size_override("font_size", 12)
	_profiler_indicator.add_theme_color_override("font_color", Color(0.4, 1.0, 0.4))
	_profiler_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_profiler_indicator.visible = false
	layer.add_child(_profiler_indicator)


func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	# Space 홀드 상태 추적
	if event.keycode == KEY_SPACE and not event.echo:
		_space_held = event.pressed
		return
	if not event.pressed or event.echo:
		return
	if event.shift_pressed:
		if _shift_commands.has(event.keycode):
			_shift_commands[event.keycode].call()
	elif _space_held and _space_commands.has(event.keycode):
		_space_commands[event.keycode].call()


func _enter_shop() -> void:
	GameManager.change_state(GameManager.GameState.SHOP)
	GameManager.request_scene("res://scenes/shop/shop_scene.tscn")


# 병사 부리는 세 영웅, 병사 셋씩
func _start_soldier_pilot() -> void:
	var owners := ["napoleon", "yi_sun_sin", "genghis_khan"]
	BattleManager.battle_started.connect(func() -> void:
		for id: String in owners:
			for i in 3:
				BattleManager.debug_add_dummy_token(id), CONNECT_ONE_SHOT)
	_start_pixel_pilot(PILOT_ENEMIES, owners)


func _toggle_pinned_list() -> void:
	if _pinned_label != null:
		_pinned_label.visible = not _pinned_label.visible


func _call_on_scene(method: String) -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method(method):
		scene.call(method)


# 픽셀 그림 ↔ 옛 일러스트. 전투 중이면 그 자리에서, 다른 화면이면 다시 열어서 바꾼다.
func _toggle_pixel_look() -> void:
	PixelSprite.enabled = not PixelSprite.enabled
	var scene := get_tree().current_scene
	if scene and scene.has_method("refresh_pixel_look"):
		scene.call("refresh_pixel_look")
	else:
		get_tree().reload_current_scene()


# 디버그 — kill_cam_enabled 무관
func _play_kill_cam_at_mouse() -> void:
	var scene := get_tree().current_scene
	if scene and scene.has_method("debug_play_kill_cam"):
		scene.call("debug_play_kill_cam", scene.get_global_mouse_position())


func _toggle_key_mode() -> void:
	_show_keys = not _show_keys
	if _show_keys:
		_remove_all_translations()
	else:
		_restore_all_translations()
	_apply_key_mode_style()
	get_tree().reload_current_scene()


func _clear_act() -> void:
	GameManager.pending_boss_upgrade = false
	GameManager.pending_boss_recruit = false
	if GameManager.current_act < GameManager.MAX_ACTS:
		GameManager.start_next_act()
	else:
		GameManager.win_run()


# ── 카드 ────────────────────────────────────────────

func _open_card_add_dialog() -> void:
	var opts: Array = []
	for hero: Resource in TeamManager.heroes:
		# 모든 영웅이 쓰는 반격 카드는 영웅마다 owner_id를 달리해 만든다.
		var cards := CardCatalog.pool_of(hero.hero_id) + [CommonCards.counter(hero.hero_id)]
		for card: Resource in cards:
			opts.append(_card_option(card, hero.hero_id, "  C%d" % card.cost))
	_sort_card_opts(opts)
	Dialogs.pick_many("카드 추가", opts, "덱 추가", func(picked: Array) -> void:
		for card: Resource in picked:
			DeckManager.add_card_to_deck(card.duplicate(true))
	)


func _open_card_remove_dialog() -> void:
	var opts: Array = []
	for card: Resource in DeckManager.get_full_deck():
		var level := " +%d" % card.upgrade_level if card.upgrade_level > 0 else ""
		opts.append(_card_option(card, card.owner_id, "%s (코%d)" % [level, card.cost]))
	_sort_card_opts(opts)
	Dialogs.pick_many("덱 편집 — 제거할 카드", opts, "제거", func(picked: Array) -> void:
		for card: Resource in picked:
			DeckManager.remove_from_deck(card)
		if not picked.is_empty():
			DeckManager.hand_changed.emit()
	)


func _open_card_upgrade_dialog() -> void:
	var opts: Array = []
	for card: Resource in DeckManager.get_full_deck():
		if card.can_upgrade():
			var level := " +%d → +%d" % [card.upgrade_level, card.upgrade_level + 1]
			opts.append(_card_option(card, card.owner_id, "%s (코%d)" % [level, card.cost]))
	_sort_card_opts(opts)
	Dialogs.pick_many("카드 강화", opts, "강화", func(picked: Array) -> void:
		for card: Resource in picked:
			GameManager.upgrade_card(card)
		if not picked.is_empty():
			DeckManager.hand_changed.emit()
	)


func _card_option(card: Resource, owner_id: String, detail: String) -> Array:
	var effects: Array = card.effects.map(func(e: Resource) -> String: return e.display_text())
	var text := "[%s] %s%s  |  %s" % [
		owner_id, tr(card.card_name), detail, " / ".join(effects)
	]
	return [text, card, RARITY_COLORS.get(card.rarity, Color.WHITE)]


func _sort_card_opts(opts: Array) -> void:
	opts.sort_custom(func(a: Array, b: Array) -> bool:
		if a[1].owner_id != b[1].owner_id:
			return a[1].owner_id < b[1].owner_id
		return a[1].rarity < b[1].rarity
	)


# ── 영웅 파티 추가 ──────────────────────────────────

func _open_hero_add_dialog() -> void:
	var party: Array = TeamManager.heroes.map(func(h: Resource) -> String: return h.hero_id)
	if party.size() >= 3:
		Dialogs.notice("파티 추가 불가", "파티원이 이미 3명입니다.")
		return
	var opts: Array = []
	for hid: String in HeroRegistry.all_hero_ids():
		var status := "  (파티 중)" if hid in party else ""
		opts.append([_hero_label(hid) + status, hid, GREY if hid in party else Color.WHITE])
	Dialogs.pick_many("파티에 영웅 추가", opts, "추가", func(picked: Array) -> void:
		for hid: String in picked:
			if hid in party:
				continue
			var hero := HeroRegistry.make_hero(hid)
			TeamManager.add_hero(hero)
			GameManager.add_starter_deck(hero)
	)


func _hero_label(hero_id: String) -> String:
	var info: Dictionary = HeroRegistry.get_display_info(hero_id)
	return "%s  [%s]" % [tr(info.get("name", hero_id)), hero_id]


# ── 영웅 해금 ───────────────────────────────────────

func _open_hero_unlock_dialog() -> void:
	var opts: Array = []
	for hid: String in HeroRegistry.all_hero_ids():
		var unlocked: bool = ProgressManager.is_hero_unlocked(hid)
		var status := "해금됨" if unlocked else "잠금"
		var text := "%s  —  %s" % [_hero_label(hid), status]
		opts.append([text, hid, GREY if unlocked else Color.WHITE])
	Dialogs.pick_many("영웅 즉시 해금", opts, "즉시 해금", func(picked: Array) -> void:
		for hid: String in picked:
			if ProgressManager.unlock_hero(hid):
				ProgressManager.hero_unlocked.emit(hid)
	, true)

# ── 렐릭 추가 ───────────────────────────────────────

func _open_relic_add_dialog() -> void:
	# 도감과 동일한 단일 소스 — build_pool + 이벤트 전용(신성한 두루마리)까지 모두 포함
	var opts: Array = []
	for r: Resource in RelicCatalog.get_all_relics():
		var owned: bool = GameManager.has_relic(r.relic_name)
		var suffix := "  (보유중)" if owned else ""
		opts.append([_relic_label(r, suffix), r, GREY if owned else Color.WHITE])
	Dialogs.pick_many("렐릭 추가", opts, "획득", func(picked: Array) -> void:
		for r: Resource in picked:
			GameManager.add_relic(r)
	, true)


func _relic_label(relic: Resource, suffix: String = "") -> String:
	var effect: String = relic.format_description(tr(relic.display_description_key()))
	return "%s%s  —  %s" % [tr(relic.relic_name), suffix, effect]


# ── 렐릭 제거 ───────────────────────────────────────

func _open_relic_remove_dialog() -> void:
	if GameManager.relics.is_empty():
		Dialogs.notice("렐릭 제거", "보유 중인 렐릭이 없습니다.")
		return
	var opts: Array = []
	for r: Resource in GameManager.relics:
		opts.append([_relic_label(r), r, Color.WHITE])
	Dialogs.pick_many("렐릭 제거", opts, "제거", func(picked: Array) -> void:
		for r: Resource in picked:
			GameManager.relics.erase(r)
	)

# ── 영웅 HP 조정 ────────────────────────────────────

func _open_hero_hp_dialog() -> void:
	var heroes: Array = TeamManager.heroes
	if heroes.is_empty():
		return
	var dlg := Dialogs.make("영웅 HP 조정", "적용", Vector2i(440, 60 + heroes.size() * 52))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	var edits: Dictionary = {}  # 영웅 → LineEdit
	for hero: Resource in heroes:
		edits[hero] = LineEdit.new()
		vbox.add_child(_make_hp_row(hero, edits[hero]))
	dlg.add_child(vbox)
	dlg.confirmed.connect(func() -> void:
		for hero: Resource in edits:
			_set_hero_hp(hero.hero_id, clampi(edits[hero].text.to_int(), 0, hero.max_hp))
	)
	Dialogs.open(dlg)


func _make_hp_row(hero: Resource, edit: LineEdit) -> HBoxContainer:
	var alive: bool = TeamManager.is_alive(hero.hero_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)

	var name_lbl := Label.new()
	name_lbl.text = tr(hero.hero_name) + ("" if alive else "  (사망)")
	name_lbl.custom_minimum_size = Vector2(130, 0)
	if not alive:
		name_lbl.add_theme_color_override("font_color", GREY)
	row.add_child(name_lbl)

	edit.text = str(TeamManager.get_current_hp(hero.hero_id))
	edit.custom_minimum_size = Vector2(70, 0)
	row.add_child(edit)

	var max_lbl := Label.new()
	max_lbl.text = "/ %d" % hero.max_hp
	row.add_child(max_lbl)

	var presets := {"MAX": hero.max_hp, "½": maxi(1, hero.max_hp >> 1), "1": 1}
	for text: String in presets:
		var button := Button.new()
		button.text = text
		button.pressed.connect(func() -> void: edit.text = str(presets[text]))
		row.add_child(button)
	return row


func _set_hero_hp(hero_id: String, hp: int) -> void:
	if hp <= 0:
		if TeamManager.is_alive(hero_id):
			TeamManager.take_damage(hero_id, TeamManager.get_current_hp(hero_id))
	elif not TeamManager.is_alive(hero_id):
		TeamManager.revive(hero_id, hp)
	else:
		TeamManager.set_hp(hero_id, hp)


# ── 몬스터 선택 전투 ────────────────────────────────

func _open_monster_pick_dialog() -> void:
	var opts: Array = []
	for myth: String in EnemyFactory.MYTHOLOGIES:
		var entry: Dictionary = EnemyFactory.MYTHOLOGIES[myth]
		var seen: Dictionary = {}
		for encounter: Array in entry["normals"].encounters():
			for fn: String in encounter:
				if not seen.has(fn):
					seen[fn] = true
					opts.append(_monster_option(myth, "일반", entry["normals"], fn, Color.WHITE))
		for i in entry["acts"].size():
			var act_mod: GDScript = entry["acts"][i]
			var elite_grade := "엘리트 A%d" % (i + 1)
			for fn: String in act_mod.elites():
				opts.append(_monster_option(myth, elite_grade, act_mod, fn, Color(0.9, 0.7, 0.3)))
			var boss_grade := "보스 A%d" % (i + 1)
			var boss_color := Color(1.0, 0.4, 0.4)
			opts.append(_monster_option(myth, boss_grade, act_mod, act_mod.boss(), boss_color))

	var title := "몬스터 선택 전투 (최대 %d마리)" % MAX_ENEMIES
	Dialogs.pick_many(title, opts, "전투 시작", func(picked: Array) -> void:
		if picked.is_empty():
			return
		GameManager.pending_enemies = picked.slice(0, MAX_ENEMIES).map(
			func(make_enemy: Callable) -> Resource: return make_enemy.call()
		)
		GameManager.request_scene("res://scenes/battle/battle_scene.tscn")
	)


func _monster_option(
	myth: String, grade: String, source: GDScript, fn: String, color: Color
) -> Array:
	var scene: PackedScene = load("res://characters/enemies/satyr/satyr.tscn")
	var enemy: Resource = source.call(fn, scene)
	var label := "[%s · %s]  %s" % [myth, grade, tr(enemy.enemy_name)]
	return [label, Callable(source, fn).bind(scene), color]


# ── 픽셀 시범 전투 (Space+1 ~ Space+5) ───────────────
# 연습 판을 새로 시작하고 렐릭 몇 개를 준다. 저장된 판은 그대로라 첫 화면에서 이어할 수 있다.
func _start_pixel_pilot(names: Array, heroes: Array = ["napoleon"]) -> void:
	GameManager.start_run(heroes[0], 1, true)
	for id in heroes.slice(1):
		var hero: Resource = HeroRegistry.make_hero(id)
		TeamManager.add_hero(hero)
		GameManager.add_starter_deck(hero)
	for relic in RelicCatalog.get_all_relics().slice(0, 9):
		GameManager.add_relic(relic)
	var node_scene := EnemyFactory.placeholder_scene()
	var from := {
		"satyr": load("res://resources/enemies/greek/greek_normals.gd"),
		"snake": load("res://resources/enemies/greek/greek_normals.gd"),
		"ice_wolf": load("res://resources/enemies/norse/norse_normals.gd"),
		"hydra": load("res://resources/enemies/greek/greek_act1.gd"),
	}
	GameManager.pending_enemies = names.map(
			func(n: String) -> Resource: return from[n].call(n, node_scene)
	)
	GameManager.request_scene("res://scenes/battle/battle_scene.tscn")


# ── 이벤트 씬 입장 ──────────────────────────────────

func _open_event_enter_dialog() -> void:
	var available_names: Dictionary = {}
	for ev: Resource in GameManager.current_event_pool():
		available_names[ev.event_name] = true

	var available_opts: Array = []
	var unavailable_opts: Array = []
	var seen: Dictionary = {}
	for ev: Resource in EventPool.build_all():
		if ev.event_name in seen:
			continue
		seen[ev.event_name] = true
		var desc := tr(ev.description)
		var label := tr(ev.event_name) + ("  —  " + desc if desc != "" else "")
		if ev.event_name in available_names:
			available_opts.append([label, ev, true, Color.WHITE])
		else:
			unavailable_opts.append([label, ev, false, Color(0.5, 0.5, 0.5)])

	var opts := available_opts + unavailable_opts
	Dialogs.pick_one("이벤트 씬 입장", opts, "입장", func(ev: Resource) -> void:
		GameManager.pending_event = ev
		GameManager.request_scene("res://scenes/event/event_scene.tscn")
	)

# ── 골드 추가 ────────────────────────────────────────

func _open_gold_dialog() -> void:
	var dlg := Dialogs.make("골드 추가", "추가", Vector2i(340, 120))
	var vbox := VBoxContainer.new()
	var lbl := Label.new()
	lbl.text = "현재 골드: %d\n추가할 금액:" % GameManager.gold
	vbox.add_child(lbl)
	var hbox := HBoxContainer.new()
	for amount: int in [50, 100, 200, 500, 1000]:
		var button := Button.new()
		button.text = "+%d" % amount
		button.pressed.connect(func() -> void:
			GameManager.add_gold(amount)
			lbl.text = "현재 골드: %d\n추가할 금액:" % GameManager.gold
		)
		hbox.add_child(button)
	vbox.add_child(hbox)
	dlg.add_child(vbox)
	Dialogs.open(dlg, false)


func _remove_all_translations() -> void:
	_saved_translations.clear()
	while true:
		var found := false
		for locale in Array(TranslationServer.get_loaded_locales()):
			var t := TranslationServer.get_translation_object(locale)
			if t != null:
				_saved_translations.append(t)
				TranslationServer.remove_translation(t)
				found = true
		if not found:
			break


func _restore_all_translations() -> void:
	for t in _saved_translations:
		TranslationServer.add_translation(t)
	_saved_translations.clear()
	TranslationServer.set_locale(LocaleManager.current_locale)


func _toggle_label_rects() -> void:
	if _label_rects:
		_label_rects.queue_free()
		_label_rects = null
	else:
		_label_rects = RectOverlay.show_labels(self)


func _toggle_button_rects() -> void:
	if _button_rects:
		_button_rects.queue_free()
		_button_rects = null
	else:
		_button_rects = RectOverlay.show_buttons(self)


func _apply_key_mode_style() -> void:
	if _hover_lbl == null:
		return
	if _show_keys:
		_hover_lbl.text = "🛠 디버그 [KEY MODE]"
		_hover_lbl.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
	else:
		_hover_lbl.text = "🛠 디버그 단축키"
		_hover_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))


# ── 프레임 스파이크 프로파일러 ──────────────────────────────────────────────

func _toggle_profiler() -> void:
	if _profiler:
		_profiler.queue_free()
		_profiler = null
	else:
		_profiler = FrameProfiler.new()
		add_child(_profiler)
	_profiler_indicator.visible = _profiler != null
	print("[Profiler] ", "ON" if _profiler else "OFF")
