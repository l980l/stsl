# scenes/battle/vfx/effect_catalog.gd
# 전투 이펙트 표. 무엇을 띄우고 닿는 순간 무슨 일이 일어나는지만 적는다.
# 만드는 일은 effect_spawner.gd 가 한다.
extends RefCounted

const CharmKiss := preload("res://scenes/vfx/charm_kiss_gpu.gd")
const DebuffHex := preload("res://scenes/vfx/debuff_hex_gpu.gd")
const DefenseBuff := preload("res://scenes/vfx/defense_buff.gd")
const CounterPrepare := preload("res://scenes/vfx/counter_prepare.gd")
const Counter := preload("res://scenes/vfx/counter_gpu.gd")
const Infatuation := preload("res://scenes/vfx/infatuation_gpu.gd")
const PoisonSplash := preload("res://scenes/vfx/poison_splash_gpu.gd")
const PurgeStatus := preload("res://scenes/vfx/purge_status_gpu.gd")
const ArrowShot := preload("res://scenes/vfx/arrow_shot_gpu.gd")
const BulletShot := preload("res://scenes/vfx/bullet_shot_gpu.gd")
const ExplosionBlast := preload("res://scenes/vfx/explosion_blast_gpu.gd")
const HolyArrow := preload("res://scenes/vfx/holy_arrow_gpu.gd")
const BloodSpray := preload("res://scenes/vfx/blood_spray.gd")
const CardExhaust := preload("res://scenes/vfx/card_exhaust_gpu.gd")
const SLASH_PARTICLE: PackedScene = preload("res://scenes/vfx/slash_particle.tscn")
const DEFAULT_PARTICLE: PackedScene = preload("res://scenes/vfx/default_particle.tscn")

# 종류 → 스크립트와 연출.
#   sfx      닿는 순간(screen_effect)의 소리
#   shake    그 순간 화면을 흔든다
#   resolve  그 순간 BattleManager.vfx_impact_resolved 를 보낸다 (효과가 이 신호를 기다린다)
#   start    띄우자마자 나는 소리
#   tint     같은 스크립트를 다른 색으로 쓸 때
#   z        다른 이펙트와 앞뒤가 다를 때 더하는 값
const EFFECTS := {
	# 몸에 거는 것
	"heal": {
		"script": preload("res://scenes/vfx/heal_blessing_gpu.gd"), "sfx": "heal", "resolve": true,
	},
	# "buff" SFX 자원이 없어 신성 버프는 impact_divine 을 다시 쓴다
	"holy_buff": {
		"script": preload("res://scenes/vfx/holy_buff_gpu.gd"),
		"sfx": "impact_divine", "resolve": true,
	},
	"warrior_buff": {
		"script": preload("res://scenes/vfx/warrior_buff_gpu.gd"),
		"sfx": "warrior_buff", "resolve": true,
	},
	"block": {"script": DefenseBuff, "sfx": "block", "resolve": true},
	# 1턴 무적 — 방어(파랑)와 구분되는 청록
	"ward": {
		"script": DefenseBuff, "sfx": "block", "resolve": true, "tint": Color(0.4, 1.0, 0.8),
	},
	"speed": {
		"script": preload("res://scenes/vfx/speed_buff_gpu.gd"),
		"sfx": "speed_bonus", "resolve": true,
	},
	"morale": {
		"script": preload("res://scenes/vfx/morale_boost_gpu.gd"),
		"sfx": "impact_divine", "resolve": true,
	},
	"purge": {"script": PurgeStatus, "sfx": "impact_divine", "resolve": true},
	"sacrifice": {
		"script": preload("res://scenes/vfx/sacrifice_gpu.gd"),
		"sfx": "impact_slash", "shake": true, "resolve": true,
	},
	"slow": {
		"script": preload("res://scenes/vfx/slow_debuff_gpu.gd"),
		"sfx": "speed_penalty", "resolve": true,
	},
	"poison_tick": {
		"script": preload("res://scenes/vfx/poison_tick_gpu.gd"), "sfx": "impact_poison",
	},
	"stun": {"script": preload("res://scenes/vfx/stun_stars.gd"), "start": "stun"},
	"enthrall": {"script": preload("res://scenes/vfx/enthrall_aura.gd")},
	"counter_ready": {"script": CounterPrepare},
	# 적의 행동
	"charge_up": {
		"script": preload("res://scenes/vfx/power_up_gpu.gd"), "sfx": "charge_up", "resolve": true,
	},
	"summon_circle": {
		"script": preload("res://scenes/vfx/summon_circle_gpu.gd"),
		"sfx": "summon", "resolve": true,
	},
	"counter_prepare": {"script": CounterPrepare, "sfx": "block", "resolve": true},
	"form_change": {
		"script": preload("res://scenes/vfx/form_change_gpu.gd"),
		"sfx": "form_change", "shake": true, "resolve": true,
	},
	"dispel": {
		"script": preload("res://scenes/vfx/dispel_gpu.gd"),
		"sfx": "card_steal", "shake": true, "resolve": true,
	},
	"steal_card": {
		"script": preload("res://scenes/vfx/steal_card_gpu.gd"),
		"sfx": "card_steal", "resolve": true,
	},
	"mimic": {
		"script": preload("res://scenes/vfx/mimic_gpu.gd"), "sfx": "impact_divine", "resolve": true,
	},
	"mark": {
		"script": preload("res://scenes/vfx/target_marking_gpu.gd"),
		"sfx": "impact_curse", "shake": true, "resolve": true,
	},
	"taunt": {
		"script": preload("res://scenes/vfx/taunt.gd"),
		"sfx": "impact_blunt", "resolve": true, "z": -20,
	},
	# PREPARE 는 효과 없는 빈 턴이라 BattleManager 가 기다리지 않는다
	"prepare": {"script": preload("res://scenes/vfx/prepare.gd")},
	"boss_phase": {
		"script": preload("res://scenes/vfx/boss_phase_changed_gpu.gd"),
		"start": "boss_phase_build", "sfx": "boss_phase", "shake": true,
	},
	"monster_phase": {
		"script": preload("res://scenes/vfx/monster_phase_changed_gpu.gd"),
		"start": "monster_phase_changed",
	},
	# 사망·부활·반격·흡수·소환
	"death": {"script": preload("res://scenes/vfx/death_dissolve_gpu.gd")},
	"boss_death": {
		"script": preload("res://scenes/vfx/boss_death_gpu.gd"),
		"sfx": "impact_explosive", "shake": true,
	},
	"revive": {"script": preload("res://scenes/vfx/revive_blessing_gpu.gd"), "start": "revive"},
	"counter": {"script": Counter, "sfx": "impact_slash"},
	"counter_major": {"script": Counter, "sfx": "impact_divine", "shake": true},
	"life_drain": {"script": preload("res://scenes/vfx/life_drain_gpu.gd"), "sfx": "life_drain"},
	"summon_burst": {
		"script": preload("res://scenes/vfx/summon_burst_gpu.gd"), "sfx": "summon", "resolve": true,
	},
	# 신화 시그니처. 음양과 이집트 저주는 자주 나와 소리를 내지 않는다.
	"hubris": {"script": preload("res://scenes/vfx/sig_hubris_gpu.gd"), "sfx": "impact_lightning"},
	"ragnarok": {
		"script": preload("res://scenes/vfx/sig_ragnarok_gpu.gd"),
		"sfx": "impact_explosive", "shake": true,
	},
	# 라그나로크는 산 적마다 뜨지만 흔들림과 소리는 하나만 낸다
	"ragnarok_quiet": {"script": preload("res://scenes/vfx/sig_ragnarok_gpu.gd")},
	"karma": {"script": preload("res://scenes/vfx/sig_karma_gpu.gd"), "sfx": "impact_divine"},
	"yin_yang": {"script": preload("res://scenes/vfx/sig_yin_yang.gd")},
	"egyptian_curse": {"script": preload("res://scenes/vfx/sig_egyptian_curse.gd")},
	"kekkai": {"script": preload("res://scenes/vfx/sig_kekkai.gd"), "sfx": "impact_divine"},
}

# 피해 종류 → 시전자에서 대상까지 가는 이펙트. 여기 없는 종류(slash 등)는 닿은 자리의 입자만 있다.
# 소리는 스크립트의 SFX_IMPACT 가 먼저고 sfx 는 그것이 없을 때 쓴다.
# projectile(화살)은 impact_arrow, bullet(총탄)은 총소리(impact_projectile) — 혼동 금지.
const BEAMS := {
	"lightning": {
		"script": preload("res://scenes/vfx/lightning_beam_gpu.gd"), "sfx": "impact_lightning",
	},
	"ice": {"script": preload("res://scenes/vfx/ice_shards_gpu.gd"), "sfx": "impact_ice"},
	"fire": {"script": preload("res://scenes/vfx/fire_blast_gpu.gd"), "sfx": "impact_fire"},
	"poison": {"script": PoisonSplash, "sfx": "poison_splash"},
	"acid_spray": {
		"script": preload("res://scenes/vfx/acid_spray_gpu.gd"), "sfx": "acid_spray_splat",
	},
	"needle_sting": {
		"script": preload("res://scenes/vfx/needle_sting_gpu.gd"), "sfx": "needle_sting_stab",
	},
	"bite_attack": {
		"script": preload("res://scenes/vfx/bite_attack_gpu.gd"), "sfx": "bite_attack",
	},
	"claw_attack": {
		"script": preload("res://scenes/vfx/claw_attack_gpu.gd"), "sfx": "claw_attack",
	},
	"projectile": {"script": ArrowShot, "sfx": "impact_arrow"},
	"explosive": {"script": ExplosionBlast, "sfx": "impact_explosive"},
	"blunt": {"script": preload("res://scenes/vfx/blunt_smash_gpu.gd"), "sfx": "impact_blunt"},
	"bullet": {"script": BulletShot, "sfx": "impact_projectile"},
	"holy_strike": {
		"script": preload("res://scenes/vfx/holy_strike_gpu.gd"), "sfx": "impact_blunt",
	},
	"holy_slash": {"script": preload("res://scenes/vfx/holy_slash_gpu.gd"), "sfx": "impact_slash"},
	# 카드는 holy_bolt, 적은 holy_arrow 로 부른다
	"holy_bolt": {"script": HolyArrow, "sfx": "impact_arrow"},
	"holy_arrow": {"script": HolyArrow, "sfx": "impact_arrow"},
	"holy_fire": {"script": preload("res://scenes/vfx/holy_fire_gpu.gd"), "sfx": "impact_fire"},
	"holy_blunt": {"script": preload("res://scenes/vfx/holy_blunt_gpu.gd"), "sfx": "impact_blunt"},
	"charm": {"script": CharmKiss, "sfx": "charm_kiss"},
	# curse 공격 = debuff hex 빔 (시각만 통일, 실제 데미지는 그대로)
	"curse": {"script": DebuffHex, "sfx": "impact_curse"},
}

# 상태이상 → 거는 이펙트. 저주류(BattleManager.HEX_STATUSES)는 모두 "hex" 하나로 보인다.
const STATUS_BEAMS := {
	"weak": {"script": preload("res://scenes/vfx/weaken_debuff_gpu.gd"), "sfx": "impact_curse"},
	"vulnerable": {
		"script": preload("res://scenes/vfx/vulnerable_debuff_gpu.gd"), "sfx": "impact_curse",
	},
	"charm": {"script": CharmKiss, "sfx": "charm_kiss"},
	"enthrall": {"script": Infatuation, "sfx": "infatuation"},
	"poison": {"script": PoisonSplash, "sfx": "poison_splash"},
	"hex": {"script": DebuffHex, "sfx": "impact_curse"},
}


static func has_beam(element: String) -> bool:
	return BEAMS.has(element)


## 그 상태를 거는 이펙트의 표 한 줄. 이펙트가 없는 상태면 빈 Dictionary
static func status_beam(status: String) -> Dictionary:
	if not STATUS_BEAMS.has(status) and status in BattleManager.HEX_STATUSES:
		status = "hex"
	return STATUS_BEAMS.get(status, {})
