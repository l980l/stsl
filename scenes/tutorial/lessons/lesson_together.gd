# scenes/tutorial/lessons/lesson_together.gd
# 레슨 2 — 두 영웅이 이어서 싸운다. (클레오파트라 + 나폴레옹 대 미라 전사)
# 행동 순서와 따로 쓰는 손패를 보고, 클레오파트라가 건 취약을 나폴레옹이 이어받아 친다.
extends RefCounted

const Lessons := preload("res://scenes/tutorial/lessons.gd")
const FIRST := "cleopatra"
const SECOND := "napoleon"
const GAZE := "card.cleopatra.snake_gaze.name"
const NEEDLE := "card.cleopatra.venom_needle.name"
const GUARD := "card.cleopatra.defend.name"
const STRIKE := "card.napoleon.strike.name"
const DEFEND := "card.napoleon.defend.name"


static func mythology() -> String:
	return "egyptian"


static func decks() -> Dictionary:
	return {
		FIRST: Lessons.cards(FIRST, ["snake_gaze", "venom_needle", "venom_needle", "defend"]),
		SECOND: Lessons.cards(SECOND, ["strike", "strike", "strike", "defend"]),
	}


static func hands() -> Dictionary:
	return {
		FIRST: [[GAZE, NEEDLE, NEEDLE, GUARD]],
		SECOND: [[STRIKE, STRIKE, STRIKE, DEFEND]],
	}


# 한 바퀴에 65쯤 들어간다. 두 바퀴째 나폴레옹 차례에 끝나는 체력이다.
static func enemy() -> EnemyResource:
	return Lessons.make_enemy("enemy.egyptian.mummy_warrior", 110, [Lessons.attack(16)])


static func steps() -> Array:
	return [
		{"say": "tutorial.together.queue", "do": "read", "look": ["queue"],
			"values": func(c) -> Dictionary: return {
				"first": c.hero_title(FIRST),
				"second": c.hero_title(SECOND),
			}},
		{"say": "tutorial.together.hand", "do": "read", "look": ["hand", "energy"],
			"values": func(c) -> Dictionary: return {"first": c.hero_title(FIRST)}},
		{"say": "tutorial.together.weaken", "do": "play", "cards": [GAZE],
			"values": func(c) -> Dictionary: return {"card": c.card_title(GAZE)}},
		{"say": "tutorial.together.status", "do": "hover", "look": ["enemy.status"]},
		{"say": "tutorial.together.poison", "do": "play", "cards": [NEEDLE], "times": 2,
			"values": func(c) -> Dictionary: return {
				"card": c.card_title(NEEDLE),
				"base": c.card_value(NEEDLE),
				"more": c.card_damage(NEEDLE),
			}},
		{"say": "tutorial.together.pass", "do": "end_turn", "look": ["queue"],
			"values": func(c) -> Dictionary: return {"second": c.hero_title(SECOND)}},
		{"say": "tutorial.together.follow", "do": "play", "cards": [STRIKE], "times": 3,
			"values": func(c) -> Dictionary: return {
				"card": c.card_title(STRIKE),
				"base": c.card_value(STRIKE),
				"more": c.card_damage(STRIKE),
			}},
		{"say": "tutorial.together.sum", "do": "read", "look": ["enemy.hp"],
			"values": func(c) -> Dictionary: return {"dealt": c.dealt, "alone": c.dealt_base}},
		{"say": "tutorial.together.enemy_turn", "do": "end_turn", "look": ["heroes.hp"]},
		{"say": "tutorial.together.synergy", "do": "hover", "look": ["synergy"]},
		{"say": "tutorial.together.finish", "do": "win",
			"values": func(c) -> Dictionary: return {
				"first": c.hero_title(FIRST),
				"second": c.hero_title(SECOND),
			}},
	]
