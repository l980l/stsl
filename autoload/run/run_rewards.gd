# autoload/run/run_rewards.gd
# 전투 보상과 상점에 내놓을 카드·유물을 고른다. 파티와 보유 유물을 받아 결과만 돌려준다.
extends RefCounted

const RelicData := preload("res://resources/relics/relics.gd")

const CARD_REWARD_COUNT := 3
const SHOP_CARD_COUNT := 6
const SHOP_RELIC_COUNT := 4
const CARD_PRICES := {
	CardResource.Rarity.COMMON: 50,
	CardResource.Rarity.UNCOMMON: 75,
	CardResource.Rarity.RARE: 120,
	CardResource.Rarity.LEGENDARY: 180,
	CardResource.Rarity.DIVINE: 250,
}
const DEFAULT_CARD_PRICE := 75


static func card_choices(heroes: Array) -> Array:
	return _random_cards(heroes, CARD_REWARD_COUNT)


static func shop_inventory(heroes: Array, owned: Array) -> Dictionary:
	var cards := _random_cards(heroes, SHOP_CARD_COUNT)
	var prices: Array = []
	for card: Resource in cards:
		prices.append(CARD_PRICES.get(card.rarity, DEFAULT_CARD_PRICE))
	var relics := _obtainable_relics(heroes, owned)
	relics.shuffle()
	return {
		"cards": cards,
		"card_prices": prices,
		"relics": relics.slice(0, SHOP_RELIC_COUNT),
		"relic_price": 150,
		"remove_price": 100,
		"upgrade_price": 150,
		"heal_price": 30,
		"heal_amount": CombatScale.amount(100),
	}


static func random_relic(heroes: Array, owned: Array) -> Resource:
	return _pick_or_null(_obtainable_relics(heroes, owned))


static func random_cursed_relic(owned: Array) -> Resource:
	var owned_names := _names_of(owned)
	return _pick_or_null(
		RelicData.build_pool().filter(
			func(r: Resource) -> bool: return r.is_cursed and r.relic_name not in owned_names
		)
	)


static func _random_cards(heroes: Array, count: int) -> Array:
	var pool: Array = []
	for hero: Resource in heroes:
		pool.append_array(CardCatalog.pool_of(hero.hero_id))
	pool.shuffle()
	return pool.slice(0, count)


# 저주가 아니고, 아직 없고, 전용 영웅이 있으면 그 영웅이 파티에 있는 유물
static func _obtainable_relics(heroes: Array, owned: Array) -> Array:
	var owned_names := _names_of(owned)
	var hero_ids := heroes.map(func(hero: Resource) -> String: return hero.hero_id)
	return RelicData.build_pool().filter(func(r: Resource) -> bool:
		if r.relic_name in owned_names or r.is_cursed:
			return false
		return r.owner_hero_id == "" or r.owner_hero_id in hero_ids
	)


static func _names_of(relics: Array) -> Array:
	return relics.map(func(r: Resource) -> String: return r.relic_name)


static func _pick_or_null(items: Array) -> Resource:
	return null if items.is_empty() else items[randi() % items.size()]
