# scenes/tutorial/lessons/lesson_myth.gd
# 레슨 3 — 신화의 규칙과 큰 공격을 상대한다. (이순신 대 오니)
# 일본 결계(공격 한 번을 막고 벗겨진다)를 약한 공격으로 벗기고, 힘을 모으는 적을 카운터로 끊는다.
# 결계는 적의 차례가 두 번 끝나면 돌아온다. 그래서 3차례째에 배운 것을 스스로 다시 쓰게 된다.
extends RefCounted

const Lessons := preload("res://scenes/tutorial/lessons.gd")
const Common := preload("res://resources/cards/cards_common.gd")
const HERO := "yi_sun_sin"
const JAB := "card.yi_sun_sin.counter_strike.name"
const STRIKE := "card.yi_sun_sin.strike.name"
const DEFEND := "card.yi_sun_sin.defend.name"
const COUNTER := "card.counter.name"


static func mythology() -> String:
	return "japanese"


static func decks() -> Dictionary:
	return {HERO: Lessons.cards(
			HERO, ["counter_strike", "strike", "strike", "defend"]
	) + [Common.counter(HERO)]}


static func hands() -> Dictionary:
	return {HERO: [
		[JAB, STRIKE, STRIKE, DEFEND],
		[COUNTER, STRIKE, STRIKE, DEFEND],
		[JAB, STRIKE, STRIKE, DEFEND],
	]}


# 체력 50 = 1차례 20(결계에 역공을 쓰면) + 2차례 10 + 3차례 20. 스트라이크를 결계에 쓰면 한 차례 더 걸린다.
static func enemy() -> EnemyResource:
	var e := Lessons.make_enemy("enemy.japanese.oni", 50, [Lessons.attack(8), Lessons.charge(40)])
	e.mythology = "japanese"
	e.signatures_enabled = true
	e.counter_window_intent = {"enabled": true, "stun_on_counter": 1}
	return e


static func steps() -> Array:
	return [
		{"say": "tutorial.myth.emblem", "do": "hover", "look": ["enemy.emblem"]},
		{"say": "tutorial.myth.ward", "do": "read", "look": ["enemy.status"]},
		{
			"say": "tutorial.myth.strip",
			"do": "play",
			"cards": [JAB, STRIKE],
			"values": func(c) -> Dictionary: return {
				"weak": c.card_title(JAB),
				"weak_dmg": c.card_damage(JAB),
				"strong": c.card_title(STRIKE),
				"strong_dmg": c.card_damage(STRIKE),
			},
		},
		{
			"say": func(c) -> String:
				return (
						"tutorial.myth.strip_good"
						if c.played.back() == JAB
						else "tutorial.myth.strip_waste"
				),
			"do": "read",
			"look": ["enemy.status"],
			"values": func(c) -> Dictionary: return {
				"weak": c.card_title(JAB),
				"strong_dmg": c.card_value(STRIKE),
			},
		},
		{"say": "tutorial.myth.open", "do": "play", "cards": [STRIKE, JAB], "times": 2},
		{"say": "tutorial.myth.end_turn", "do": "end_turn"},
		{
			"say": "tutorial.myth.charge",
			"do": "read",
			"look": ["enemy.intent"],
			"values": func(c) -> Dictionary: return {"dmg": c.charged_damage()},
		},
		{
			"say": "tutorial.myth.counter",
			"do": "play",
			"cards": [COUNTER],
			"values": func(c) -> Dictionary: return {"card": c.card_title(COUNTER)},
		},
		{"say": "tutorial.myth.stunned", "do": "turn", "look": ["enemy.intent"]},
		{
			"say": func(c) -> String:
				return "tutorial.myth.finish_ward" if c.ward_up() else "tutorial.myth.finish_open",
			"do": "win",
			"look": ["enemy.status"],
			"values": func(c) -> Dictionary: return {"weak": c.card_title(JAB)},
		},
	]
