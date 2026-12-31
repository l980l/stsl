# autoload/run/difficulty.gd
# 완주한 뒤 고르는 난이도. 0단계(기본)는 원래 수치 그대로고, 단계마다 적의 체력과 공격만 올린다.
extends RefCounted

const LEVELS: Array[Dictionary] = [
	{"hp": 0, "attack": 0},
	{"hp": 15, "attack": 0},
	{"hp": 15, "attack": 15},
	{"hp": 30, "attack": 25},
]
const MAX_LEVEL := 3
const _ROMAN := ["", "I", "II", "III"]


static func clamp_level(level: int) -> int:
	return clampi(level, 0, MAX_LEVEL)


# 단계의 증가율(%)을 곱셈 배율로 바꾼다. stat은 "hp" 또는 "attack".
static func multiplier(level: int, stat: String) -> float:
	return 1.0 + LEVELS[clamp_level(level)][stat] / 100.0


static func title(level: int) -> String:
	if level <= 0:
		return TranslationServer.translate("ui.difficulty.normal")
	return TranslationServer.translate("ui.difficulty.trial") % _ROMAN[clamp_level(level)]


static func description(level: int) -> String:
	var info: Dictionary = LEVELS[clamp_level(level)]
	if info.hp == 0:
		return TranslationServer.translate("ui.difficulty.desc_normal")
	if info.attack == 0:
		return TranslationServer.translate("ui.difficulty.desc_hp") % info.hp
	return TranslationServer.translate("ui.difficulty.desc_both") % [info.hp, info.attack]
