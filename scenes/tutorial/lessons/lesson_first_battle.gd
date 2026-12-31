# scenes/tutorial/lessons/lesson_first_battle.gd
# 레슨 1 — 적의 예고를 읽고 막을지 때릴지 정한다. (나폴레옹 대 사티로스)
# 1차례: 예고 12 → 방어 1 + 공격 2 / 2차례: 예고에 공격이 없음 → 모두 공격 / 3차례: 먼저 쓰러뜨릴지 막을지 스스로 정한다.
extends RefCounted

const Lessons := preload("res://scenes/tutorial/lessons.gd")
const HERO := "napoleon"
const STRIKE := "card.napoleon.strike.name"
const DEFEND := "card.napoleon.defend.name"


static func mythology() -> String:
	return "greek"


static func decks() -> Dictionary:
	return {HERO: Lessons.cards(HERO, ["strike", "strike", "strike", "defend", "defend"])}


static func hands() -> Dictionary:
	return {HERO: [
		[DEFEND, STRIKE, STRIKE, STRIKE],
		[STRIKE, STRIKE, STRIKE, DEFEND],
		[STRIKE, STRIKE, DEFEND, DEFEND],
	]}


# 체력 70 = 1차례 기본 공격 2장(20) + 2차례 3장(30) + 3차례 2장(20)
static func enemy() -> EnemyResource:
	return Lessons.make_enemy(
			"enemy.greek.satyr",
			70,
			[Lessons.attack(12), Lessons.gather_strength(6), Lessons.attack(12)]
	)


static func steps() -> Array:
	return [
		{"say": "tutorial.first_battle.goal", "do": "read", "look": ["hero.hp", "enemy.hp"]},
		{"say": "tutorial.first_battle.intent", "do": "hover", "look": ["enemy.intent"]},
		{"say": "tutorial.first_battle.intent_means", "do": "read", "look": ["enemy.intent"],
			"values": func(c) -> Dictionary: return {"dmg": c.intent_damage()}},
		{"say": "tutorial.first_battle.energy", "do": "read", "look": ["energy", "hand"],
			"values": func(c) -> Dictionary: return {"max": c.max_energy()}},
		{"say": "tutorial.first_battle.guard", "do": "play", "cards": [DEFEND],
			"values": func(c) -> Dictionary: return {
				"card": c.card_title(DEFEND),
				"block": c.card_value(DEFEND),
				"dmg": c.intent_damage(),
			}},
		{"say": "tutorial.first_battle.strike", "do": "play", "cards": [STRIKE], "times": 2,
			"values": func(c) -> Dictionary: return {"card": c.card_title(STRIKE)}},
		{"say": "tutorial.first_battle.end_turn", "do": "end_turn"},
		{"say": "tutorial.first_battle.blocked", "do": "read", "look": ["hero.hp"],
			"values": func(c) -> Dictionary: return {"dmg": c.last_enemy_hit()}},
		{"say": "tutorial.first_battle.no_attack", "do": "turn", "look": ["enemy.intent"]},
		{"say": func(c) -> String:
			if DEFEND in c.last_turn:
				return "tutorial.first_battle.no_attack_waste"
			return (
					"tutorial.first_battle.no_attack_good"
					if c.last_turn_damage > 0
					else "tutorial.first_battle.no_attack_idle"
			),
			"do": "read", "look": ["enemy.hp", "enemy.intent"],
			"values": func(c) -> Dictionary: return {
				"card": c.card_title(DEFEND),
				"dealt": c.last_turn_damage,
			}},
		{"say": func(c) -> String:
			if c.intent_damage() == 0:
				return "tutorial.first_battle.decide_calm"
			return (
					"tutorial.first_battle.decide"
					if c.can_finish()
					else "tutorial.first_battle.decide_block"
			),
			"do": "win", "look": ["enemy.hp", "enemy.intent"],
			"values": func(c) -> Dictionary: return {"hp": c.enemy_hp(), "dmg": c.intent_damage()}},
	]
