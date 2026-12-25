# 픽셀 UI 부품 안내

`PixelSprite.enabled`(디버그 Shift+J)가 켜져 있으면 `SacredTheme`이 화면에 올라오는 모든 Control을 도트 모양으로 갈아입힌다. 끄면 원래 글꼴·상자로 되돌린다. **화면 코드는 대부분 고칠 필요가 없다.** 먼저 화면을 찍어 보고 어색한 곳만 손본다.

## 저절로 바뀌는 것
| 화면 코드가 쓰는 것 | 결과 |
|---|---|
| 테마 버튼·패널·툴팁·체크·슬라이더·옵션·입력칸·진행 막대·탭·팝업 | 2px 도트 상자 |
| `add_theme_stylebox_override(…, StyleBoxFlat)` | 같은 색·여백·둥글기의 도트 상자(`PixelBox`). 원본 `StyleBoxFlat`을 나중에 바꿔도 따라간다 |
| `font`, `font_size` 덧씌우기 (Label·Button·RichTextLabel 등) | 도트 글꼴과 가장 가까운 도트 크기 |
| `TextureRect` + `GradientTexture2D`/`1D` (material 없음) | 2px 디더 그라데이션 |
| 두께가 2px보다 가는 `ColorRect` 선 | 2px 선 |
| `add_corner_brackets`, `add_popup_brackets`, `add_museum_mat_frame`, `animate_button`, `attach_outer_glow`, `make_halo`, `make_top_ellipse_bloom`, `make_crosshatch_overlay`, `style_sacred_scrollbar` | 도트 판 |

## 직접 고쳐야 하는 것
| 지금 코드 | 바꿀 것 |
|---|---|
| `draw_style_box(sb, r)` | `draw_style_box(SacredTheme.pixel_box(sb), r)` |
| `draw_string(font, p, t, …, px)` | `draw_string(SacredTheme.pixel_font(px), p, t, …, SacredTheme.pixel_size(px))` |
| RichTextLabel의 `[font_size=N]`, `LabelSettings` | N·`font_size`에 `SacredTheme.pixel_size(N)`, 글꼴에 `pixel_font(N)` |
| `draw_line`·`draw_arc`·`draw_circle`·`Line2D` | `PixelSprite.enabled`일 때 `draw_rect`로 2px 칸을 찍는다. 원은 `PixelBox`에 반지름을 준 상자(`set_corner_radius_all(크기/2)`)로 그린다 |
| 직접 만든 셰이더·동그란 그림(`_make_circle_texture` 등) | 2px 칸으로 끊는다. 본보기: `assets/shaders/pixel_ui_halo.gdshader` |
| 아이콘 | `IconUtils.get_ui_icon()` 등 (assets/pixel/icons) |

카드 앞면(`scenes/card/`)은 부품이 건드리지 않고 `card_scene_v2.gd`가 스스로 갈아입는다. 틀은 `assets/pixel/ui/card_face.gd`가 그리고, 글자·틀·구슬은 카드 배율(0.67~1.5)과 상관없이 화면의 실제 픽셀에 맞춰 놓는다. 화면 코드는 전처럼 카드 노드의 `scale`·`rotation`만 바꾸면 되고, 멈추면 저절로 다시 맞춘다. 카드 안의 라벨 크기나 `scale`을 밖에서 바꾸지 않는다.

## 글자 크기
도트 글꼴은 제 칸의 정수배에서만 또렷하다. 코드에는 지금처럼 원하는 크기를 쓰면 되고, 실제로는 이렇게 그려진다.

| 쓴 크기 | 한국어·라틴·일본어 | 중국어·그리스어·러시아어 |
|---|---|---|
| 14~19 (본문) | 15 | 16 |
| 20~25 | 20 | 20, 24부터 24 |
| 26~31 | 24 | 24 |
| 32~33 / 34~37 | 30 / 36 | 32 / 36 |
| 38 이상 | 바로 아래의 36·48·60·72·84·96·108·120·132 | 바로 아래의 36·48·60·72·84… |

- 중국어(zh·zh_TW)는 30 이상에서 획이 뭉개지지 않게 32·48·64·80·96…만 쓴다(예: 45 → 48, 36 → 32).
- 요청 크기 26 이상(그려지는 크기 24 이상)은 굵은 도트 글꼴이다. 러시아어·그리스어의 32는 보통 굵기다. 한국어·일본어·폴란드어·러시아어·그리스어의 빠진 글자와 중국어의 굵은 글꼴은 `bold_fonts.py`가 만든다.
- 카드 안의 그림은 도트가 아니라 원본 일러스트다(`assets/card_art/`, 사용자 결정 12-25).
- 하한은 그대로 `FS_SMALL` 14, `FS_TEXT` 16. 카드 안에서는 칸에 들어가는 가장 큰 크기를 고른다(손패 15·12, 상점·도감처럼 줄인 카드 12·10·8. 그래도 넘치면 원래 글꼴).
- 갈무리는 전보다 5~10% 넓다. 넘치면 글자를 줄이지 말고 칸을 넓히거나 줄바꿈을 켠다.
- 글꼴 추가·변경 표는 `assets/pixel/ui/pixel_ui.gd` 위쪽에 있다.

## 하지 말 것
- `get_theme_stylebox()`가 돌려준 것을 `StyleBoxFlat`으로 바꿔 쓰지 않는다(이제 `PixelBox`다). 원본이 필요하면 `.source`.
- 글자가 있는 노드에 1.0이 아닌 `scale`을 오래 걸어 두지 않는다(점 굵기가 들쭉날쭉해진다). 자리는 정수 좌표로.
- 글꼴 파일을 화면에서 직접 `load`하지 않는다. 글자에 `TEXTURE_FILTER_NEAREST`를 억지로 걸지 않는다.
- `PixelSprite.enabled`가 false일 때의 모양을 바꾸지 않는다.
- WOFF2 글꼴을 넣지 않는다(이 Godot 빌드가 못 읽는다. WOFF·TTF·OTF만).

## 다시 만들기
커서와 부품 그림: `python3 tools/pixel/ui.py`. 상자·후광은 그림이 아니라 `assets/pixel/ui/pixel_box.gd`와 `assets/shaders/pixel_ui_*.gdshader`가 그린다.
글꼴: Galmuri 2.40.4, Fusion Pixel 2026.11.10, GNU Unifont 18.0.02 — 모두 OFL 1.1. 갈무리와 유니폰트는 공식 TTF/OTF를 WOFF로 형식만 바꿨다.
굵은 글꼴: `python3 tools/pixel/bold_fonts.py` → `assets/pixel/fonts/bold_*.woff`. 번역에 나온 글자만 담으므로 새 글자가 생기면 다시 돌린다(빠지면 `run_pixel_art`가 실패한다).
