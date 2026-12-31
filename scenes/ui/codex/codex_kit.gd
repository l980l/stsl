# scenes/ui/codex/codex_kit.gd
# 도감 화면과 각 탭이 같이 쓰는 글자 크기, 상자 모양, 작은 부품.
extends RefCounted

const PixelSprite := preload("res://characters/pixel_sprite.gd")

const FONT_SCALE := 1.25  # 도감 라벨 글자 고정 배율 (가독성)
const DIM_FILL := Color(0.03, 0.03, 0.04, 0.4)
const CARD_BACK_FILL := Color(0.06, 0.06, 0.08, 0.92)
const CURSED_RED := Color("d94a50")
const HIDDEN_TEXT := "— — —"  # 아직 보지 못한 항목의 이름 자리

# 영웅 강조색 (참고 디자인)
const HERO_ACCENT := {
	"napoleon": Color("e8c878"),
	"cleopatra": Color("f0d896"),
	"yi_sun_sin": Color("6ba89c"),
	"joan_of_arc": Color("ebe3d2"),
	"genghis_khan": Color("d94a50"),
	"musashi": Color("d8cfb9"),
}

# 발견(관측, 미보유) 흑백 — 카드 각 자식에 use_parent_material 로 적용
const _GRAY_SHADER := """
shader_type canvas_item;
void fragment() {
	float g = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = vec3(g) * 0.7;
}
"""

# 도감 글자 크기 — 고정 배율(가독성). 모든 라벨 폰트가 이 배율을 거침.
static func fs(base: int) -> int:
	return maxi(SacredTheme.FS_SMALL, int(round(base * FONT_SCALE)))


static func line_height() -> float:
	return 2.0 if PixelSprite.enabled else 1.0


static func eyebrow(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.theme_type_variation = "EyebrowLabel"
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", fs(font_size))
	label.text = text
	return label


# 칸 안에서 가운데 정렬하는 글
static func cell_label(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", fs(font_size))
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text = text
	return label


# 미발견 칸을 채우는 큰 물음표
static func question_mark(font_size: int) -> Label:
	var mark := cell_label("?", Color(0.96, 0.94, 0.90, 0.14), font_size)
	mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return mark


static func gray_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = _GRAY_SHADER
	var gray := ShaderMaterial.new()
	gray.shader = shader
	return gray


static func hero_name(hero_id: String) -> String:
	var info: Dictionary = HeroRegistry.get_display_info(hero_id)
	return TranslationServer.translate(info.get("name", hero_id))
