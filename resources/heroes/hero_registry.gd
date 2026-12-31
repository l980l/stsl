# resources/heroes/hero_registry.gd
# 영웅 중앙 레지스트리 — 영웅 데이터 단일 정의 지점
# M5 영웅 추가 시 이 파일에만 분기 추가하면 해금·씬·영입 전체에 반영됨
class_name HeroRegistry
extends RefCounted

const CombatScale = preload("res://resources/balance/combat_scale.gd")
const BASE_MAX_HP := 1000


static func all_hero_ids() -> Array:
	return ["napoleon", "cleopatra", "yi_sun_sin", "joan_of_arc", "genghis_khan", "musashi"]


static func make_hero(hero_id: String) -> Resource:
	var HeroRes: GDScript = load("res://resources/hero_resource.gd")
	var hero: Resource = HeroRes.new()
	hero.hero_id = hero_id
	match hero_id:
		"napoleon":
			hero.hero_name = "hero.napoleon.name"
			hero.max_hp = CombatScale.amount(BASE_MAX_HP)
			hero.speed = 53  # 공격형 지휘관 — 평균
			hero.character_scene = load("res://characters/heroes/napoleon/napoleon.tscn")
			hero.unlock_condition = "default"
			hero.unlock_description = ""
		"cleopatra":
			hero.hero_name = "hero.cleopatra.name"
			hero.max_hp = CombatScale.amount(BASE_MAX_HP)
			hero.speed = 55  # 디버프/조종형 — 평균
			hero.character_scene = load("res://characters/heroes/cleopatra/cleopatra.tscn")
			hero.unlock_condition = "default"
			hero.unlock_description = ""
		"yi_sun_sin":
			hero.hero_name = "hero.yi_sun_sin.name"
			hero.max_hp = CombatScale.amount(BASE_MAX_HP)
			hero.speed = 50  # 방어형 역공 — 가장 느림
			hero.character_scene = load("res://characters/heroes/yi_sun_sin/yi_sun_sin.tscn")
			hero.unlock_condition = "default"
			hero.unlock_description = ""
		"joan_of_arc":
			hero.hero_name = "hero.joan_of_arc.name"
			hero.max_hp = CombatScale.amount(BASE_MAX_HP)
			hero.speed = 53  # 서포트/생존형 — 평균
			hero.character_scene = load("res://characters/heroes/joan_of_arc/joan_of_arc.tscn")
			hero.unlock_condition = "clear_chapter_1"
			hero.unlock_description = "hero.joan_of_arc.unlock_desc"
		"genghis_khan":
			hero.hero_name = "hero.genghis_khan.name"
			hero.max_hp = CombatScale.amount(BASE_MAX_HP)
			hero.speed = 58  # 기동형 정복자 — 빠름
			hero.character_scene = load("res://characters/heroes/genghis_khan/genghis_khan.tscn")
			hero.unlock_condition = "flag:kill_boss:enemy.egyptian.osiris"
			hero.unlock_description = "hero.genghis_khan.unlock_desc"
		"musashi":
			hero.hero_name = "hero.musashi.name"
			hero.max_hp = CombatScale.amount(BASE_MAX_HP)
			hero.speed = 60  # 결투형 검사 — 가장 빠름
			hero.character_scene = load("res://characters/heroes/musashi/musashi.tscn")
			hero.unlock_condition = "elite_kills_total>=10"
			hero.unlock_description = "hero.musashi.unlock_desc"
		_:
			return null
	return hero


static func get_display_info(hero_id: String) -> Dictionary:
	var h: Resource = make_hero(hero_id)
	if h == null:
		return {}
	return {
		"name": h.hero_name,
		"hp": h.max_hp,
		"tagline": "hero.%s.tagline" % hero_id,
		"unlock_description": h.unlock_description,
	}
