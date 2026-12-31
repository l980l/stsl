# 파티 연결 개편 2차 15장의 데이터 전용 적용기 (docs/game_design/card_change_plan_2026-12-25.md §3, §7).
# 1차(party_link_revision.gd) 뒤에 적용된다. 카드의 이름·그림·희귀도·보상 풀은 그대로 두고 효과만 바꾼다.
# 목표: 숫자만 다른 카드를 줄이고, 카드가 쌓아 둔 자원·체력·적의 의도·이번 런의 처치 같은 판 상황을 보게 한다.
class_name PartyLinkRevision2
extends RefCounted

const EffRes = preload("res://resources/effect_resource.gd")
const Synergy = preload("res://resources/cards/archetype_synergy_revision.gd")


static func apply(card: Resource) -> Resource:
	if card == null or card.has_meta("party_link_revision_2"):
		return card
	# 연출(피해 종류)은 원래 카드의 것을 그대로 쓴다.
	var dtype: String = _damage_type(card)
	match card.card_name:
		# 나폴레옹: 사기를 몰아 쓰는 한 방, 병사 수가 화력, 신성 등급은 규칙을 바꾼다.
		"card.napoleon.borodino_bombardment.name":
			Synergy._configure(
					card,
					2,
					[Synergy._rule_damage(
							"morale_all_damage",
							80,
							100,
							80,
							90,
							{"consume_cap": 6},
							"SINGLE",
							dtype
					)]
			)
		"card.napoleon.empire_glory.name":
			Synergy._configure(
					card,
					1,
					[
						Synergy._rule("raise_token_cap", {"cap": 8}),
						Synergy._effect(EffRes.EffectType.SUMMON_TOKEN, 2, 3),
					]
			)
		"card.napoleon.artillery_volley.name":
			Synergy._configure(
					card,
					1,
					[Synergy._rule_damage(
							"token_count_damage_all", 40, 50, 10, 10, {}, "ALL", dtype
					)]
			)
		# 클레오파트라: 저주가 걸린 적에게 독이 더 잘 든다. 역병은 죽은 적에게서 옮겨 간다.
		"card.cleopatra.venom_bloom.name":
			var bloom: Resource = Synergy._damage(40, 50, "ALL")
			bloom.damage_type = dtype
			Synergy._configure(
					card,
					2,
					[
						bloom,
						Synergy._rule(
								"poison_by_debuff",
								{"debuffed": 30, "plain": 10},
								{"debuffed": 40},
								"ALL"
						),
					]
			)
		"card.cleopatra.pharaohs_plague.name":
			var plague: Resource = Synergy._rule(
					"plague_burst", {"percent": 100}, {"percent": 115}, "ALL"
			)
			plague.damage_type = dtype
			Synergy._configure(card, 2, [plague])
		# 이순신: 방어를 가장 약한 아군에게 보낸다. 필사즉생은 잃은 체력이 비용을 깎는다.
		"card.yi_sun_sin.formation_strength.name":
			Synergy._configure(card, 2, [Synergy._status("power.guard_weakest", 80, 100, "SELF")])
		"card.yi_sun_sin.crisis_breakthrough.name":
			var breakthrough: Resource = Synergy._damage(200, 240)
			breakthrough.damage_type = dtype
			Synergy._configure(
					card,
					2,
					[breakthrough, Synergy._rule("cost_per_missing_hp", {"hp_percent": 25})]
			)
		"card.yi_sun_sin.decisive_strike.name":
			var decisive: Resource = Synergy._damage(90, 110)
			decisive.damage_type = dtype
			Synergy._configure(
					card, 1, [decisive, Synergy._rule("cost_zero_below_hp", {"hp_percent": 50})]
			)
		# 잔다르크: 회복한 차례에는 물결이 두 번 친다. 화염은 이번 전투에서 바친 체력만큼 세진다.
		"card.joan_of_arc.holy_wave.name":
			Synergy._configure(
					card,
					1,
					[Synergy._rule_damage("repeat_if_healed_all", 50, 60, 0, -1, {}, "ALL", dtype)]
			)
		"card.joan_of_arc.saints_flame.name":
			Synergy._configure(
					card,
					2,
					[
						Synergy._sacrifice(80),
						Synergy._rule_damage(
								"sacrifice_total_damage_all",
								140,
								170,
								0,
								-1,
								{"percent": 50, "cap": 200},
								"ALL",
								dtype
						),
					],
					true
			)
		# 칭기즈칸: 카드를 낼 때마다 화살, 처치로 자라는 칼, 병사가 마킹된 적을 친다.
		"card.genghis_khan.mobility_power.name":
			Synergy._configure(card, 1, [Synergy._status("power.card_play_ping", 10, 20, "SELF")])
		"card.genghis_khan.massacre_khan.name":
			Synergy._configure(
					card,
					2,
					[
						Synergy._rule_damage(
								"kill_growth_damage",
								160,
								180,
								0,
								-1,
								{"growth": 20, "cap": 200},
								"SINGLE",
								dtype
						),
						Synergy._effect(EffRes.EffectType.ON_KILL_DRAW, 2, 3),
					]
			)
		"card.genghis_khan.plunderers_instinct.name":
			Synergy._configure(
					card,
					0,
					[Synergy._rule("soldiers_strike_marked", {"extra": 0}, {"extra": 10})],
					true
			)
		# 무사시: 공격하려는 적을 먼저 벤다. 선풍참은 앞서 낸 공격만큼 더 돈다.
		"card.musashi.steel_strike.name":
			Synergy._configure(
					card,
					1,
					[Synergy._rule_damage(
							"intent_punish_damage", 80, 100, 140, 170, {"weak": 1}, "SINGLE", dtype
					)]
			)
		"card.musashi.whirlwind_cut.name":
			Synergy._configure(
					card,
					1,
					[Synergy._rule_damage(
							"attack_chain_hits", 30, 40, 0, -1, {"max_hits": 4}, "SINGLE", dtype, 2
					)]
			)
		_:
			return card
	card.set_meta("party_link_revision_2", true)
	return card


static func _damage_type(card: Resource) -> String:
	for effect in card.effects:
		if effect.damage_type != "":
			return effect.damage_type
	return "slash"
