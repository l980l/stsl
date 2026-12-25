# autoload/debug_manager.gd
extends Node

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _SHORTCUT_TEXT = "── 전투 전용 ──\n[Shift+Q]  전투 즉시 승리\n[Shift+I]  무적 토글 (영웅 피해 차단)\n[Shift+E]  무한 코스트 토글\n[Shift+D]  카드 1장 드로우\n[Shift+H]  HP 설정 → 적/영웅 클릭\n[Shift+G]  그리드 토글\n[Shift+O]  더미 몬스터 추가\n[Shift+S]  더미 소환수 추가 (1번 영웅)\n[Shift+K]  마우스 위치로 킬캠 줌인/줌아웃\n── 전체 공통 ──\n[Shift+T]  번역 키 표시 토글\n[Shift+B]  영웅 HP 조정\n[Shift+W]  현재 챕터 즉시 클리어\n[Shift+F]  현재 Act 클리어 → 다음 Act 진입\n[Shift+P]  파티에 영웅 추가\n[Shift+A]  카드 추가 창\n[Shift+R]  덱 편집기 (카드 제거)\n[Shift+U]  카드 강화\n[Shift+N]  영웅 즉시 해금 창\n[Shift+L]  렐릭 추가 창\n[Shift+X]  렐릭 제거 창\n[Shift+Y]  배경 sprite/캐릭터 박스+xyz 오버레이\n[Shift+J]  픽셀 그림 ↔ 옛 일러스트\n[Shift+C]  목록 고정/해제\n── 씬 이동 ──\n[Shift+M]  몬스터 선택 전투\n[Shift+V]  이벤트 씬 입장\n[Space+S]  상점 즉시 입장\n[Space+G]  골드 추가 창\n[Space+L]  레이블 렉트 표시 토글\n[Space+B]  버튼 렉트 표시 토글\n[Space+R]  휴식 씬 입장\n[Space+P]  프레임 스파이크 프로파일러 토글\n[Space+1]  픽셀 시범 전투 (연습 판, 저장 안 됨)\n[Space+2]  픽셀 시범 보스 (연습 판, 저장 안 됨)\n[Space+3]  픽셀 영웅 전투 — 이순신·클레오파트라·잔 다르크 (연습 판)\n[Space+4]  픽셀 영웅 전투 — 칭기즈 칸·무사시·나폴레옹 (연습 판)\n[Space+5]  병사 전투 — 나폴레옹·이순신·칭기즈 칸, 병사 셋씩 (연습 판)"

var _pinned_label: Label = null
var _hover_lbl: Label = null
var _show_keys: bool = false
var _saved_translations: Array = []
var _space_held: bool = false
var _label_rect_layer: CanvasLayer = null
var _label_rects_active: bool = false
var _button_rect_layer: CanvasLayer = null
var _button_rects_active: bool = false

const _SPIKE_BUFFER_FRAMES: int = 60
const _SPIKE_THRESHOLD_MS: float = 33.3
const _SPIKE_RATIO: float = 2.5
const _WARMUP_FRAMES: int = 60
const _LOG_PATH := "res://log/spike_log.txt"

var _profiler_active: bool = false
var _spike_buffer: Array = []
var _warmup_left: int = 0
var _last_spike_msec: int = 0
var _profiler_indicator: Label = null
var _log_file: FileAccess = null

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

	set_process(false)

func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	# Space 홀드 상태 추적
	if event.keycode == KEY_SPACE and not event.echo:
		_space_held = event.pressed
		return
	if not event.pressed or event.echo:
		return
	# Space+S/G 단축키 (Shift+S/G는 전투 전용이라 충돌 방지)
	if _space_held and not event.shift_pressed:
		match event.keycode:
			KEY_S:
				GameManager.change_state(GameManager.GameState.SHOP)
				GameManager._request_scene("res://scenes/shop/shop_scene.tscn")
				return
			KEY_G:
				_open_gold_dialog()
				return
			KEY_L:
				_toggle_label_rects()
				return
			KEY_B:
				_toggle_button_rects()
				return
			KEY_R:
				GameManager._request_scene("res://scenes/rest/rest_scene.tscn")
				return
			KEY_P:
				_toggle_profiler()
				return
			KEY_1:
				_start_pixel_pilot(["satyr", "ice_wolf", "snake"])
				return
			KEY_2:
				_start_pixel_pilot(["hydra"])
				return
			KEY_3:
				_start_pixel_pilot(["satyr", "ice_wolf", "snake"], ["yi_sun_sin", "cleopatra", "joan_of_arc"])
				return
			KEY_4:
				_start_pixel_pilot(["satyr", "ice_wolf", "snake"], ["genghis_khan", "musashi", "napoleon"])
				return
			KEY_5:  # 병사 부리는 세 영웅, 병사 셋씩
				BattleManager.battle_started.connect(func() -> void:
					for id in ["napoleon", "yi_sun_sin", "genghis_khan"]:
						for i in 3:
							BattleManager.debug_add_dummy_token(id), CONNECT_ONE_SHOT)
				_start_pixel_pilot(["satyr", "ice_wolf", "snake"], ["napoleon", "yi_sun_sin", "genghis_khan"])
				return
	if not event.shift_pressed:
		return
	if event.keycode == KEY_C:
		if _pinned_label != null:
			_pinned_label.visible = not _pinned_label.visible
		return
	if event.keycode == KEY_Y:
		# Shift+Y — 배경 sprite + 캐릭터 노드 박스 + xyz 디버그 오버레이
		var scene := get_tree().current_scene
		if scene and scene.has_method("toggle_bg_debug"):
			scene.call("toggle_bg_debug")
		return
	if event.keycode == KEY_J:
		# Shift+J — 픽셀 그림 ↔ 옛 일러스트. 전투 중이면 그 자리에서, 다른 화면이면 다시 열어서 바꾼다.
		PixelSprite.enabled = not PixelSprite.enabled
		var scene := get_tree().current_scene
		if scene and scene.has_method("refresh_pixel_look"):
			scene.call("refresh_pixel_look")
		else:
			get_tree().reload_current_scene()
		return
	if event.keycode == KEY_K:
		# Shift+K — 마우스 위치로 킬캠 줌인/줌아웃 (디버그 — kill_cam_enabled 무관)
		var scene := get_tree().current_scene
		if scene and scene.has_method("debug_play_kill_cam"):
			scene.call("debug_play_kill_cam", scene.get_global_mouse_position())
		return
	if event.keycode == KEY_T:
		_show_keys = not _show_keys
		if _show_keys:
			_remove_all_translations()
		else:
			_restore_all_translations()
		_apply_key_mode_style()
		get_tree().reload_current_scene()
		return
	match event.keycode:
		KEY_W:
			GameManager._end_run_won()
		KEY_F:
			GameManager.pending_boss_upgrade = false
			GameManager.pending_boss_recruit = false
			if GameManager.current_act < GameManager.MAX_ACTS:
				GameManager._start_next_act()
			else:
				GameManager._end_run_won()
		KEY_A:
			var opts := _collect_party_card_pools()
			_make_checkbox_dialog("카드 추가", opts, "덱 추가", func(picked: Array):
				for card in picked:
					DeckManager.add_card_to_deck(card.duplicate(true))
			)
		KEY_R:
			var opts: Array = []
			for card in DeckManager.get_full_deck():
				var suffix := " +%d" % card.upgrade_level if card.upgrade_level > 0 else ""
				opts.append(["[%s] %s%s (코%d)  |  %s" % [card.owner_id, tr(card.card_name), suffix, card.cost, _effect_summary(card)], card, _rarity_color(card.rarity)])
			_sort_card_opts(opts)
			_make_checkbox_dialog("덱 편집 — 제거할 카드", opts, "제거", func(picked: Array):
				for card in picked:
					DeckManager.remove_from_deck(card)
				if not picked.is_empty():
					DeckManager.hand_changed.emit()
			)
		KEY_U:
			var opts: Array = []
			for card in DeckManager.get_full_deck():
				if not card.can_upgrade():
					continue
				var suffix := " +%d → +%d" % [card.upgrade_level, card.upgrade_level + 1]
				opts.append(["[%s] %s%s (코%d)  |  %s" % [card.owner_id, tr(card.card_name), suffix, card.cost, _effect_summary(card)], card, _rarity_color(card.rarity)])
			_sort_card_opts(opts)
			_make_checkbox_dialog("카드 강화", opts, "강화", func(picked: Array):
				for card in picked:
					GameManager.upgrade_card(card)
				if not picked.is_empty():
					DeckManager.hand_changed.emit()
			)
		KEY_P:
			_open_hero_add_dialog()
		KEY_N:
			_open_hero_unlock_dialog()
		KEY_L:
			_open_relic_add_dialog()
		KEY_X:
			_open_relic_remove_dialog()
		KEY_M:
			_open_monster_pick_dialog()
		KEY_B:
			_open_hero_hp_dialog()
		KEY_V:
			_open_event_enter_dialog()

# ── 영웅 파티 추가 ──────────────────────────────────

func _open_hero_add_dialog() -> void:
	var HR = load("res://resources/heroes/hero_registry.gd")
	var tm = get_tree().root.get_node_or_null("TeamManager")
	var current_ids: Dictionary = {}
	if tm:
		for h in tm.heroes:
			current_ids[h.hero_id] = true
	if current_ids.size() >= 3:
		var dlg := AcceptDialog.new()
		dlg.title = "파티 추가 불가"
		dlg.dialog_text = "파티원이 이미 3명입니다."
		dlg.confirmed.connect(func(): dlg.queue_free())
		dlg.canceled.connect(func(): dlg.queue_free())
		get_tree().root.add_child(dlg)
		SacredTheme.attach_popup_brackets_to_dialog(dlg)
		dlg.popup_centered()
		return
	var opts: Array = []
	for hid in HR.all_hero_ids():
		var info: Dictionary = HR.get_display_info(hid)
		var in_party: bool = hid in current_ids
		var color := Color(0.55, 0.55, 0.55) if in_party else Color.WHITE
		var status := "  (파티 중)" if in_party else ""
		opts.append(["%s  [%s]%s" % [tr(info.get("name", hid)), hid, status], hid, color])
	_make_checkbox_dialog("파티에 영웅 추가", opts, "추가", func(picked: Array):
		for hid in picked:
			if hid in current_ids:
				continue
			var hero: Resource = GameManager._make_hero_by_id(hid)
			if hero == null:
				continue
			if tm:
				tm.add_hero(hero)
			GameManager._add_initial_deck_for(hero)
	)

# ── 영웅 해금 ───────────────────────────────────────

func _open_hero_unlock_dialog() -> void:
	var pm: ProgressManagerClass = get_node_or_null("/root/ProgressManager")
	var HR = load("res://resources/heroes/hero_registry.gd")
	var opts: Array = []
	for hid in HR.all_hero_ids():
		var info: Dictionary = HR.get_display_info(hid)
		var locked: bool = pm == null or not pm.is_hero_unlocked(hid)
		var color := Color.WHITE if locked else Color(0.55, 0.55, 0.55)
		var status := "잠금" if locked else "해금됨"
		opts.append(["%s  [%s]  —  %s" % [tr(info.get("name", hid)), hid, status], hid, color])
	_make_checkbox_dialog("영웅 즉시 해금", opts, "즉시 해금", func(picked: Array):
		if pm == null:
			return
		for hid in picked:
			if pm.unlock_hero(hid):
				pm.hero_unlocked.emit(hid)
	, true)

# ── 렐릭 추가 ───────────────────────────────────────

func _open_relic_add_dialog() -> void:
	# 도감과 동일한 단일 소스 — build_pool + 이벤트 전용(신성한 두루마리)까지 모두 포함
	# (RelicCatalog 은 class_name 전역 클래스 — 직접 호출)
	var all_relics: Array = RelicCatalog.get_all_relics()
	var opts: Array = []
	for r in all_relics:
		var owned: bool = GameManager.has_relic(r.relic_name)
		var color := Color(0.55, 0.55, 0.55) if owned else Color.WHITE
		var suffix := "  (보유중)" if owned else ""
		opts.append(["%s%s  —  %s" % [tr(r.relic_name), suffix, r.format_description(tr(r.display_description_key()))], r, color])
	_make_checkbox_dialog("렐릭 추가", opts, "획득", func(picked: Array):
		for r in picked:
			GameManager.add_relic(r)
	, true)

# ── 렐릭 제거 ───────────────────────────────────────

func _open_relic_remove_dialog() -> void:
	if GameManager.relics.is_empty():
		var dlg := AcceptDialog.new()
		dlg.title = "렐릭 제거"
		dlg.dialog_text = "보유 중인 렐릭이 없습니다."
		dlg.confirmed.connect(func(): dlg.queue_free())
		dlg.canceled.connect(func(): dlg.queue_free())
		get_tree().root.add_child(dlg)
		SacredTheme.attach_popup_brackets_to_dialog(dlg)
		dlg.popup_centered()
		return
	var opts: Array = []
	for r in GameManager.relics:
		opts.append(["%s  —  %s" % [tr(r.relic_name), r.format_description(tr(r.display_description_key()))], r, Color.WHITE])
	_make_checkbox_dialog("렐릭 제거", opts, "제거", func(picked: Array):
		for r in picked:
			GameManager.relics.erase(r)
	)

# ── 영웅 HP 조정 ────────────────────────────────────

func _open_hero_hp_dialog() -> void:
	var heroes: Array = TeamManager.heroes
	if heroes.is_empty():
		return

	var dlg := AcceptDialog.new()
	dlg.title = "영웅 HP 조정"
	dlg.get_ok_button().text = "적용"
	dlg.add_cancel_button("닫기")
	dlg.min_size = Vector2i(440, 60 + heroes.size() * 52)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)

	var edits: Array = []

	for hero in heroes:
		var cur_hp: int = TeamManager.get_current_hp(hero.hero_id)
		var max_hp: int = hero.max_hp
		var alive: bool = TeamManager.is_alive(hero.hero_id)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var name_lbl := Label.new()
		name_lbl.text = tr(hero.hero_name) + ("  (사망)" if not alive else "")
		name_lbl.custom_minimum_size = Vector2(130, 0)
		if not alive:
			name_lbl.add_theme_color_override("font_color", Color(0.55, 0.55, 0.55))
		row.add_child(name_lbl)

		var edit := LineEdit.new()
		edit.text = str(cur_hp)
		edit.custom_minimum_size = Vector2(70, 0)
		row.add_child(edit)

		var max_lbl := Label.new()
		max_lbl.text = "/ %d" % max_hp
		row.add_child(max_lbl)

		var cap_max: int = max_hp
		var max_btn := Button.new()
		max_btn.text = "MAX"
		max_btn.pressed.connect(func(): edit.text = str(cap_max))
		row.add_child(max_btn)

		var half_btn := Button.new()
		half_btn.text = "½"
		half_btn.pressed.connect(func(): edit.text = str(max(1, cap_max >> 1)))
		row.add_child(half_btn)

		var one_btn := Button.new()
		one_btn.text = "1"
		one_btn.pressed.connect(func(): edit.text = "1")
		row.add_child(one_btn)

		vbox.add_child(row)
		edits.append({"hero_id": hero.hero_id, "edit": edit, "max_hp": max_hp})

	dlg.add_child(vbox)

	dlg.confirmed.connect(func():
		for e in edits:
			var val: int = clamp(e["edit"].text.to_int(), 0, e["max_hp"])
			var hid: String = e["hero_id"]
			if val <= 0:
				if TeamManager.is_alive(hid):
					TeamManager.take_damage(hid, TeamManager.get_current_hp(hid))
			elif not TeamManager.is_alive(hid):
				TeamManager.revive(hid, val)
			else:
				TeamManager._hero_hp[hid] = val
				TeamManager.hero_healed.emit(hid, 0)
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	get_tree().root.add_child(dlg)
	SacredTheme.attach_popup_brackets_to_dialog(dlg)
	dlg.popup_centered()

# ── 몬스터 선택 전투 ────────────────────────────────

func _open_monster_pick_dialog() -> void:
	var dummy_scene: PackedScene = load("res://characters/enemies/satyr/satyr.tscn")
	var registry: Dictionary = GameManager._get_mythology_registry()
	var opts: Array = []

	for myth in ["greek", "egyptian", "norse", "buddhist", "daoist", "japanese"]:
		var entry: Dictionary = registry.get(myth, {})
		if entry.is_empty():
			continue

		var normals_mod = entry["normals"]
		var seen: Dictionary = {}
		for encounter in normals_mod.encounters():
			for fn: String in encounter:
				if seen.has(fn):
					continue
				seen[fn] = true
				var enemy: Resource = normals_mod.call(fn, dummy_scene)
				opts.append(["[%s · 일반]  %s" % [myth, tr(enemy.enemy_name)],
					{"module": normals_mod, "fn_name": fn}, Color.WHITE])

		var acts: Array = entry["acts"]
		for act_i in range(acts.size()):
			var act_mod = acts[act_i]
			if act_mod == null:
				continue
			if act_mod.has_method("elites"):
				for fn: String in act_mod.elites():
					var enemy: Resource = act_mod.call(fn, dummy_scene)
					opts.append(["[%s · 엘리트 A%d]  %s" % [myth, act_i + 1, tr(enemy.enemy_name)],
						{"module": act_mod, "fn_name": fn}, Color(0.9, 0.7, 0.3)])
			if act_mod.has_method("boss"):
				var fn: String = act_mod.boss()
				if fn != "":
					var enemy: Resource = act_mod.call(fn, dummy_scene)
					opts.append(["[%s · 보스 A%d]  %s" % [myth, act_i + 1, tr(enemy.enemy_name)],
						{"module": act_mod, "fn_name": fn}, Color(1.0, 0.4, 0.4)])

	_make_checkbox_dialog("몬스터 선택 전투 (최대 %d마리)" % 6, opts, "전투 시작", func(picked: Array):
		if picked.is_empty():
			return
		# 최대 6마리 제한 (MAX_ENEMY_COUNT)
		var enemies: Array = []
		for payload in picked:
			if enemies.size() >= 6:
				break
			var enemy: Resource = payload["module"].call(payload["fn_name"], dummy_scene)
			enemies.append(enemy)
		GameManager.pending_enemies = enemies
		GameManager._request_scene("res://scenes/battle/battle_scene.tscn")
	)

# ── 픽셀 시범 전투 (Space+1 ~ Space+5) ───────────────
# 연습 판을 새로 시작하고 렐릭 몇 개를 준다. 저장된 판은 그대로라 첫 화면에서 이어할 수 있다.
func _start_pixel_pilot(names: Array, heroes: Array = ["napoleon"]) -> void:
	GameManager.start_run(heroes[0], 1, true)
	for id in heroes.slice(1):
		var hero: Resource = HeroRegistry.make_hero(id)
		TeamManager.add_hero(hero)
		GameManager._add_initial_deck_for(hero)
	for relic in RelicCatalog.get_all_relics().slice(0, 9):
		GameManager.add_relic(relic)
	var node_scene: PackedScene = load("res://characters/enemies/enemy_placeholder.tscn")
	var from := {
		"satyr": load("res://resources/enemies/greek/greek_normals.gd"),
		"snake": load("res://resources/enemies/greek/greek_normals.gd"),
		"ice_wolf": load("res://resources/enemies/norse/norse_normals.gd"),
		"hydra": load("res://resources/enemies/greek/greek_act1.gd"),
	}
	GameManager.pending_enemies = names.map(func(n: String) -> Resource: return from[n].call(n, node_scene))
	GameManager._request_scene("res://scenes/battle/battle_scene.tscn")

# ── 이벤트 씬 입장 ──────────────────────────────────

func _open_event_enter_dialog() -> void:
	var all_events: Array = []
	var event_paths := [
		"res://resources/events/events_act1.gd",
		"res://resources/events/events_act2.gd",
		"res://resources/events/events_act3.gd",
		"res://resources/events/events_buddhist.gd",
		"res://resources/events/events_daoist.gd",
		"res://resources/events/events_japanese.gd",
	]
	for path in event_paths:
		if ResourceLoader.exists(path):
			var script = load(path)
			if script and script.has_method("build_pool"):
				all_events.append_array(script.build_pool())

	var available_names: Dictionary = {}
	for ev in GameManager._build_event_pool():
		available_names[ev.event_name] = true

	var available_opts: Array = []
	var unavailable_opts: Array = []
	var seen: Dictionary = {}
	for ev in all_events:
		if ev.event_name in seen:
			continue
		seen[ev.event_name] = true
		var is_avail: bool = ev.event_name in available_names
		var color := Color.WHITE if is_avail else Color(0.5, 0.5, 0.5)
		var desc: String = tr(ev.get("description")) if ev.get("description") != null else ""
		var label: String = "%s  —  %s" % [tr(ev.event_name), desc] if desc != "" else tr(ev.event_name)
		if is_avail:
			available_opts.append([label, ev, true, color])
		else:
			unavailable_opts.append([label, ev, false, color])

	_make_radio_dialog("이벤트 씬 입장", available_opts + unavailable_opts, "입장", func(ev: Resource):
		GameManager.pending_event = ev
		GameManager._request_scene("res://scenes/event/event_scene.tscn")
	)

# ── 골드 추가 ────────────────────────────────────────

func _open_gold_dialog() -> void:
	var dlg := AcceptDialog.new()
	dlg.title = "골드 추가"
	dlg.get_ok_button().text = "추가"
	dlg.add_cancel_button("닫기")
	dlg.min_size = Vector2i(340, 120)

	var vbox := VBoxContainer.new()
	var lbl := Label.new()
	lbl.text = "현재 골드: %d\n추가할 금액:" % GameManager.gold
	vbox.add_child(lbl)

	var amounts := [50, 100, 200, 500, 1000]
	var hbox := HBoxContainer.new()
	for amt in amounts:
		var btn := Button.new()
		btn.text = "+%d" % amt
		btn.pressed.connect(func():
			GameManager.add_gold(amt)
			lbl.text = "현재 골드: %d\n추가할 금액:" % GameManager.gold
		)
		hbox.add_child(btn)
	vbox.add_child(hbox)

	dlg.add_child(vbox)
	dlg.confirmed.connect(func(): dlg.queue_free())
	dlg.canceled.connect(func(): dlg.queue_free())
	get_tree().root.add_child(dlg)
	dlg.popup_centered()

# ── UI 헬퍼 ─────────────────────────────────────────

func _make_checkbox_dialog(title: String, options: Array, confirm_text: String, on_confirm: Callable, show_select_all: bool = false) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = title
	dlg.get_ok_button().text = confirm_text
	dlg.add_cancel_button("닫기")
	dlg.min_size = Vector2i(900, 580)

	var outer := VBoxContainer.new()

	var checks: Array = []

	if show_select_all:
		var toggle_state := [false]
		var sa_btn: Button = dlg.add_button("전체 선택", false)
		sa_btn.pressed.connect(func():
			toggle_state[0] = not toggle_state[0]
			sa_btn.text = "전체 해제" if toggle_state[0] else "전체 선택"
			for c in checks:
				if c.visible:
					c.button_pressed = toggle_state[0]
		)

	# 검색 입력 — 한글/영문 대소문자 무관 substring 매칭. 항목 즉시 visibility 토글.
	var search_row := HBoxContainer.new()
	var search_lbl := Label.new()
	search_lbl.text = "검색"
	search_row.add_child(search_lbl)
	var search_edit := LineEdit.new()
	search_edit.placeholder_text = "이름·ID·효과 일부 입력 (자동 필터)"
	search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search_row.add_child(search_edit)
	outer.add_child(search_row)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(860, 460)
	var vbox := VBoxContainer.new()
	scroll.add_child(vbox)

	for opt in options:
		var cb := CheckBox.new()
		cb.text = opt[0]
		cb.set_meta("payload", opt[1])
		if opt.size() >= 3:
			cb.add_theme_color_override("font_color", opt[2])
		vbox.add_child(cb)
		checks.append(cb)

	search_edit.text_changed.connect(func(text: String) -> void:
		var q := text.strip_edges().to_lower()
		for c in checks:
			if q.is_empty():
				c.visible = true
			else:
				c.visible = c.text.to_lower().find(q) != -1
	)

	outer.add_child(scroll)
	dlg.add_child(outer)

	dlg.confirmed.connect(func():
		var picked: Array = []
		for c in checks:
			if c.button_pressed:
				picked.append(c.get_meta("payload"))
		on_confirm.call(picked)
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	get_tree().root.add_child(dlg)
	SacredTheme.attach_popup_brackets_to_dialog(dlg)
	dlg.popup_centered()

# options: Array of [label, payload, is_enabled, color]
# 단일 선택 (라디오 버튼). 활성화된 항목만 선택 가능.
func _make_radio_dialog(title: String, options: Array, confirm_text: String, on_confirm: Callable) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = title
	dlg.get_ok_button().text = confirm_text
	dlg.add_cancel_button("닫기")
	dlg.min_size = Vector2i(900, 560)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(860, 480)
	var vbox := VBoxContainer.new()
	scroll.add_child(vbox)

	var group := ButtonGroup.new()
	var btns: Array = []

	for opt in options:
		var cb := CheckBox.new()
		cb.text = opt[0]
		cb.button_group = group
		cb.set_meta("payload", opt[1])
		var enabled: bool = opt[2] if opt.size() >= 3 else true
		cb.disabled = not enabled
		if opt.size() >= 4:
			cb.add_theme_color_override("font_color", opt[3])
		vbox.add_child(cb)
		btns.append(cb)

	dlg.add_child(scroll)

	dlg.confirmed.connect(func():
		var pressed_btn = group.get_pressed_button()
		if pressed_btn != null:
			on_confirm.call(pressed_btn.get_meta("payload"))
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	get_tree().root.add_child(dlg)
	SacredTheme.attach_popup_brackets_to_dialog(dlg)
	dlg.popup_centered()

# ── 카드 유틸 ────────────────────────────────────────

func _rarity_color(r: int) -> Color:
	match r:
		CardResource.Rarity.COMMON:    return Color(1.0, 1.0, 1.0)
		CardResource.Rarity.UNCOMMON:  return Color(0.3, 0.6, 1.0)
		CardResource.Rarity.RARE:      return Color(0.7, 0.3, 1.0)
		CardResource.Rarity.LEGENDARY: return Color(1.0, 0.6, 0.1)
		CardResource.Rarity.DIVINE:    return Color(1.0, 0.2, 0.2)
		_: return Color(1.0, 1.0, 1.0)

const _CommonCardsScript = preload("res://resources/cards/cards_common.gd")

func _collect_party_card_pools() -> Array:
	var results: Array = []
	for hero in TeamManager.heroes:
		var path := "res://resources/cards/cards_%s.gd" % hero.hero_id
		if not ResourceLoader.exists(path):
			continue
		var script = load(path)
		if script == null or not script.has_method("pool"):
			continue
		for card in script.pool():
			var fx := _effect_summary(card)
			var label := "[%s] %s  C%d  |  %s" % [hero.hero_id, tr(card.card_name), card.cost, fx]
			results.append([label, card, _rarity_color(card.rarity)])
		# universal 카드 (counter) — 영웅별 owner_id 로 추가 (preload 된 const 통해 static 호출)
		var ccard: Resource = _CommonCardsScript.counter(hero.hero_id)
		if ccard != null:
			var cfx := _effect_summary(ccard)
			var clabel := "[%s] %s  C%d  |  %s" % [hero.hero_id, tr(ccard.card_name), ccard.cost, cfx]
			results.append([clabel, ccard, _rarity_color(ccard.rarity)])
	return _sort_card_opts(results)

func _sort_card_opts(opts: Array) -> Array:
	opts.sort_custom(func(a, b):
		var a_owner: String = a[1].owner_id if a[1] != null else ""
		var b_owner: String = b[1].owner_id if b[1] != null else ""
		if a_owner != b_owner:
			return a_owner < b_owner
		return a[1].rarity < b[1].rarity
	)
	return opts

func _effect_summary(card: Resource) -> String:
	var parts: Array = []
	for eff in card.effects:
		parts.append(eff.display_text())
	return " / ".join(parts)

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
	_label_rects_active = not _label_rects_active
	if _label_rect_layer:
		_label_rect_layer.queue_free()
		_label_rect_layer = null
	if not _label_rects_active:
		return
	_label_rect_layer = CanvasLayer.new()
	_label_rect_layer.layer = 99
	add_child(_label_rect_layer)
	_collect_label_rects(get_tree().root, _label_rect_layer)

func _toggle_button_rects() -> void:
	_button_rects_active = not _button_rects_active
	if _button_rect_layer:
		_button_rect_layer.queue_free()
		_button_rect_layer = null
	if not _button_rects_active:
		return
	_button_rect_layer = CanvasLayer.new()
	_button_rect_layer.layer = 99
	add_child(_button_rect_layer)
	_collect_button_rects(get_tree().root, _button_rect_layer)

func _collect_button_rects(node: Node, layer: CanvasLayer) -> void:
	if node == self:
		return
	if node is BaseButton:
		var rect: Rect2 = (node as BaseButton).get_global_rect()
		var p := rect.position
		var s := rect.size
		var fill := ColorRect.new()
		fill.position = p
		fill.size = s
		fill.color = Color(0.2, 0.8, 1.0, 0.06)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(fill)
		var border := Line2D.new()
		border.add_point(p)
		border.add_point(p + Vector2(s.x, 0.0))
		border.add_point(p + s)
		border.add_point(p + Vector2(0.0, s.y))
		border.add_point(p)
		border.width = 1.0
		border.default_color = Color(0.2, 0.8, 1.0, 0.9)
		layer.add_child(border)
		var info := Label.new()
		info.text = "(%.0f, %.0f)  %.0f×%.0f" % [p.x, p.y, s.x, s.y]
		info.position = Vector2(p.x, p.y - 14.0)
		info.add_theme_font_size_override("font_size", 10)
		info.add_theme_color_override("font_color", Color(0.2, 0.8, 1.0))
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(info)
	for child in node.get_children():
		_collect_button_rects(child, layer)

func _collect_label_rects(node: Node, layer: CanvasLayer) -> void:
	if node == self:
		return
	if node is Label:
		var rect: Rect2 = (node as Label).get_global_rect()
		var fill := ColorRect.new()
		fill.position = rect.position
		fill.size = rect.size
		fill.color = Color(1.0, 1.0, 0.0, 0.06)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(fill)
		var border := Line2D.new()
		var p := rect.position
		var s := rect.size
		border.add_point(p)
		border.add_point(p + Vector2(s.x, 0.0))
		border.add_point(p + s)
		border.add_point(p + Vector2(0.0, s.y))
		border.add_point(p)
		border.width = 1.0
		border.default_color = Color(1.0, 1.0, 0.0, 0.9)
		layer.add_child(border)
		var info := Label.new()
		var fs: int = (node as Label).get_theme_font_size("font_size")
		info.text = "(%.0f, %.0f)  %.0f×%.0f  fs=%d" % [p.x, p.y, s.x, s.y, fs]
		info.position = Vector2(p.x, p.y - 14.0)
		info.add_theme_font_size_override("font_size", 10)
		info.add_theme_color_override("font_color", Color(1.0, 1.0, 0.0))
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(info)
	for child in node.get_children():
		_collect_label_rects(child, layer)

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
	_profiler_active = not _profiler_active
	if _profiler_active:
		_spike_buffer.clear()
		_warmup_left = _WARMUP_FRAMES
		_last_spike_msec = 0
		_open_log_file()
		set_process(true)
	else:
		set_process(false)
		_spike_buffer.clear()
		_close_log_file()
	if _profiler_indicator:
		_profiler_indicator.visible = _profiler_active
	print("[Profiler] ", "ON" if _profiler_active else "OFF")

func _process(delta: float) -> void:
	if not _profiler_active:
		return
	var sample := _collect_frame_sample(delta)
	_spike_buffer.append(sample)
	if _spike_buffer.size() > _SPIKE_BUFFER_FRAMES:
		_spike_buffer.pop_front()

	if _warmup_left > 0:
		_warmup_left -= 1
		return

	var avg_ms := _recent_avg_dt_ms()
	if _is_spike(sample, avg_ms):
		_write_spike_line(sample, avg_ms)

func _collect_frame_sample(delta: float) -> Dictionary:
	return {
		"t": Time.get_ticks_msec(),
		"dt_ms": delta * 1000.0,
		"fps": Engine.get_frames_per_second(),
		"proc_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"draw": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"mem_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	}

func _is_spike(sample: Dictionary, recent_avg_ms: float) -> bool:
	var dt: float = sample["dt_ms"]
	if dt >= _SPIKE_THRESHOLD_MS:
		return true
	if recent_avg_ms > 0.0 and dt >= recent_avg_ms * _SPIKE_RATIO:
		return true
	return false

func _recent_avg_dt_ms() -> float:
	if _spike_buffer.is_empty():
		return 0.0
	var total := 0.0
	for s in _spike_buffer:
		total += s["dt_ms"]
	return total / float(_spike_buffer.size())

func _open_log_file() -> void:
	var real_path := ProjectSettings.globalize_path(_LOG_PATH)
	DirAccess.make_dir_recursive_absolute(real_path.get_base_dir())
	if FileAccess.file_exists(real_path):
		_log_file = FileAccess.open(real_path, FileAccess.READ_WRITE)
		if _log_file:
			_log_file.seek_end(0)
	else:
		_log_file = FileAccess.open(real_path, FileAccess.WRITE)
	if _log_file == null:
		push_error("[Profiler] 로그 파일 열기 실패: " + real_path)
		return
	var dt := Time.get_datetime_dict_from_system()
	_log_file.store_line("")
	_log_file.store_line("=== ON  %04d-%02d-%02d %02d:%02d:%02d  임계=%.0fms  평균비율=%.1fx ===" % [
		dt["year"], dt["month"], dt["day"],
		dt["hour"], dt["minute"], dt["second"],
		_SPIKE_THRESHOLD_MS, _SPIKE_RATIO
	])
	_log_file.flush()

func _close_log_file() -> void:
	if _log_file == null:
		return
	_log_file.store_line("=== OFF ===")
	_log_file.close()
	_log_file = null

func _write_spike_line(sample: Dictionary, avg_ms: float) -> void:
	if _log_file == null:
		return
	var now_msec: int = sample["t"]
	if _last_spike_msec > 0 and (now_msec - _last_spike_msec) > 2000:
		_log_file.store_line("")
	_last_spike_msec = now_msec

	var scene_name := ""
	if get_tree().current_scene:
		scene_name = get_tree().current_scene.scene_file_path.get_file().get_basename()

	var dt_val: float = sample["dt_ms"]
	var ratio_str := "x%.1favg" % (dt_val / avg_ms) if avg_ms > 0.0 else ""

	var ts := Time.get_datetime_dict_from_system()
	_log_file.store_line("[%02d:%02d:%02d | %dms | %s]  dt=%.1f  fps=%d  proc=%.2f  draw=%d  nodes=%d  mem=%.1f  %s" % [
		ts["hour"], ts["minute"], ts["second"],
		now_msec, scene_name,
		dt_val, sample["fps"], sample["proc_ms"],
		sample["draw"], sample["nodes"], sample["mem_mb"],
		ratio_str
	])
	_log_file.flush()
