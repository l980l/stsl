# scenes/battle/chips/intent_chips.gd
# 적의 다음 행동을 글·숫자·색·아이콘 칩으로 바꾼다. 값은 모두 BattleManager 가 정한다.
extends RefCounted

const IntentRes := preload("res://resources/intent_resource.gd")
const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const BattleText := preload("res://scenes/battle/chips/battle_text.gd")
const IconDisc := preload("res://scenes/battle/chips/icon_disc.gd")
const _COLORS := {
	IntentRes.ActionType.ATTACK: Color(1.0, 0.35, 0.35),  # 빨강
	IntentRes.ActionType.BUFF: Color(0.4, 0.85, 1.0),  # 파랑
	IntentRes.ActionType.DEBUFF: Color(0.75, 0.4, 1.0),  # 보라
	IntentRes.ActionType.PREPARE: Color(0.75, 0.75, 0.75),  # 회색
	IntentRes.ActionType.CHARGE_UP: Color(1.0, 0.65, 0.2),  # 주황 — 곧 큰 일
	IntentRes.ActionType.WARD: Color(0.4, 1.0, 0.8),  # 청록
	IntentRes.ActionType.HEAL_ALLY: Color(0.42, 0.85, 0.46),  # 초록 — 회복
	IntentRes.ActionType.BUFF_ALLY: Color(0.55, 0.9, 0.8),  # 민트 — 동료 강화
	IntentRes.ActionType.COUNTER_PREPARE: Color(1.0, 0.84, 0.3),  # 황색 — 반격
	IntentRes.ActionType.MARK_TARGET: Color(1.0, 0.55, 0.35),  # 주홍 — 표적
	IntentRes.ActionType.SACRIFICE: Color(0.85, 0.3, 0.4),  # 진홍 — 피
	IntentRes.ActionType.SUMMON: Color(0.72, 0.78, 0.42),  # 올리브 — 소환
	IntentRes.ActionType.MIMIC: Color(0.85, 0.5, 0.9),  # 자홍 — 모방
	IntentRes.ActionType.SPECIAL: Color(0.9, 0.85, 0.62),  # 옅은 금 — 특수
}
const _DEFAULT_COLOR := Color(1.0, 0.8, 0.2)  # 금색
# 자버프/디버프는 상태이상 종류별로 어울리는 색 (그 외는 _COLORS)
const _STATUS_COLORS := {
	"strength": Color(1.0, 0.54, 0.3),  # 주황 — 힘
	"block": Color(0.5, 0.69, 0.88),  # 강철 — 방어
	"speed_bonus": Color(0.37, 0.88, 0.88),  # 청록 — 가속
	"weak": Color(0.56, 0.63, 0.73),  # 회청 — 약화
	"vulnerable": Color(1.0, 0.6, 0.36),  # 주황 — 취약
	"poison": Color(0.65, 0.85, 0.24),  # 라임 — 독
	"charm": Color(1.0, 0.49, 0.79),  # 분홍 — 매혹
	"stun": Color(1.0, 0.88, 0.3),  # 노랑 — 기절
	"silence": Color(0.61, 0.55, 1.0),  # 남보라 — 침묵
	"speed_penalty": Color(0.79, 0.63, 0.4),  # 황토 — 둔화
}
# 일부 인텐트는 2색 세로 그라데이션 [위, 아래]. 나머지는 자기 색을 밝게 → 어둡게.
const _GRADIENTS := {
	IntentRes.ActionType.CHARGE_UP: [Color(1.0, 0.88, 0.3), Color(1.0, 0.46, 0.16)],  # 노랑→주황
	IntentRes.ActionType.HEAL_ALLY: [Color(0.62, 0.95, 0.7), Color(0.24, 0.66, 0.34)],  # 민트→초록
	IntentRes.ActionType.SACRIFICE: [Color(1.0, 0.38, 0.45), Color(0.5, 0.1, 0.16)],  # 빨강→진홍
	IntentRes.ActionType.MARK_TARGET: [Color(1.0, 0.62, 0.32), Color(0.88, 0.22, 0.22)],  # 주황→빨강
	IntentRes.ActionType.MIMIC: [Color(0.4, 0.7, 1.0), Color(1.0, 0.9, 0.3)],  # 파랑→노랑
	IntentRes.ActionType.SPECIAL: [Color(0.7, 0.45, 1.0), Color(1.0, 0.9, 0.3)],  # 보라→노랑
	IntentRes.ActionType.FORM_SWITCH: [Color(0.45, 0.85, 0.4), Color(1.0, 0.9, 0.3)],  # 초록→노랑
}
const _DEBUFF_GRADIENTS := {
	"poison": [Color(0.74, 0.92, 0.32), Color(0.36, 0.68, 0.16)],  # 라임→초록 (독)
	"charm": [Color(1.0, 0.62, 0.85), Color(0.9, 0.28, 0.52)],  # 분홍→장미 (매혹)
}
# CC 상태일 때 의도 대신 보이는 글 — 위에 있을수록 먼저다.
const _CC_LABELS := {
	"stun": "battle.cc.stunned",
	"charm": "battle.cc.charmed",
	"enthrall": "battle.cc.enthralled",
	"silence": "battle.cc.silenced",
}


## 의도를 아이콘 칩으로 줄에 채우고, 적 칸에 붙일 툴팁을 돌려준다.
func fill_row(row: HBoxContainer, enemy_index: int, intents: Array) -> String:
	# 장치가 의도를 가렸으면 경고 칩 하나와 그 설명만 (충전 경고도 새어 나가지 않게)
	for intent: Resource in intents:
		var info: Dictionary = BattleManager.mech_intent_info(enemy_index, intent)
		if bool(info.get("hidden", false)):
			var hidden_tip := BattleText.trf(
					info.get("tip_key", "mech.hidden_intent.tip"), info.get("tip_args", []))
			var veil := make_icon("warning", Color(0.75, 0.75, 0.75), 28)
			veil.mouse_filter = Control.MOUSE_FILTER_STOP
			SacredTheme.attach_tooltip(veil, hidden_tip)
			row.add_child(veil)
			return hidden_tip
	# counter window 활성 + charge 진행 중 → 양옆 경고 아이콘 + tooltip 교체
	var counter_warn: bool = (
			BattleManager.is_counter_window_active(enemy_index)
			and BattleManager.get_enemy_status(enemy_index).get("charge_remaining", 0) > 0
	)
	if counter_warn:
		row.add_child(_make_counter_warning())
	var tips: Array[String] = []
	for intent: Resource in intents:
		row.add_child(make(enemy_index, intent))
		tips.append(tooltip(enemy_index, intent))
	if counter_warn:
		row.add_child(_make_counter_warning())
		return tr("battle.intent.tooltip.counter_warning")
	return "\n".join(tips)


# CC 상태일 때 intent 라벨 — 우선순위 stun > charm > enthrall > silence. 없으면 빈 문자열.
func cc_label(enemy_index: int) -> String:
	var status: Dictionary = BattleManager.get_enemy_status(enemy_index)
	for key: String in _CC_LABELS:
		if status.get(key, 0) > 0:
			return tr(_CC_LABELS[key])
	return ""


func make(enemy_index: int, intent: Resource) -> Control:
	# 아이콘+숫자 칩 (이모지 라벨 대체). 색은 _intent_color 로 틴트, 숫자는 _number.
	var tex: Texture2D = IconUtils.get_intent_icon_for(intent)
	var info: Dictionary = BattleManager.mech_intent_info(enemy_index, intent)
	if info.get("icon", "") != "":
		tex = IconDisc.texture_of(info["icon"])
	var color: Color = _color(intent)
	var tip: String = tooltip(enemy_index, intent)
	if tex == null:
		# 아이콘 누락 시 이모지 라벨 폴백
		var fb := Label.new()
		fb.text = label(enemy_index, intent)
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
	var grad := _gradient(intent, color)
	hbox.add_child(IconDisc.make(tex, grad, 32))
	var num: int = _number(enemy_index, intent)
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
func make_icon(icon_name: String, color: Color, sz: int, grad: Array = []) -> Control:
	var g: Array = grad if grad.size() == 2 else IconDisc.shade(color)
	return IconDisc.make(IconUtils.get_intent_named(icon_name), g, sz)


func label(enemy_index: int, intent: Resource) -> String:
	# intent 1개의 라벨 문자열 (이모지 또는 ATTACK 수치 포함).
	# 가로 묶음 표시 (multi-intent) 와 단일 표시 양쪽에서 사용.
	var info: Dictionary = BattleManager.mech_intent_info(enemy_index, intent)
	if info.get("label_key", "") != "":
		return BattleText.trf(info["label_key"], info.get("label_args", []))
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			return BattleText.trf("battle.intent.attack",
					BattleManager.get_intent_display_damage(enemy_index, intent))
		IntentRes.ActionType.BUFF:
			match intent.status_type:
				"strength":
					return BattleText.trf("battle.intent.buff.strength", intent.value)
				_:
					return BattleText.trf("battle.intent.buff.block", intent.value)
		IntentRes.ActionType.DEBUFF:
			match intent.status_type:
				"stun":
					return tr("battle.intent.debuff.stun")
				_:
					return tr("battle.intent.debuff")
		IntentRes.ActionType.PREPARE:
			return tr("battle.intent.prepare")
		IntentRes.ActionType.CHARGE_UP:
			# counter_window_intent.enabled 보스 — ⚠️ {💢} ⚠️ (강공격 표시와 통일된 양옆 ⚠️ 패턴)
			var enemy: Resource = BattleManager.get_enemy(enemy_index)
			var window: Variant = enemy.get("counter_window_intent") if enemy != null else null
			if window != null and bool(window.get("enabled", false)):
				return "⚠️ " + tr("battle.intent.charge_up") + " ⚠️"
			return tr("battle.intent.charge_up")
		IntentRes.ActionType.HEAL_ALLY:
			return BattleText.trf("battle.intent.heal_ally", intent.value)
		IntentRes.ActionType.BUFF_ALLY:
			return BattleText.trf("battle.intent.buff_ally", intent.value)
		IntentRes.ActionType.COUNTER_PREPARE:
			return BattleText.trf("battle.intent.counter_prepare", intent.value)
		IntentRes.ActionType.MARK_TARGET:
			return tr("battle.intent.mark_target")
		IntentRes.ActionType.SACRIFICE:
			return BattleText.trf("battle.intent.sacrifice", intent.value)
		IntentRes.ActionType.WARD:
			return BattleText.trf("battle.intent.ward", intent.value)
		IntentRes.ActionType.SUMMON:
			return BattleText.trf("battle.intent.summon", max(1, intent.value))
		IntentRes.ActionType.MIMIC:
			return BattleText.trf("battle.intent.mimic", intent.value)
		IntentRes.ActionType.DISPEL:
			return tr("battle.intent.dispel")
		IntentRes.ActionType.SPECIAL:
			if String(intent.status_type).begins_with("cleanse_"):
				return tr("battle.intent.cleanse")
			return tr("battle.intent.special")
		_:
			return "?"


func tooltip(enemy_index: int, intent: Resource) -> String:
	# 인텐트 hover 시 표시 — 수치는 인텐트 라벨에 이미 있으므로 툴팁은 키워드 이름만.
	var info: Dictionary = BattleManager.mech_intent_info(enemy_index, intent)
	if info.get("tip_key", "") != "":
		return BattleText.trf(info["tip_key"], info.get("tip_args", []))
	var v: int = intent.value
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			return tr("keyword.attack")
		IntentRes.ActionType.BUFF:
			match intent.status_type:
				"speed_bonus":
					return BattleText.trf("battle.intent.tooltip.buff_speed", [v, intent.duration])
				_:
					return BattleText.status_name(intent.status_type)
		IntentRes.ActionType.DEBUFF:
			match intent.status_type:
				"speed_penalty":
					return BattleText.trf("battle.intent.tooltip.debuff_speed",
							[v, intent.duration])
				_:
					return BattleText.status_name(intent.status_type)
		IntentRes.ActionType.PREPARE:
			return tr("battle.intent.tooltip.prepare")
		IntentRes.ActionType.CHARGE_UP:
			return tr("battle.intent.tooltip.charge_up")
		IntentRes.ActionType.HEAL_ALLY:
			return tr("keyword.heal")
		IntentRes.ActionType.BUFF_ALLY:
			return BattleText.trf("battle.intent.tooltip.buff_ally",
					[BattleText.status_name(intent.status_type), v])
		IntentRes.ActionType.COUNTER_PREPARE:
			return BattleText.trf("battle.intent.tooltip.counter_prepare", v)
		IntentRes.ActionType.MARK_TARGET:
			return tr("battle.intent.tooltip.mark_target")
		IntentRes.ActionType.SACRIFICE:
			var hp_cost: int = intent.small_sacrifice_hp_cost
			if hp_cost < 0:
				hp_cost = v * BattleManager.combat_literal(10)
			return BattleText.trf("battle.intent.tooltip.sacrifice", hp_cost)
		IntentRes.ActionType.WARD:
			return BattleText.trf("battle.intent.tooltip.ward", v)
		IntentRes.ActionType.SUMMON:
			return BattleText.trf("battle.intent.tooltip.summon", max(1, v))
		IntentRes.ActionType.MIMIC:
			return BattleText.trf("battle.intent.tooltip.mimic", v)
		IntentRes.ActionType.SPECIAL:
			match intent.status_type:
				"remove_card":
					return BattleText.trf("battle.intent.tooltip.special_remove_card", max(1, v))
				"summon":
					return tr("battle.intent.tooltip.special_summon")
				"cleanse_poison", "cleanse_debuff", "cleanse_marks":
					return tr("battle.intent.tooltip." + intent.status_type)
				_:
					if intent.status_type != "":
						return BattleText.trf("battle.intent.tooltip.special_generic",
								intent.status_type)
					return tr("battle.intent.tooltip.special_unknown")
		IntentRes.ActionType.DISPEL:
			var kw := "%s, %s" % [tr("status.strength.name"), tr("keyword.block")]
			if intent.status_type != "":
				kw = BattleText.status_name(intent.status_type)
			var scope: String = "all" if intent.target == IntentRes.TargetType.ALL else "one"
			if v > 0:
				return BattleText.trf("battle.intent.tooltip.dispel_%s_amount" % scope, [kw, v])
			return BattleText.trf("battle.intent.tooltip.dispel_%s" % scope, kw)
		_:
			return tr("battle.intent.tooltip.unknown")


func _make_counter_warning() -> Control:
	return make_icon("warning", Color(1.0, 0.65, 0.2), 28,
			[Color(0.95, 0.2, 0.2), Color(1.0, 0.6, 0.2)])


# 인텐트 칩에 표시할 숫자 (없으면 -1). 수치는 라벨에, 설명은 툴팁에.
func _number(enemy_index: int, intent: Resource) -> int:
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


func _color(intent: Resource) -> Color:
	if intent.action_type in [IntentRes.ActionType.BUFF, IntentRes.ActionType.DEBUFF]:
		if _STATUS_COLORS.has(intent.status_type):
			return _STATUS_COLORS[intent.status_type]
	return _COLORS.get(intent.action_type, _DEFAULT_COLOR)


func _gradient(intent: Resource, color: Color) -> Array:
	if intent.action_type == IntentRes.ActionType.DEBUFF:
		return _DEBUFF_GRADIENTS.get(intent.status_type, IconDisc.shade(color))
	return _GRADIENTS.get(intent.action_type, IconDisc.shade(color))
