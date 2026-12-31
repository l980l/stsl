# scenes/battle/chips/signature_badge.gd
# 신화 시그니처의 겉모습: 알림 색, 문양 그라데이션, 적 칸 오른쪽 위 문양과 툴팁.
extends RefCounted

const BattleText := preload("res://scenes/battle/chips/battle_text.gd")
const IconDisc := preload("res://scenes/battle/chips/icon_disc.gd")
# 시그니처 발동 알림의 글자 색
const COLORS := {
	"hubris": Color(1.0, 0.45, 0.2),  # 그리스 — 붉은 분노
	"ragnarok": Color(0.7, 0.25, 0.85),  # 북유럽 — 자주 운명
	"egyptian_curse": Color(0.45, 0.95, 0.4),  # 이집트 — 녹색 저주
	"karma": Color(1.0, 0.85, 0.3),  # 불교 — 황금
	"yin_yang": Color(0.85, 0.95, 1.0),  # 도교 — 청백
	"kekkai": Color(1.0, 0.55, 0.78),  # 일본 — 벚꽃
}
const _GRADIENTS := {
	"hubris": [Color(1.0, 0.42, 0.18), Color(0.77, 0.12, 0.12)],  # 붉은 분노
	"ragnarok": [Color(0.75, 0.38, 0.94), Color(0.42, 0.12, 0.63)],  # 자주 운명
	"karma": [Color(1.0, 0.88, 0.3), Color(0.88, 0.58, 0.12)],  # 황금
	"kekkai": [Color(1.0, 0.82, 0.9), Color(1.0, 0.48, 0.69)],  # 벚꽃
	"egyptian_curse": [Color(0.65, 0.95, 0.36), Color(0.24, 0.66, 0.24)],  # 녹색 저주
	"yin_yang": [Color(0.92, 1.0, 1.0), Color(0.55, 0.78, 0.9)],  # 청백
}
const _DEFAULT_GRADIENT := [Color(1.0, 0.9, 0.5), Color(0.85, 0.6, 0.2)]
const _BADGE_SIZE := 28
# 신화 → 시그니처, 그림이 없을 때 쓰는 글자
const _BY_MYTHOLOGY := {
	"greek": {"emoji": "⚔", "sig": "hubris"},
	"norse": {"emoji": "🌪", "sig": "ragnarok"},
	"egyptian": {"emoji": "👁", "sig": "egyptian_curse"},
	"buddhist": {"emoji": "☸", "sig": "karma"},
	"daoist": {"emoji": "☯", "sig": "yin_yang"},
	"japanese": {"emoji": "🛡", "sig": "kekkai"},
}


static func gradient(signature_name: String) -> Array:
	return _GRADIENTS.get(signature_name, _DEFAULT_GRADIENT)


## 신화 문양 (새 SVG + 그라데이션). 그림이 없으면 null
static func make_icon(mythology: String, sz: int) -> Control:
	var sig_name: String = _BY_MYTHOLOGY.get(mythology, {}).get("sig", "")
	var tex: Texture2D = IconUtils.get_signature_icon(sig_name)
	return null if tex == null else IconDisc.make(tex, gradient(sig_name), sz)


## 적 panel 오른쪽 위에 문양을 붙인다. 호버 시 툴팁으로 효과 설명.
## 주의: btn 이 panel 과 같은 크기로 stage 의 자식이라 panel 의 자식은 가려진다.
## 그래서 stage 의 자식으로 늦게 넣고(btn 위) z_index 를 가장 높게 둔다.
## 규칙을 쓰지 않는 적(각 신화의 첫 조우들, signatures_enabled=false)에는 붙이지 않는다.
## 붙이면 없는 규칙을 설명한다.
static func attach(stage: Node2D, panel: ColorRect, enemy: Resource) -> Control:
	if (
			panel == null
			or enemy.get("mythology") == null
			or enemy.get("signatures_enabled") == false
			or not _BY_MYTHOLOGY.has(enemy.mythology)
	):
		return null
	var node_name := "_SigIcon_%s" % str(panel.get_instance_id())
	var existing := stage.get_node_or_null(NodePath(node_name))
	if existing != null:
		return existing as Control
	var node := make_icon(enemy.mythology, _BADGE_SIZE)
	if node == null:
		var lbl := Label.new()
		lbl.text = _BY_MYTHOLOGY[enemy.mythology]["emoji"]
		lbl.add_theme_font_size_override("font_size", 22)
		node = lbl
	node.name = node_name
	node.mouse_filter = Control.MOUSE_FILTER_STOP
	node.z_index = 1900
	node.position = panel.position + Vector2(panel.size.x - 36.0, 3.0)
	node.size = Vector2.ONE * _BADGE_SIZE
	stage.add_child(node)
	var desc_key: String = "battle.signature.%s.desc" % _BY_MYTHOLOGY[enemy.mythology]["sig"]
	SacredTheme.attach_tooltip(node, BattleText.trf(desc_key, BattleText.desc_args(desc_key)))
	return node


## 이미 붙은 문양을 새 그림으로 바꾼다 (픽셀 ↔ 일러스트).
static func redraw(badge: Control, mythology: String) -> void:
	var fresh := make_icon(mythology, _BADGE_SIZE)
	if fresh == null:
		return
	for old in badge.get_children():
		old.free()
	for part in fresh.get_children():
		part.reparent(badge, false)
	fresh.free()
