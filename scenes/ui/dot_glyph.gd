# scenes/ui/dot_glyph.gd
# 글꼴 기호(✕ ‹)는 칸 안에서 위아래로 치우쳐 보인다. 픽셀 모양에서는 2px 점 그림으로 바꿔 단추 가운데에 놓는다.
extends RefCounted

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const CLOSE: Array[String] = [
	"#.....#",
	"##...##",
	".##.##.",
	"..###..",
	".##.##.",
	"##...##",
	"#.....#",
]
const BACK: Array[String] = [
	"..#",
	".#.",
	"#..",
	".#.",
	"..#",
]


## 흰 점 그림. 색은 단추의 icon_*_color 로 입힌다.
static func texture(rows: Array[String]) -> ImageTexture:
	var img := Image.create(rows[0].length() * 2, rows.size() * 2, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				img.fill_rect(Rect2i(x * 2, y * 2, 2, 2), Color.WHITE)
	return ImageTexture.create_from_image(img)


## 단추 글자의 앞 기호를 점 그림으로 바꾼다. 글자색을 그대로 따라간다. 옛 모습에서는 아무것도 하지 않는다.
static func dress(btn: Button, rows: Array[String], text: String) -> void:
	if not PixelSprite.enabled:
		return
	btn.text = text
	btn.icon = texture(rows)
	btn.add_theme_constant_override("icon_max_width", btn.icon.get_width())
	if text == "":
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		btn.add_theme_constant_override("h_separation", 8)
	if btn.is_inside_tree():
		_match_color(btn)
	else:
		btn.tree_entered.connect(_match_color.bind(btn), CONNECT_ONE_SHOT)  # 테마 글자색은 화면에 붙은 뒤에야 안다


static func _match_color(btn: Button) -> void:
	for state in ["", "_hover", "_pressed", "_focus"]:
		btn.add_theme_color_override("icon%s_color" % (state if state != "" else "_normal"),
			btn.get_theme_color("font%s_color" % state))
