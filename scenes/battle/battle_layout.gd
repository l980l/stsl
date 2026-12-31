# scenes/battle/battle_layout.gd
# 전투 화면의 자리·크기·앞뒤 순서. 여러 부품이 함께 쓰는 값만 둔다.
extends RefCounted

const WINDOW_W := 1920
const WINDOW_H := 1080
const SLOT_W := 240
const SLOT_H := 280
const BOTTOM_Y := 840
# 캐릭터 노드의 position.y(slot.y + 174) 기준 발 끝까지의 offset.
# sprite 자체 절반 높이 (placeholder 80 × scale 2.4 / 2). 바닥 VFX 정렬용.
const CHAR_FOOT_Y_OFFSET := 96.0
const FOOT_OFFSET := Vector2(0.0, CHAR_FOOT_Y_OFFSET)
const Z_VFX := 1150  # 이펙트 — 캐릭터(~1080) 위, 화면 픽셀화(1199)와 캐릭터 UI(1200) 아래
const Z_UI := 1500  # 화면 UI(배너·단추·손패) — 이펙트 위
