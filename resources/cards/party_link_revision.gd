# 파티 연결 개편 1차 19장의 데이터 전용 적용기 (docs/game_design/card_change_plan_2026-12-25.md).
# 덱 정체성 개편 뒤에 적용된다. 카드의 이름·그림·희귀도·보상/시작덱 풀은 그대로 두고 효과만 바꾼다.
# 목표: 같은 틀('매 턴 X')의 권능을 줄이고, 카드가 다른 영웅·손패·버림·죽음 같은 판 상황을 보게 한다.
class_name PartyLinkRevision
extends RefCounted

const EffRes = preload("res://resources/effect_resource.gd")
const Synergy = preload("res://resources/cards/archetype_synergy_revision.gd")

const TAG_NAPOLEON_COMMAND := "card.napoleon.emperors_command.archetype"
const TAG_NAPOLEON_LEGION := "card.napoleon.eagle_standard.archetype"
const TAG_NAPOLEON_MORALE := "card.napoleon.glory_shout.archetype"


static func apply(card: Resource) -> Resource:
	if card == null or card.has_meta("party_link_revision"):
		return card
	match card.card_name:
		# 나폴레옹 지휘: 비용 할인과 에너지를 '고른 아군'에게 준다.
		"card.napoleon.charge_bugle.name":
			Synergy._configure(
					card,
					1,
					[
						Synergy._rule(
								"ally_attack_discount", {"consume": 1, "amount": 1}, {}, "ALLY"
						),
						Synergy._morale(1, 2),
					]
			)
		"card.napoleon.emperors_encirclement.name":
			Synergy._configure(
					card,
					1,
					[Synergy._rule("ally_next_card_free", {}, {}, "ALLY"), Synergy._block(50, 70)]
			)
		"card.napoleon.emperors_command.name":
			Synergy._configure(
					card,
					2,
					[
						Synergy._damage(75, 100, "ALL"),
						Synergy._rule("allies_next_turn_energy", {"amount": 1}),
					]
			)
			card.archetype.assign([TAG_NAPOLEON_COMMAND])
		# 나폴레옹 사기·군단: 사기를 쓰는 쪽(드로우), 쌓아 두는 쪽(방어), 병사로 버는 쪽을 나눈다.
		"card.napoleon.emperors_will.name":
			Synergy._configure(card, 2, [Synergy._status("power.morale_spend_draw", 2, 3, "SELF")])
		"card.napoleon.emperors_legion.name":
			Synergy._configure(card, 1, [Synergy._status("power.soldier_morale", 1, 2, "SELF")])
			card.archetype.assign([TAG_NAPOLEON_LEGION, TAG_NAPOLEON_MORALE])
		"card.napoleon.conquest_decree.name":
			Synergy._configure(card, 1, [Synergy._status("power.morale_end_block", 20, -1, "SELF")])
			card.upgrade_cost = 0
			card.archetype.assign([TAG_NAPOLEON_MORALE])
		# 이순신 거북선: 방어가 남는 것, 완전히 막는 것에 보상한다.
		"card.yi_sun_sin.turtle_power.name":
			Synergy._configure(
					card,
					1,
					[Synergy._status("power.block_retain", 50, -1, "SELF"), Synergy._block(0, 60)]
			)
		"card.yi_sun_sin.cannon_rhythm.name":
			Synergy._configure(
					card, 2, [Synergy._status("power.full_block_counter", 60, 80, "SELF")]
			)
		# 불사조: 손에 들고 있는 것 자체가 효과다. 그래서 차례가 끝나도 손에 남는다(보존).
		"card.yi_sun_sin.phoenix.name":
			Synergy._configure(
					card,
					2,
					[
						Synergy._heal(120, 140),
						Synergy._rule(
								"in_hand_revive", {"revive_percent": 40}, {"revive_percent": 50}
						),
					],
					true
			)
			card.is_retain = true
		# 잔다르크: 넘친 회복을 방어로, 아군의 취약 공격을 회복으로.
		"card.joan_of_arc.guardian_angel.name":
			Synergy._configure(card, 1, [Synergy._status("power.overheal_block", 60, 80, "SELF")])
		"card.joan_of_arc.crusaders_faith.name":
			Synergy._configure(
					card, 1, [Synergy._status("power.vulnerable_hit_heal", 20, 30, "SELF")]
			)
		# 칭기즈칸 기동: 낸 카드 수가 화력이 되고, 사기 대신 스스로 쓸 수 있는 자원을 얻는다.
		"card.genghis_khan.genghis_fury.name":
			Synergy._configure(
					card,
					1,
					[Synergy._rule_damage(
							"cards_played_damage_all", 0, -1, 30, 40, {}, "ALL", "blunt"
					)],
					true
			)
		"card.genghis_khan.signal_horn.name":
			Synergy._configure(
					card,
					2,
					[
						Synergy._draw(2, 3),
						Synergy._rule(
								"add_card_to_hand",
								{"card": "card.genghis_khan.swift_raid.name", "count": 1}
						),
					]
			)
		"card.genghis_khan.khans_treasury.name":
			Synergy._configure(
					card,
					1,
					[Synergy._block(30, 50), Synergy._rule("next_turn_energy", {"amount": 1})]
			)
		"card.genghis_khan.red_horizon.name":
			Synergy._configure(
					card,
					1,
					[
						Synergy._damage(110, 130),
						Synergy._rule("target_low_hp_draw", {"draw": 2}, {"draw": 3}, "SINGLE"),
					],
					true
			)
		# 무사시: 결투가 '적 1명' 조건을 스스로 만든다. 무심검은 버려질 때도 벤다.
		"card.musashi.fate_duel.name":
			Synergy._configure(
					card,
					2,
					[
						Synergy._status("duel_lock", 3, 4, "SINGLE"),
						Synergy._rule("duel_counts_solo"),
					]
			)
		"card.musashi.swordsmans_resolve.name":
			Synergy._configure(
					card, 1, [Synergy._status("power.first_attack_bonus", 50, 75, "SELF")]
			)
		"card.musashi.mushin_blade.name":
			Synergy._configure(
					card,
					0,
					[
						Synergy._conditional(30, -1, 100, 120, "hand_size_0"),
						Synergy._rule("on_discard_play"),
					]
			)
			card.is_ethereal = true
		# 클레오파트라: 아군이 받은 디버프가 독이 된다.
		"card.cleopatra.poison_purge.name":
			Synergy._configure(
					card,
					2,
					[Synergy._rule(
							"purge_to_poison",
							{"per_stack": 10, "min": 20, "cap": 60},
							{"min": 30, "cap": 80},
							"ALL"
					)]
			)
		_:
			return card
	card.set_meta("party_link_revision", true)
	return card
