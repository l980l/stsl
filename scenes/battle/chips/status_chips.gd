# scenes/battle/chips/status_chips.gd
# 상태이상·카드 카운터·몬스터 장치·지속 효과(파워)를 아이콘 칩으로 만들고, 그 툴팁을 쓴다.
extends RefCounted

const IntentRes := preload("res://resources/intent_resource.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const BattleText := preload("res://scenes/battle/chips/battle_text.gd")
const IconDisc := preload("res://scenes/battle/chips/icon_disc.gd")
const HudLabel := preload("res://scenes/battle/chips/hud_label.gd")
# 아이콘이 없는 상태를 대신하는 글자
const _EMOJI := {
	"poison_dmg": "☠", "weak": "↓", "vulnerable": "⚡",
	"morale": "★", "charm": "♥", "strength": "↑",
	"taunt": "►", "counter_block": "🛡", "charm_resistance": "💜",
	"invuln": "🛡", "counter_pool": "🔄", "marked_by": "🎯",
	"death_rattle": "💀", "sacrifice_bank": "🩸", "thorns": "🌵",
	"sig_greek": "⚔", "sig_norse": "🌪", "sig_egyptian": "👁",
	"sig_buddhist": "☸", "sig_daoist": "☯", "sig_japanese": "🌸",
}
# 내부 시그니처/메커니즘 추적 키 — 의도/상태 UI에 노출 안 함
const _INTERNAL_KEYS := [
	"poison_dur", "counter_ratio", "damage_taken",
	"greek_hubris_pending", "norse_ragnarok_fired",
	"daoist_stance", "japanese_turn_count",
	"charge_remaining", "_charge_block_advance",
	"taunt_source",  # 도발 시전자 추적용 — UI 표시 X (tooltip 에서만 사용)
	"duel_lock_owner",  # 결투 시전자 — 결투 툴팁에서만 표시
	# 신규 적 메커니즘 internal — 별도 UI 표시 (현재 mode/affinity/weakness 는 약점/intent 라벨)
	"current_mode_index", "current_mode", "current_affinity", "current_weakness",
	"exiled", "next_attack_first_hit_bonus",  # 예약 효과는 카드 설명에서 확인
]
# 효과가 같은 파워는 같은 아이콘과 이름을 쓴다.
const _POWER_LOOKS := {
	"power.limited_team_heal": "power.heal_team_per_turn",
	"power.on_kill_energy_once": "power.on_kill_energy",
}
const _AMBER := Color(1.0, 0.75, 0.3)
const _GOLD := Color(1.0, 0.85, 0.3)
const _POWER_COLOR := Color(0.75, 0.45, 1.0)


func fill_hero_row(box: HBoxContainer, hero_id: String) -> void:
	_clear(box)
	var status: Dictionary = BattleManager.get_hero_status(hero_id)
	# T3-MARK: marked_by Array — 비어있지 않으면 마커 아이콘 별도 표시
	_add_marked_by(box, status)
	for readout: Dictionary in BattleManager.mech_hero_readouts(hero_id):
		box.add_child(make_readout(readout))
	_add_statuses(box, status)


## 적의 상태 줄을 다시 그리고, 장치가 원하는 회색 정도(0~1)를 돌려준다.
func fill_enemy_row(box: HBoxContainer, index: int) -> float:
	_clear(box)
	# 카드 카운터를 먼저 표시 (발동 순서 고정)
	var counter: Dictionary = BattleManager.get_enemy_counter(index)
	if not counter.is_empty():
		box.add_child(_make_counter(counter))
	var gray := 0.0
	for readout: Dictionary in BattleManager.mech_enemy_readouts(index):
		box.add_child(make_readout(readout))
		gray = maxf(gray, float(readout.get("gray", 0.0)))
	var status: Dictionary = BattleManager.get_enemy_status(index)
	# dynamic_resistance — current_weakness 가 설정된 적은 이번 턴 통하는 약점 속성 표시
	var weakness: String = status.get("current_weakness", "")
	if weakness != "":
		box.add_child(_make_weakness(weakness))
	# DEATH-RATTLE: 사망 시 1회 발동 (사망하면 enemy 자체가 dim 처리됨)
	var enemy: Resource = BattleManager.get_enemy(index)
	if (
			enemy != null
			and BattleManager.is_enemy_alive(index)
			and enemy.get("death_trigger") != null
	):
		var rattle := make("death_rattle", 1, {})
		SacredTheme.attach_tooltip(rattle, _death_rattle_tooltip(enemy.death_trigger))
		box.add_child(rattle)
	# 신화 시그니처 배지는 상태이상 줄에 없다 — 적 칸 오른쪽 위 문양이 상시 표시한다
	_add_marked_by(box, status)
	_add_statuses(box, status)
	return gray


## 상태이상 한 칸. 아이콘이 없으면 글자로 대신한다.
func make(key: String, val: int, status: Dictionary) -> Control:
	var tex: Texture2D = IconUtils.get_status_icon(key)
	var tooltip := _tooltip(key, val, status)
	if tex == null:
		var fallback := Label.new()
		fallback.text = _EMOJI.get(key, key) + _amount(key, val, status)
		_style_amount(fallback, SacredPalette.BONE_100)
		SacredTheme.attach_tooltip(fallback, tooltip)
		fallback.custom_minimum_size = Vector2(0, 18)
		fallback.mouse_filter = Control.MOUSE_FILTER_STOP
		return fallback
	var hbox := _make_chip(tooltip)
	hbox.add_child(_make_icon(tex, 20.0))
	# counter_pending — 중첩 X binary status. 수치 표시 안 함.
	if key != "counter_pending":
		var lbl := Label.new()
		lbl.text = _amount(key, val, status)
		# 하늘·달처럼 밝은 배경 위에서도 읽히게 체력 숫자와 같은 밝은 글자 + 어두운 외곽선
		_style_amount(lbl, SacredPalette.BONE_100)
		hbox.add_child(lbl)
		BattleDots.attach_text(lbl)
	return hbox


## 장치 표시 한 칸 — 카드 카운터 칩과 같은 모양 (아이콘 20px + 짧은 글자 + 툴팁).
## 형식: resources/enemies/mechanics/README.md
func make_readout(readout: Dictionary) -> Control:
	var color: Color = readout.get("color", SacredPalette.BONE_100)
	var tip_key: String = readout.get("tip_key", "")
	var hbox := _make_chip(
			BattleText.trf(tip_key, readout.get("tip_args", [])) if tip_key != "" else "")
	hbox.set_meta("mech_readout", true)
	var tex := IconDisc.texture_of(readout.get("icon", ""))
	if tex != null:
		var icon := _make_icon(tex, 20.0)
		icon.modulate = Color.WHITE if IconUtils.is_pixel_icon(tex) else color
		hbox.add_child(icon)
	var text := str(readout.get("text", ""))
	if text != "":
		var lbl := Label.new()
		lbl.text = text
		_style_amount(lbl, color)
		if PixelSprite.enabled:
			lbl.custom_minimum_size.x = _dot_text_width(text)
		hbox.add_child(lbl)
		BattleDots.attach_text(lbl)
	return hbox


func make_power(
		base_key: String, v: int, owner_id: String = "", params: Dictionary = {}) -> Control:
	var look: String = _POWER_LOOKS.get(base_key, base_key)
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	hbox.custom_minimum_size = Vector2(0, 24)
	hbox.mouse_filter = Control.MOUSE_FILTER_STOP
	# tooltip — 시전자(영웅) 이름. 옆 라벨이 이미 효과 설명이라 desc 중복은 제거.
	# __global__ 같은 비-영웅 owner 는 부착 안 함.
	var has_owner: bool = owner_id != "" and TeamManager.has_hero(owner_id)
	if has_owner:
		SacredTheme.attach_tooltip(hbox, BattleText.hero_name(owner_id))
	var tex: Texture2D = IconUtils.get_power_icon(look)
	if tex != null:
		var icon := _make_icon(tex, 22.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hbox.add_child(icon)
	var lbl := Label.new()
	lbl.text = _power_text(base_key, tr(look + ".label"), v, params)
	# 예약된 보너스는 누가 받는지 보여야 한다 (같은 줄이 영웅마다 생긴다).
	if base_key.begins_with("power.queued_") and has_owner:
		lbl.text = "%s: %s" % [BattleText.hero_name(owner_id), lbl.text]
	if params.has("upgrade_tick_period"):
		var period: int = int(params.upgrade_tick_period)
		var ticks: int = int(params.get("_upgrade_tick_count", 0)) % period
		lbl.text += " [%d/%d +%d]" % [ticks, period, int(params.get("upgrade_tick_bonus", 0))]
	lbl.theme_type_variation = "EyebrowLabel"
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.modulate = _POWER_COLOR
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(lbl)
	lbl.set_meta("dot_color", Color.WHITE)
	BattleDots.attach_text(lbl, true)
	return hbox


func counter_tooltip(info: Dictionary) -> String:
	var tip_key: String = info.get("tooltip_key", "")
	if tip_key != "":
		var localized: String = tr(tip_key)
		if localized != tip_key:
			return localized
	# tooltip_key 없는 경우 동적 생성 (fallback)
	var card_name := "?"
	match info.get("card_type", -1):
		CardResource.CardType.ATTACK:
			card_name = tr("card_type.attack.name")
		CardResource.CardType.SKILL:
			card_name = tr("card_type.skill.name")
		CardResource.CardType.POWER:
			card_name = tr("card_type.power.name")
	return BattleText.trf("battle.counter.tooltip.format",
			[card_name, info.get("threshold", 0), _counter_effect(info.get("intent"))])


func _clear(box: HBoxContainer) -> void:
	for child in box.get_children():
		child.queue_free()


func _add_marked_by(box: HBoxContainer, status: Dictionary) -> void:
	var marked_by: Array = status.get("marked_by", [])
	if marked_by.size() > 0:
		box.add_child(make("marked_by", marked_by.size(), status))


func _add_statuses(box: HBoxContainer, status: Dictionary) -> void:
	for key: String in status:
		if key in _INTERNAL_KEYS or key == "marked_by" or _is_mech_status(key):
			continue
		var val := 0
		if key in ["speed_bonus", "speed_penalty"] and typeof(status[key]) == TYPE_ARRAY:
			for speed: Dictionary in status[key]:  # {value, dur} 들의 합
				val += int(speed.get("value", 0))
		elif typeof(status[key]) == TYPE_INT:
			val = status[key]
		if val > 0:
			box.add_child(make(key, val, status))


# 장치가 상태 Dictionary 에 둔 내부 값(mech_…)은 아이콘으로 그리지 않는다.
# 약점(weakness_…)은 hero_weakness 장치가 있으면 그 장치의 표시 칩이 대신 그린다.
func _is_mech_status(key: String) -> bool:
	return (
			key.begins_with("mech_")
			or (key.begins_with("weakness_") and BattleManager.mech_has_global("hero_weakness"))
	)


func _make_chip(tooltip: String) -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 1)
	hbox.custom_minimum_size = Vector2(0, 20)
	hbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.mouse_filter = Control.MOUSE_FILTER_STOP
	if tooltip != "":
		SacredTheme.attach_tooltip(hbox, tooltip)
	return hbox


func _make_icon(tex: Texture2D, sz: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = tex
	IconUtils.fit_icon(icon, sz)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _style_amount(lbl: Label, color: Color) -> void:
	lbl.theme_type_variation = "EyebrowLabel"
	HudLabel.outline(lbl, color)
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE


# 도트 글자는 테마 글꼴보다 넓다. 그려지는 너비만큼 자리를 잡아야 다음 칩에 가려지지 않는다.
# 배율 1 에서 첫 칸(20px)으로 그린다. 카메라가 확대하면 배율로 나눈 너비가 이보다 좁다.
func _dot_text_width(text: String) -> float:
	var px: int = BattleDots.TIERS[0]
	var locale := TranslationServer.get_locale()
	var font: Font = BattleDots.PixelUi.font(px, locale)
	var font_size: int = BattleDots.PixelUi.snap_size(px, locale)
	return ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)


func _amount(key: String, val: int, status: Dictionary) -> String:
	match key:
		"poison_dmg":
			return "%d/%d" % [val, status.get("poison_dur", 0)]
		"charm":
			# 조종 덱: 반함까지 남은 양이 보이도록 현재 매혹/임계치
			var resistance := int(status.get("charm_resistance", 0))
			return "%d/%d" % [val, BattleManager.charm_threshold_for_resistance(resistance)]
	return "%d" % val


func _tooltip(key: String, val: int, status: Dictionary) -> String:
	match key:
		"speed_bonus", "speed_penalty":
			if typeof(status.get(key, null)) == TYPE_ARRAY:
				return _speed_tooltip(key, val, status[key])
		"taunt":
			return _taunt_tooltip(status.get("taunt_source", null))
		"charm_resistance":  # 저항값과 함께 동적으로 계산된 매혹 임계값
			var threshold: int = BattleManager.charm_threshold_for_resistance(val)
			return tr("status.charm_resistance.desc") % [val, threshold]
		"poison_dmg":  # 피해량 + 남은 지속 턴 수
			return tr("status.poison_dmg.desc") % [val, status.get("poison_dur", 0)]
		"duel_lock":
			var duelist := BattleText.hero_name(status.get("duel_lock_owner", ""))
			return tr("status.duel_lock.desc") % [duelist, val]
		"marked_by":
			var marked_by: Array = status.get("marked_by", [])
			if marked_by.size() > 0:
				# 적 status 는 hero_id 들 → 모든 영웅 공격이 그 적에 치명타 +30%
				# 영웅 status 는 enemy_index 들 → 적 공격이 그 영웅에 치명타 +30%
				var on_enemy: bool = typeof(marked_by[0]) == TYPE_STRING
				return tr("status.marked_by.desc.on_%s" % ("enemy" if on_enemy else "hero"))
	# placeholder 가 1개 (단일 val) 인 status 만 여기서 채운다.
	var raw: String = tr("status.%s.desc" % key)
	if raw.count("%d") + raw.count("%s") + raw.count("%f") == 1:
		return raw % val
	return raw.replace("%%", "%")


# speed_bonus / speed_penalty — 각 instance 별 "+N/M턴" 목록
func _speed_tooltip(key: String, val: int, instances: Array) -> String:
	var lines: Array[String] = [BattleText.trf("status.%s.desc" % key, val)]
	var sign_str := "+" if key == "speed_bonus" else "-"
	for speed: Dictionary in instances:
		var value: int = int(speed.get("value", 0))
		if speed.get("dur", 0) == -1:
			lines.append(tr("effect.v3.permanent_speed").replace("{amount}", str(value)))
		else:
			lines.append(tr("status.speed_instance_format")
					% [sign_str, value, int(speed.get("dur", 0))])
	return "\n  ".join(lines)


# taunt — "X 의 도발 — 시전자만 공격 가능". 영웅에게 걸린 도발은 적 번호, 적에게 걸린 도발은 영웅 id 를 갖는다.
func _taunt_tooltip(source: Variant) -> String:
	var source_name := ""
	if typeof(source) == TYPE_STRING and source != "":
		source_name = BattleText.hero_name(source)
	elif typeof(source) == TYPE_INT and source >= 0:
		source_name = BattleText.enemy_name(source)
	if source_name == "":
		return tr("status.taunt.desc")
	return tr("status.taunt.desc.locked") % source_name


# 동적 툴팁: death_trigger IntentResource 효과 설명
func _death_rattle_tooltip(trigger: Resource) -> String:
	var prefix: String = tr("status.death_rattle.prefix")
	var hits_all: bool = trigger.target == IntentRes.TargetType.ALL
	var target := tr("battle.target.all_hero") if hits_all else tr("battle.target.hero")
	var status_name: String = tr("status.%s.name" % trigger.status_type)
	match trigger.action_type:
		IntentRes.ActionType.DEBUFF:
			return "%s %s %s +%d" % [prefix, target, status_name, trigger.value]
		IntentRes.ActionType.ATTACK:
			return "%s %s %d %s" % [prefix, target, trigger.value, tr("battle.damage")]
		IntentRes.ActionType.BUFF_ALLY:
			return "%s %s %s +%d" % [prefix, tr("battle.target.ally"), status_name, trigger.value]
		_:
			return tr("status.death_rattle.desc")


func _make_counter(info: Dictionary) -> Control:
	var hbox := HBoxContainer.new()
	hbox.custom_minimum_size = Vector2(0, 18)
	hbox.mouse_filter = Control.MOUSE_FILTER_STOP
	SacredTheme.attach_tooltip(hbox, counter_tooltip(info))
	var tex: Texture2D = IconUtils.get_counter_icon()
	if tex != null:
		var icon := _make_icon(tex, 20.0)
		icon.modulate = Color.WHITE if IconUtils.is_pixel_icon(tex) else _AMBER
		hbox.add_child(icon)
	var lbl := _make_plain_label(
			BattleText.trf("battle.counter.label", [info["count"], info["threshold"]]), _AMBER)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(lbl)
	return hbox


func _make_weakness(element: String) -> Control:
	var lbl := _make_plain_label(
			BattleText.trf("battle.weakness.label", [BattleText.element_name(element)]), _GOLD)
	lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	SacredTheme.attach_tooltip(lbl, tr("battle.weakness.tooltip"))
	return lbl


func _make_plain_label(text: String, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.modulate = color
	return lbl


func _counter_effect(intent: Resource) -> String:
	if intent == null:
		return "?"
	var target := tr("battle.target.ally")
	match int(intent.target):
		IntentRes.TargetType.ALL:
			target = tr("battle.target.all_ally")
		IntentRes.TargetType.LOWEST_HP:
			target = tr("battle.target.lowest_hp_ally")
		IntentRes.TargetType.RANDOM:
			target = tr("battle.target.random_ally")
	var status_name: String = tr("status.%s.name" % intent.status_type)
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			return BattleText.trf("battle.counter.effect.attack", [target, intent.value])
		IntentRes.ActionType.DEBUFF:
			return BattleText.trf(
					"battle.counter.effect.debuff", [target, status_name, intent.value])
		IntentRes.ActionType.BUFF:
			return BattleText.trf("battle.counter.effect.buff", [status_name, intent.value])
	return "?"


func _power_text(base_key: String, label_fmt: String, v: int, params: Dictionary) -> String:
	if not label_fmt.contains("%"):
		return label_fmt
	if base_key == "power.every_nth_attack_bonus":
		return label_fmt % [params.get("bonus_value", 3), v]
	return label_fmt % v
