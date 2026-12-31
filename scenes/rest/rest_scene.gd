# scenes/rest/rest_scene.gd
extends Node2D

const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const StoryFrame := preload("res://scenes/components/story_frame.gd")
const ChoiceCard := preload("res://scenes/components/choice_card.gd")
const CardChoiceOverlay := preload("res://scenes/components/card_choice_overlay.gd")

# 쓰러진 동료를 살릴 때 돌아오는 체력(최대 체력 대비). 회복·강화 대신 고르는 선택지라
# 그 휴식처에서는 회복할 수 없다 — 동료를 잃은 대가는 남는다.
# 30%는 1막 보스 짝 재생에서 1/30승이라 50%(7/30승)로 올렸다(2026-12-20 사용자 결정).
const REVIVE_HP_RATIO := 0.5

var _frame: StoryFrame = null
var _upgrade_overlay: CardChoiceOverlay = null


func _ready() -> void:
	_build_ui()
	_frame.play_open()
	AudioManager.play_bgm_dynamic("rest", "")


func _build_ui() -> void:
	PixelBackdrop.build(self)
	_frame = StoryFrame.new()
	add_child(_frame)

	# 영어에서는 제목도 'Rest'라 "— Rest · Rest —"가 되므로 장식 영어 하나만 쓴다(2026-12-21).
	var title := tr("ui.rest.title")
	var plate := "— Rest —" if title == "Rest" else "— Rest · " + title + " —"
	_build_party_hp(_frame.add_illustration(_make_picture(), plate, title, true))

	var row := _frame.add_choice_row()
	for choice: Dictionary in _rest_choices(_get_tm()):
		_build_choice_card(row, choice)


# 휴식 씬 일러스트 — 현재 act 신화별 분기. 폴백: rest_generic.png(모닥불 일반)
func _make_picture() -> TextureRect:
	var myth: String = ""
	var act: int = GameManager.current_act
	if act > 0 and act <= GameManager.act_mythologies.size():
		myth = GameManager.act_mythologies[act - 1]
	var path: String = "res://assets/art/scenes/rest_%s.png" % myth
	if not ResourceLoader.exists(path):
		path = "res://assets/art/scenes/rest_generic.png"
	var picture := TextureRect.new()
	PixelBackdrop.picture(picture, path)
	return picture


# 영웅 HP 현황
func _build_party_hp(narr: VBoxContainer) -> void:
	var tm := _get_tm()
	if tm == null or tm.heroes.is_empty():
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 48)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	narr.add_child(row)

	for hero: Resource in tm.heroes:
		var cur_hp: int = tm.get_current_hp(hero.hero_id)
		var low: bool = float(cur_hp) / float(hero.max_hp) <= 0.3
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		row.add_child(column)
		_add_hp_label(column, tr(hero.hero_name), 16, SacredPalette.BRASS_300)
		_add_hp_label(
			column,
			"%d / %d" % [cur_hp, hero.max_hp],
			22,
			SacredPalette.BLOOD_300 if low else SacredPalette.BONE_200
		)


func _add_hp_label(column: VBoxContainer, text: String, font_px: int, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_px)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(lbl)


# 휴식처 선택지: 회복, 카드 강화, 혼자면 동료 맞이하기, 쓰러진 영웅마다 살리기 하나, 떠나기.
# 쓰러진 영웅은 파티 인원보다 적어(전원 쓰러지면 런이 끝난다) 많아야 다섯 장이다.
func _rest_choices(tm: Object) -> Array:
	var can_upgrade := not DeckManager.get_first_hero_upgradeable_cards().is_empty()

	var choices: Array = [
		{
			"label": tr("ui.rest.btn_heal"),
			"tags": [{"text": "+30% HP", "color": SacredPalette.BRASS_300}],
			"disabled": false,
			"leave": false,
			"close_anim": true,
			"action": _on_heal_pressed,
		},
		{
			"label": tr("ui.rest.btn_upgrade"),
			# 태그는 회복의 "+30% HP"처럼 얻는 것을 보여 준다. 전에는 제목과 같은 말을 되풀이했다(2026-12-21).
			"tags": [{
				"text": tr("ui.rest.upgrade_tag"),
				"color": SacredPalette.BRASS_300 if can_upgrade else SacredPalette.BONE_400,
			}],
			"disabled": not can_upgrade,
			"leave": false,
			"close_anim": false,
			"action": _show_upgrade_panel,
		},
	]
	if GameManager.can_recruit_at_rest():
		choices.append({
			"label": tr("ui.rest.btn_recruit"),
			"tags": [{"text": tr("ui.rest.recruit_tag"), "color": SacredPalette.BRASS_300}],
			"disabled": false,
			"leave": false,
			"close_anim": true,
			"action": GameManager.recruit_at_rest,
		})
	for hero in _fallen_heroes(tm):
		choices.append({
			"label": tr("ui.rest.btn_revive_format") % tr(hero.hero_name),
			"tags": [{
				"text": "%d%% HP" % roundi(REVIVE_HP_RATIO * 100.0),
				"color": SacredPalette.BRASS_300,
			}],
			"disabled": false,
			"leave": false,
			"close_anim": true,
			"action": _on_revive_pressed.bind(String(hero.hero_id)),
		})
	choices.append({
		"label": tr("ui.rest.btn_leave"),
		"tags": [],
		"disabled": false,
		"leave": true,
		"close_anim": true,
		"action": _on_leave_pressed,
	})
	for i in choices.size():
		choices[i]["roman"] = ChoiceCard.roman(i)
	return choices


static func _fallen_heroes(tm: Object) -> Array:
	var fallen: Array = []
	if tm == null:
		return fallen
	for hero in tm.heroes:
		if not tm.is_alive(hero.hero_id):
			fallen.append(hero)
	return fallen


func _build_choice_card(row: HBoxContainer, choice: Dictionary) -> void:
	var card := ChoiceCard.new(choice["leave"])
	if choice["disabled"]:
		card.modulate.a = 0.45
	row.add_child(card)
	card.build(choice["roman"], choice["label"], choice["tags"])
	if choice["disabled"]:
		return

	var btn := card.add_button()
	card.light_on_hover(btn)
	btn.pressed.connect(func() -> void:
		if choice["close_anim"]:
			_frame.play_close(choice["action"])
		else:
			choice["action"].call()
	)


func _get_tm() -> Object:
	if Engine.has_singleton("TeamManager"):
		return Engine.get_singleton("TeamManager")
	var ml := Engine.get_main_loop()
	if ml and ml.root:
		return ml.root.get_node_or_null("TeamManager")
	return null


func _on_heal_pressed() -> void:
	var tm := _get_tm()
	if tm:
		for hero in tm.heroes:
			tm.heal(hero.hero_id, int(hero.max_hp * 0.3))
	GameManager.complete_rest()


func _on_revive_pressed(hero_id: String) -> void:
	_revive_hero(_get_tm(), hero_id)
	GameManager.complete_rest()


# 쓰러진 영웅을 최대 체력의 REVIVE_HP_RATIO로 일으킨다. 살아 있거나 없는 영웅이면 그대로 두고 false.
# 카드·유물은 쓸 때마다 생존 여부를 보므로 따로 되돌릴 것이 없다.
static func _revive_hero(tm: Object, hero_id: String) -> bool:
	if tm == null or not tm.has_hero(hero_id) or tm.is_alive(hero_id):
		return false
	tm.revive(hero_id, maxi(1, int(tm.get_hero(hero_id).max_hp * REVIVE_HP_RATIO)))
	return true


func _on_leave_pressed() -> void:
	GameManager.complete_rest()


func _show_upgrade_panel() -> void:
	if _upgrade_overlay:
		_hide_upgrade_panel()
		return
	var upgradeable := DeckManager.get_upgradeable_cards()
	if upgradeable.is_empty():
		return
	_upgrade_overlay = CardChoiceOverlay.new()
	add_child(_upgrade_overlay)
	_upgrade_overlay.closing.connect(func() -> void: _upgrade_overlay = null)
	_upgrade_overlay.confirmed.connect(_on_confirm_upgrade)
	_upgrade_overlay.open(upgradeable, {
		"title_text": tr("ui.rest.upgrade_prompt"),
		"confirm_text": tr("ui.shop.btn_confirm_upgrade"),
	})


func _hide_upgrade_panel() -> void:
	if _upgrade_overlay:
		_upgrade_overlay.close()


func _on_confirm_upgrade(card: Resource) -> void:
	GameManager.upgrade_card(card)
	GameManager.complete_rest()
