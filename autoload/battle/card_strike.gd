extends RefCounted
# 카드가 주는 피해 한 대: 힘·약화·첫 공격 보너스·치명타를 얹어 적에게 넣는다.

const CardNumbers = preload("res://autoload/battle/card_numbers.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const DamageContext = preload("res://autoload/battle/damage_context.gd")


static func hit(
		bm: Object, play: CardPlay, effect: Resource, index: int, amount: int, bonus: int
) -> void:
	_hit_each(bm, play, effect, [index], amount, bonus)


static func hit_all(
		bm: Object, play: CardPlay, effect: Resource, amount: int, bonus: int
) -> void:
	_hit_each(bm, play, effect, range(bm._enemies.size()), amount, bonus)


# 지금 주인의 상태에서 카드 피해에 붙는 % (약화, 검사의 결의)
static func outgoing_pct(bm: Object, card: Resource) -> float:
	var pct: float = CardNumbers.attack_pct_bonus(bm, card)
	if bm._hero_status.get(card.owner_id, {}).get("weak", 0) > 0:
		pct -= 0.25
	return pct


static func is_marked(bm: Object, index: int) -> bool:
	return not bm._enemy_status[index].get("marked_by", []).is_empty()


static func _hit_each(
		bm: Object, play: CardPlay, effect: Resource, indices: Array, amount: int, bonus: int
) -> void:
	var owner_id: String = play.owner_id
	var ctx := DamageContext.new()
	ctx.base = amount
	ctx.flat = bm._hero_strength(owner_id) + bonus
	ctx.out_pct = outgoing_pct(bm, play.card)
	for i: int in indices:
		if not bm.is_enemy_alive(i):
			continue
		var crit: Dictionary = bm._roll_crit(i, is_marked(bm, i), owner_id)
		ctx.crit_mult = crit["crit_mult"]
		bm._last_attacker[i] = owner_id
		bm._deal_damage_to_enemy(
				i, ctx.outgoing(), effect.damage_type, crit["is_crit"], owner_id
		)
