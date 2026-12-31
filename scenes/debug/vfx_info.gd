# scenes/debug/vfx_info.gd
# VFX 프리뷰에 보여 주는 이펙트별 수치 설명. 값은 이펙트 스크립트의 상수를 그대로 읽는다.
extends RefCounted

const LIGHTNING_BEAM := preload("res://scenes/vfx/lightning_beam.gd")
const ICE_SHARDS := preload("res://scenes/vfx/ice_shards.gd")
const FIRE_BLAST := preload("res://scenes/vfx/fire_blast.gd")
const DEBUFF_HEX := preload("res://scenes/vfx/debuff_hex.gd")
const CHARM_KISS := preload("res://scenes/vfx/charm_kiss.gd")
const POISON_SPLASH := preload("res://scenes/vfx/poison_splash.gd")
const DEATH_DISSOLVE := preload("res://scenes/vfx/death_dissolve.gd")
const REVIVE_BLESSING := preload("res://scenes/vfx/revive_blessing.gd")
const HEAL_BLESSING := preload("res://scenes/vfx/heal_blessing.gd")
const BLOOD_SPRAY := preload("res://scenes/vfx/blood_spray.gd")
const ARROW_SHOT := preload("res://scenes/vfx/arrow_shot.gd")
const EXPLOSION_BLAST := preload("res://scenes/vfx/explosion_blast.gd")
const BLUNT_SMASH := preload("res://scenes/vfx/blunt_smash.gd")
const STUN_STARS := preload("res://scenes/vfx/stun_stars.gd")
const BULLET_SHOT := preload("res://scenes/vfx/bullet_shot.gd")
const HOLY_SLASH := preload("res://scenes/vfx/holy_slash.gd")
const HOLY_ARROW := preload("res://scenes/vfx/holy_arrow.gd")
const HOLY_FIRE := preload("res://scenes/vfx/holy_fire.gd")
const HOLY_BLUNT := preload("res://scenes/vfx/holy_blunt.gd")
const HOLY_BUFF := preload("res://scenes/vfx/holy_buff.gd")
const WARRIOR_BUFF := preload("res://scenes/vfx/warrior_buff.gd")
const INFATUATION := preload("res://scenes/vfx/infatuation.gd")
const DEFENSE_BUFF := preload("res://scenes/vfx/defense_buff.gd")
const POISON_TICK := preload("res://scenes/vfx/poison_tick.gd")
const SUMMON_BURST := preload("res://scenes/vfx/summon_burst.gd")
const POWER_UP := preload("res://scenes/vfx/power_up.gd")
const SUMMON_CIRCLE := preload("res://scenes/vfx/summon_circle.gd")
const SPEED_BUFF := preload("res://scenes/vfx/speed_buff.gd")
const SLOW_DEBUFF := preload("res://scenes/vfx/slow_debuff.gd")
const TARGET_MARKING := preload("res://scenes/vfx/target_marking.gd")
const MIMIC := preload("res://scenes/vfx/mimic.gd")
const SACRIFICE := preload("res://scenes/vfx/sacrifice.gd")
const COUNTER_PREPARE := preload("res://scenes/vfx/counter_prepare.gd")
const STEAL_CARD := preload("res://scenes/vfx/steal_card.gd")
const PURGE_STATUS := preload("res://scenes/vfx/purge_status.gd")
const MORALE_BOOST := preload("res://scenes/vfx/morale_boost.gd")
const PREPARE := preload("res://scenes/vfx/prepare.gd")
const BOSS_PHASE := preload("res://scenes/vfx/boss_phase_changed.gd")
const SIG_HUBRIS := preload("res://scenes/vfx/sig_hubris.gd")
const SIG_RAGNAROK := preload("res://scenes/vfx/sig_ragnarok.gd")
const SIG_KARMA := preload("res://scenes/vfx/sig_karma.gd")
const SIG_YIN_YANG := preload("res://scenes/vfx/sig_yin_yang.gd")
const SIG_EGYPTIAN_CURSE := preload("res://scenes/vfx/sig_egyptian_curse.gd")
const SIG_KEKKAI := preload("res://scenes/vfx/sig_kekkai.gd")
const TAUNT_VFX := preload("res://scenes/vfx/taunt.gd")
const CARD_EXHAUST := preload("res://scenes/vfx/card_exhaust.gd")
const BOSS_DEATH := preload("res://scenes/vfx/boss_death.gd")
const DISPEL := preload("res://scenes/vfx/dispel.gd")
const FORM_CHANGE := preload("res://scenes/vfx/form_change.gd")
const COUNTER_VFX := preload("res://scenes/vfx/counter.gd")
const ENTHRALL_AURA := preload("res://scenes/vfx/enthrall_aura.gd")

const TEXTS := {
	"lightning_beam": (("차지 오브 scale: %.2f → %.2f → %.2f\n" % [
		LIGHTNING_BEAM.ORB_CHARGE_START,
		LIGHTNING_BEAM.ORB_CHARGE_FULL,
		LIGHTNING_BEAM.ORB_FIRE,
	]) + ("임팩트 scale: %.2f → %.2f → %.2f" % [LIGHTNING_BEAM.IMPACT_START, LIGHTNING_BEAM.IMPACT_MID,
	LIGHTNING_BEAM.IMPACT_END])),
	"ice": (("차지 오브 scale: %.2f → %.2f / 바닥 서리: %.2f\n" % [
		ICE_SHARDS.ORB_CHARGE_START,
		ICE_SHARDS.ORB_CHARGE_FULL,
		ICE_SHARDS.FROST_FLOOR_SIZE,
	]) + ("파편 %d발 · 비행 %.2fs · 차지 %.2fs" % [ICE_SHARDS.SHARD_COUNT, ICE_SHARDS.SHARD_FLIGHT,
	ICE_SHARDS.CHARGE_TIME])),
	"fire": (("차지 오브 scale: %.2f → %.2f / 포물선 높이: %.0f\n" % [
		FIRE_BLAST.ORB_CHARGE_START,
		FIRE_BLAST.ORB_CHARGE_FULL,
		FIRE_BLAST.ARC_HEIGHT,
	]) + ("차지 %.2fs · 비행 %.2fs · 잔불 %.1fs" % [FIRE_BLAST.CHARGE_TIME, FIRE_BLAST.PROJ_FLIGHT,
	FIRE_BLAST.BURN_TIME])),
	"debuff": (("차지 오브 scale: %.2f → %.2f / 발톱 지속: %.2fs\n" % [
		DEBUFF_HEX.ORB_CHARGE_START,
		DEBUFF_HEX.ORB_CHARGE_FULL,
		DEBUFF_HEX.CLAW_DUR,
	]) + ("차지 %.2fs · 디버프 지속 %.1fs" % [DEBUFF_HEX.CHARGE_TIME, DEBUFF_HEX.DEBUFF_TIME])),
	"charm": (("하트 구체 %.0fpx / 포물선 높이 %.0f · 흔들림 %.0f\n" % [
		CHARM_KISS.ORB_SIZE,
		CHARM_KISS.ARC_HEIGHT,
		CHARM_KISS.WOBBLE_AMP,
	]) + ("차지 %.2fs · 비행 %.2fs · 매혹 잔류 %.1fs" % [CHARM_KISS.CHARGE_TIME, CHARM_KISS.PROJ_FLIGHT,
	CHARM_KISS.CHARM_TIME])),
	"poison": (("차지 오브 scale: %.2f → %.2f / 포물선 높이: %.0f\n" % [
		POISON_SPLASH.ORB_CHARGE_START,
		POISON_SPLASH.ORB_CHARGE_FULL,
		POISON_SPLASH.ARC_HEIGHT,
	]) + ("차지 %.2fs · 비행 %.2fs · 잔류 독 %.1fs" % [POISON_SPLASH.CHARGE_TIME,
	POISON_SPLASH.FLASK_FLIGHT, POISON_SPLASH.POISON_TIME])),
	"death": (("핏물 웅덩이 반경 %.0f · 확장 %.1fs\n" % [
		DEATH_DISSOLVE.POOL_RADIUS,
		DEATH_DISSOLVE.POOL_GROW,
	]) + ("재·영혼 분출 %.1fs (시전자 마커 무시 — 타겟 위치만 사용)" % DEATH_DISSOLVE.DISSOLVE_TIME)),
	"revive": (("빛기둥 %.0f×%.0f · 강하 %.1fs / 고리 반경 %.0f\n" % [
		REVIVE_BLESSING.PILLAR_WIDTH,
		REVIVE_BLESSING.PILLAR_HEIGHT,
		REVIVE_BLESSING.PILLAR_TIME,
		REVIVE_BLESSING.RING_RADIUS,
	]) + ("잔류 %.1fs (시전자 마커 무시 — 타겟 위치만 사용)" % REVIVE_BLESSING.REVIVE_TIME)),
	"heal": (("차지 오브 scale: %.2f → %.2f\n" % [
		HEAL_BLESSING.ORB_CHARGE_START,
		HEAL_BLESSING.ORB_CHARGE_FULL,
	]) + ("차지 %.1fs · 분출 %.1fs (시전자 마커 무시 — 타겟 위치만 사용)" % [HEAL_BLESSING.CHARGE_TIME,
	HEAL_BLESSING.HEAL_TIME])),
	"blood": (("핏방울 %d + 큰 핏방울 %d (slash 명중 시 기존 베기 파티클에 추가 발동)\n" % [
		BLOOD_SPRAY.BLOOD_COUNT,
		BLOOD_SPRAY.BLOOD_BIG_COUNT,
	]) + "시전자 마커 무시 — 타겟 위치만 사용"),
	"arrow": (("화살 길이 %.0f\n" % ARROW_SHOT.ARROW_LEN) + ("조준 %.2fs · 비행 %.2fs · 박힌 화살 %.1fs" % [
		ARROW_SHOT.DRAW_TIME,
		ARROW_SHOT.FLIGHT_TIME,
		ARROW_SHOT.STUCK_TIME,
	])),
	"explosive": (("포물선 높이 %.0f · 폭발 크기 배율 %.2f\n" % [
		EXPLOSION_BLAST.ARC_HEIGHT,
		EXPLOSION_BLAST.BLAST_SCALE,
	]) + ("투척 %.2fs · 잔류연기 %.1fs" % [EXPLOSION_BLAST.BOMB_FLIGHT, EXPLOSION_BLAST.SMOKE_TIME])),
	"blunt": (("준비 %.2fs · 슬램 %.2fs · 흙먼지 배율 %.2f\n" % [
		BLUNT_SMASH.WINDUP_TIME,
		BLUNT_SMASH.SLAM_TIME,
		BLUNT_SMASH.DUST_SCALE,
	]) + ("휘두르기 호 반경 %.0f (시전자 머리 위)" % BLUNT_SMASH.ARC_RADIUS)),
	"stun": ("머리 위 별 3개 회전 — 추후 스턴 상태이상에 사용 예정\n" + ("회전 주기 %.1fs · 표시 %.1fs (시전자 마커 무시)" % [
		TAU / STUN_STARS.ROT_SPEED,
		STUN_STARS.STUN_TIME,
	])),
	"bullet": ("조준 %.2fs · 비행 %.2fs · 탄흔 %.1fs" % [
		BULLET_SHOT.DRAW_TIME,
		BULLET_SHOT.FLIGHT_TIME,
		BULLET_SHOT.HOLE_TIME,
	]),
	"holy_slash": (("후광 반경 %.0f · 깃털 %d개 (피 대신 분출)\n" % [
		HOLY_SLASH.HALO_RADIUS,
		HOLY_SLASH.FEATHER_COUNT,
	]) + ("채널 %.2fs · 베기는 기본 slash + 깃털" % HOLY_SLASH.CHANNEL_TIME)),
	"holy_arrow": (("후광 반경 %.0f · 화살 머리는 가로 십자가\n" % HOLY_ARROW.HALO_RADIUS) + ("조준 %.2fs · 비행 %.2fs · 박힘 %.1fs (명중: 스파크 + 작은 안개 + 박힌 십자가)" % [
		HOLY_ARROW.DRAW_TIME,
		HOLY_ARROW.FLIGHT_TIME,
		HOLY_ARROW.STUCK_TIME,
	])),
	"holy_fire": ("황금 화염 변종 (fire 색만 바꿈)\n" + ("차지 %.2fs · 비행 %.2fs · 잔불 %.1fs" % [
		HOLY_FIRE.CHARGE_TIME,
		HOLY_FIRE.PROJ_FLIGHT,
		HOLY_FIRE.BURN_TIME,
	])),
	"holy_blunt": "황금 둔기 변종 (blunt 색만 바꿈) · 흙먼지 배율 %.2f\n준비 %.2fs · 슬램 %.2fs · 휘두르기 호 반경 %.0f" % [
		HOLY_BLUNT.DUST_SCALE,
		HOLY_BLUNT.WINDUP_TIME,
		HOLY_BLUNT.SLAM_TIME,
		HOLY_BLUNT.ARC_RADIUS,
	],
	"holy_buff": (("빛기둥 %.0fx%.0f · 룬링 반경 %.0f\n" % [
		HOLY_BUFF.PILLAR_WIDTH,
		HOLY_BUFF.PILLAR_HEIGHT,
		HOLY_BUFF.RING_RADIUS,
	]) + ("차지 %.2fs · 버프 지속 %.1fs (시전자 마커 무시 — 타겟 위치만 사용)" % [HOLY_BUFF.CHARGE_TIME,
	HOLY_BUFF.BUFF_TIME])),
	"warrior_buff": (("분노 오라 %.0fx%.0f · 가시링 반경 %.0f · 충격파 %.2fs\n" % [
		WARRIOR_BUFF.AURA_WIDTH,
		WARRIOR_BUFF.AURA_HEIGHT,
		WARRIOR_BUFF.RING_RADIUS,
		WARRIOR_BUFF.SHOCK_TIME,
	]) + ("차지 %.2fs · 버프 지속 %.1fs (시전자 마커 무시 — 타겟 위치만 사용)" % [WARRIOR_BUFF.CHARGE_TIME,
	WARRIOR_BUFF.BUFF_TIME])),
	"infatuation": (("fan 하트 %d개 + 큰 키스 — 비행 %.2fs\n" % [
		INFATUATION.FAN_COUNT,
		INFATUATION.FLIGHT_TIME,
	]) + ("차지 %.2fs · 반함 지속 %.1fs (만다라/체인/오라)" % [INFATUATION.CHARGE_TIME, INFATUATION.BUFF_TIME])),
	"defense_buff": (("6각 패널 dome 반경 %.0f · 룬링 반경 %.0f\n" % [
		DEFENSE_BUFF.PANEL_DIST,
		DEFENSE_BUFF.RING_RADIUS,
	]) + ("차지 %.2fs · 버프 지속 %.1fs (시전자 마커 무시)" % [DEFENSE_BUFF.CHARGE_TIME,
	DEFENSE_BUFF.BUFF_TIME])),
	"poison_tick": ("독 DoT tick — 잔류 가스만 (poison_splash 의 ambient 추출)\n" + ("지속 %.1fs · sfx=impact_poison · 시전자 마커 무시" % POISON_TICK.TICK_TIME)),
	"summon_burst": (("병사 소환 — callRing 반경 %.0f · pillar %.0fx%.0f\n" % [
		SUMMON_BURST.RING_MAX_R,
		SUMMON_BURST.PILLAR_W,
		SUMMON_BURST.PILLAR_H,
	]) + ("차지 %.2fs · pillar 지속 %.2fs (타겟 좌우 3슬롯 자동 spawn)" % [SUMMON_BURST.CHARGE_TIME,
	SUMMON_BURST.PILLAR_GROW + SUMMON_BURST.PILLAR_HOLD + SUMMON_BURST.PILLAR_FADE])),
	"power_up": (("힘 모으기 — aura %.0fx%.0f · streak %.0fx%.0f (8개)\n" % [
		POWER_UP.AURA_W,
		POWER_UP.AURA_H,
		POWER_UP.STREAK_W,
		POWER_UP.STREAK_H,
	]) + ("차지 %.2fs · hold %.2fs · fade %.2fs (시전자 마커 무시 — 타겟 위치 중심)" % [POWER_UP.CHARGE_TIME,
	POWER_UP.HOLD_TIME, POWER_UP.FADE_TIME])),
	"summon_circle": (("소환 — 외곽 마법진 반경 %.0f · pillar %.0fx%.0f\n" % [
		SUMMON_CIRCLE.CIRCLE_R,
		SUMMON_CIRCLE.PILLAR_W,
		SUMMON_CIRCLE.PILLAR_H,
	]) + ("채널 %.2fs · peak %.2fs · hold %.2fs · fade %.2fs (시전자 마커 무시 — 타겟 위치 발치)" % [
		SUMMON_CIRCLE.CHANNEL_TIME,
		SUMMON_CIRCLE.PEAK_DELAY,
		SUMMON_CIRCLE.HOLD_TIME,
		SUMMON_CIRCLE.FADE_TIME,
	])),
	"speed_buff": (("속도 버프 — chevron ring 반경 %.0f · orb offset %.0f\n" % [
		SPEED_BUFF.RING_RADIUS,
		SPEED_BUFF.ORB_OFFSET_Y,
	]) + ("차지 %.2fs · buff %.2fs · fade %.2fs (시전자 마커 무시 — 타겟 위치)" % [SPEED_BUFF.CHARGE_TIME,
	SPEED_BUFF.BUFF_TIME, SPEED_BUFF.FADE_TIME])),
	"slow_debuff": (("속도 감소 — goop %.0fx%.0f · 역chevron ring 반경 %.0f\n" % [
		SLOW_DEBUFF.GOOP_W,
		SLOW_DEBUFF.GOOP_H,
		SLOW_DEBUFF.RING_RADIUS,
	]) + ("차지 %.2fs · debuff %.2fs · fade %.2fs (시전자 마커 무시 — 타겟 위치 발치)" % [SLOW_DEBUFF.CHARGE_TIME,
	SLOW_DEBUFF.DEBUFF_TIME, SLOW_DEBUFF.FADE_TIME])),
	"target_marking": (("타겟 마킹 — reticle 반경 %.0f · bracket %.0fx%.0f\n" % [
		TARGET_MARKING.RETICLE_R,
		TARGET_MARKING.BRACKET_W,
		TARGET_MARKING.BRACKET_H,
	]) + ("차지 %.2fs · travel %.2fs · hold %.2fs · fade %.2fs (시전자→타겟 tracer + lock)" % [
		TARGET_MARKING.CHARGE_TIME,
		TARGET_MARKING.TRAVEL_TIME,
		TARGET_MARKING.HOLD_TIME,
		TARGET_MARKING.FADE_TIME,
	])),
	"mimic": (("메아리 반사 — source pulse 반경 %.0f · ripple %.2fs\n" % [
		MIMIC.SOURCE_R,
		MIMIC.RIPPLE_TIME,
	]) + ("채널 %.2fs · arc ramp %.2fs · peak %.2fs · hold %.2fs · fade %.2fs (시전자↔타겟 mirror arc)" % [
		MIMIC.CHANNEL_TIME,
		MIMIC.ARC_RAMP,
		MIMIC.PEAK_DELAY,
		MIMIC.HOLD_TIME,
		MIMIC.FADE_TIME,
	])),
	"sacrifice": (("자해 강화 — spiral 반경 %.0f · column %.0fx%.0f · sigil 반경 %.0f\n" % [
		SACRIFICE.SPIRAL_R,
		SACRIFICE.COLUMN_W,
		SACRIFICE.COLUMN_H,
		SACRIFICE.SIGIL_R,
	]) + ("차지 %.2fs · slash %.2fs · hold %.2fs · fade %.2fs (시전자 마커 무시 — 타겟 위치)" % [
		SACRIFICE.CHARGE_TIME,
		SACRIFICE.IMPACT_DELAY,
		SACRIFICE.HOLD_TIME,
		SACRIFICE.FADE_TIME,
	])),
	"counter_prepare": (("반사 준비 — shield %.0fx%.0f · ring 반경 %.0f · sigil 반경 %.0f\n" % [
		COUNTER_PREPARE.SHIELD_W,
		COUNTER_PREPARE.SHIELD_H,
		COUNTER_PREPARE.RING_RADIUS,
		COUNTER_PREPARE.SIGIL_R,
	]) + ("차지 %.2fs · assemble %.2fs · hold %.2fs · fade %.2fs (시전자 마커 무시 — 타겟 위치)" % [
		COUNTER_PREPARE.CHARGE_TIME,
		COUNTER_PREPARE.IMPACT_DELAY,
		COUNTER_PREPARE.HOLD_TIME,
		COUNTER_PREPARE.FADE_TIME,
	])),
	"steal_card": (("카드 빼앗기 — card %.0fx%.0f · mark 반경 %.0f · hook 반경 %.0f\n" % [
		STEAL_CARD.CARD_W,
		STEAL_CARD.CARD_H,
		STEAL_CARD.MARK_R,
		STEAL_CARD.HOOK_R,
	]) + ("mark %.2fs · flight %.2fs · catch %.2fs · hold %.2fs · fade %.2fs (caster=적, target=영웅)" % [
		STEAL_CARD.CHARGE_TIME,
		STEAL_CARD.FLIGHT_TIME,
		STEAL_CARD.IMPACT_DELAY,
		STEAL_CARD.HOLD_TIME,
		STEAL_CARD.FADE_TIME,
	])),
	"purge_status": (("디버프 정화 — core 반경 %.0f · ring %.0f · pillar %.0fx%.0f · halo %.0fx%.0f\n" % [
		PURGE_STATUS.CORE_R,
		PURGE_STATUS.RING_RADIUS,
		PURGE_STATUS.PILLAR_W,
		PURGE_STATUS.PILLAR_H,
		PURGE_STATUS.HALO_W,
		PURGE_STATUS.HALO_H,
	]) + ("차지 %.2fs · wave %.2fs · hold %.2fs · fade %.2fs (시전자 마커 무시 — 타겟 위치)" % [
		PURGE_STATUS.CHARGE_TIME,
		PURGE_STATUS.IMPACT_DELAY,
		PURGE_STATUS.HOLD_TIME,
		PURGE_STATUS.FADE_TIME,
	])),
	"morale_boost": (("사기 진작 — ring %.0f · sunburst ray %d × %.0f · flag %.0fx%.0f · sigil %.0f\n" % [
		MORALE_BOOST.RING_RADIUS,
		MORALE_BOOST.SUNBURST_RAYS,
		MORALE_BOOST.SUNBURST_R,
		MORALE_BOOST.FLAG_W,
		MORALE_BOOST.FLAG_H,
		MORALE_BOOST.SIGIL_R,
	]) + ("차지 %.2fs · trumpet %.2fs · hold %.2fs · fade %.2fs (시전자 마커 무시 — 타겟 위치)" % [
		MORALE_BOOST.CHARGE_TIME,
		MORALE_BOOST.IMPACT_DELAY,
		MORALE_BOOST.HOLD_TIME,
		MORALE_BOOST.FADE_TIME,
	])),
	"prepare": (("준비 (효과 없는 빈 턴) — orb 반경 %.0f · ring %.0f · glyph %.0f · wash %.0f\n" % [
		PREPARE.ORB_R,
		PREPARE.RING_RADIUS,
		PREPARE.GLYPH_R,
		PREPARE.WASH_R,
	]) + ("차지 %.2fs · brew %.2fs · fade %.2fs (절제된 차분 VFX, screen_effect emit X)" % [
		PREPARE.CHARGE_TIME,
		PREPARE.BREW_TIME,
		PREPARE.FADE_TIME,
	])),
	"boss_phase": (("보스 페이즈 전환 — ring %.0f · aura %.0f · core %.0f\n" % [
		BOSS_PHASE.RING_RADIUS,
		BOSS_PHASE.AURA_R,
		BOSS_PHASE.CORE_R,
	]) + ("build %.2fs · erupt %.2fs · hold %.2fs · fade %.2fs (큰 폭발 + 4겹 shockwave + 화면 flash·shake)" % [
		BOSS_PHASE.BUILD_TIME,
		BOSS_PHASE.IMPACT_DELAY,
		BOSS_PHASE.HOLD_TIME,
		BOSS_PHASE.FADE_TIME,
	])),
	"sig_hubris": (("그리스 휴브리스 — halo 반경 %.0f · rage ring %.0f · head offset %.0f\n" % [
		SIG_HUBRIS.HALO_R,
		SIG_HUBRIS.RAGE_R,
		SIG_HUBRIS.HEAD_OFFSET,
	]) + ("strike %.2fs · rage %.2fs · hold %.2fs · fade %.2fs (적 25+ 피해 → 황금 halo + zigzag 번개)" % [
		SIG_HUBRIS.IMPACT_DELAY,
		SIG_HUBRIS.RAGE_DELAY,
		SIG_HUBRIS.HOLD_TIME,
		SIG_HUBRIS.FADE_TIME,
	])),
	"sig_ragnarok": (("북유럽 라그나로크 — ember spawn 반경 %.0f (화면 broadcast)\n" % SIG_RAGNAROK.SPAWN_W) + ("impact %.2fs · hold %.2fs · fade %.2fs (HP 30%% 미만 → 바닥 ember 상승만)" % [
		SIG_RAGNAROK.IMPACT_DELAY,
		SIG_RAGNAROK.HOLD_TIME,
		SIG_RAGNAROK.FADE_TIME,
	])),
	"sig_karma": (("불교 인과응보 — lotus 반경 %.0f · ring %.0f · halo %.0f\n" % [
		SIG_KARMA.LOTUS_R,
		SIG_KARMA.RING_R,
		SIG_KARMA.HALO_R,
	]) + ("bloom %.2fs · rings %.2fs · beams %.2fs · hold %.2fs · fade %.2fs (시체→영웅 다중 빔)" % [
		SIG_KARMA.BLOOM_DELAY,
		SIG_KARMA.RINGS_DELAY,
		SIG_KARMA.BEAMS_DELAY,
		SIG_KARMA.HOLD_TIME,
		SIG_KARMA.FADE_TIME,
	])),
	"sig_yin_yang": (("도교 음양 — 태극 반경 %.0f · head offset %.0f\n" % [
		SIG_YIN_YANG.TAIJI_R,
		SIG_YIN_YANG.HEAD_OFFSET,
	]) + ("spin %.2fs · hold %.2fs · fade %.2fs (매 턴 발동 — 회전 태극 glyph, SFX 없음)" % [
		SIG_YIN_YANG.IMPACT_DELAY,
		SIG_YIN_YANG.HOLD_TIME,
		SIG_YIN_YANG.FADE_TIME,
	])),
	"sig_egyptian_curse": (("이집트 저주 — horus %.0fx%.0f · head offset %.0f\n" % [
		SIG_EGYPTIAN_CURSE.HORUS_W,
		SIG_EGYPTIAN_CURSE.HORUS_H,
		SIG_EGYPTIAN_CURSE.HEAD_OFFSET,
	]) + ("stamp %.2fs · hold %.2fs · fade %.2fs (모든 공격 적중 — 호루스 눈 + 상형문자)" % [
		SIG_EGYPTIAN_CURSE.STAMP_DELAY,
		SIG_EGYPTIAN_CURSE.HOLD_TIME,
		SIG_EGYPTIAN_CURSE.FADE_TIME,
	])),
	"sig_kekkai": (("일본 결계 — hex 반경 %.0f · ofuda %.0fx%.0f × 4 (NWSE)\n" % [
		SIG_KEKKAI.HEX_R,
		SIG_KEKKAI.OFUDA_W,
		SIG_KEKKAI.OFUDA_H,
	]) + ("ofuda %.2fs · barrier %.2fs · kanji %.2fs · hold %.2fs · fade %.2fs (매 5턴 — 4 부적 + 6각 결계)" % [
		SIG_KEKKAI.OFUDA_DELAY,
		SIG_KEKKAI.BARRIER_DELAY,
		SIG_KEKKAI.KANJI_DELAY,
		SIG_KEKKAI.HOLD_TIME,
		SIG_KEKKAI.FADE_TIME,
	])),
	"taunt": (("도발 — 빠른 shockwave 3중 · TAUNT word (타겟 위, offset Y %.0f) · 흡입 점선\n" % TAUNT_VFX.WORD_OFFSET_Y) + ("windup %.2fs · impact %.2fs · hold %.2fs · fade %.2fs (양방향 — 영웅↔적 도발 모두 동일 VFX)" % [
		TAUNT_VFX.WINDUP_TIME,
		TAUNT_VFX.IMPACT_DELAY,
		TAUNT_VFX.HOLD_TIME,
		TAUNT_VFX.FADE_TIME,
	])),
	"card_exhaust": (("카드 소진 — 카드 %.0fx%.0f · sweep %.2fs (위→아래 ember line + 잿불 + 회색 재)\n" % [
		CARD_EXHAUST.CARD_W,
		CARD_EXHAUST.CARD_H,
		CARD_EXHAUST.SWEEP_TIME,
	]) + ("impact %.2fs · hold %.2fs · fade %.2fs (preview 에선 더미 카드 표시 → fade out)" % [
		CARD_EXHAUST.IMPACT_DELAY,
		CARD_EXHAUST.HOLD_TIME,
		CARD_EXHAUST.FADE_TIME,
	])),
	"boss_death": (("보스 사망 — boss %.0fx%.0f · shock %.2fs · pillar %.2fs\n" % [
		BOSS_DEATH.BOSS_W,
		BOSS_DEATH.BOSS_H,
		BOSS_DEATH.SHOCK_TIME,
		BOSS_DEATH.PILLAR_TIME,
	]) + ("crack 0s → inhale %.2fs → impact %.2fs → crown %.2fs → slate %.2fs · hold %.2fs · fade %.2fs" % [
		BOSS_DEATH.INHALE_DELAY,
		BOSS_DEATH.IMPACT_DELAY,
		BOSS_DEATH.CROWN_DELAY,
		BOSS_DEATH.SLATE_DELAY,
		BOSS_DEATH.HOLD_TIME,
		BOSS_DEATH.FADE_TIME,
	])),
	"dispel": (("버프 제거 — hook %d가닥 · windup %.2fs · stagger %.2fs · travel %.2fs · shatter %.2fs · fade %.2fs\n" % [
		DISPEL.NUM_HOOKS,
		DISPEL.WINDUP_TIME,
		DISPEL.STAGGER,
		DISPEL.HOOK_TRAVEL,
		DISPEL.SHATTER_TIME,
		DISPEL.FADE_TIME,
	]) + "caster=적, target=영웅 — 빨간 hook tendril 이 황금 buff orb 부숨"),
	"form_change": (("폼 전환 — ring %.0f · halo %.0fx%.0f · pillar %.0fx%.0f · shock %.0f\n" % [
		FORM_CHANGE.RING_RADIUS,
		FORM_CHANGE.HALO_W,
		FORM_CHANGE.HALO_H,
		FORM_CHANGE.PILLAR_W,
		FORM_CHANGE.PILLAR_H,
		FORM_CHANGE.SHOCK_R,
	]) + ("charge %.2fs → pillar %.2fs → crack %.2fs → SHATTER → reveal %.2fs · hold %.2fs · fade %.2fs (시전자 마커 무시 — 타겟 위치)" % [
		FORM_CHANGE.CHARGE_TIME,
		FORM_CHANGE.PILLAR_DELAY,
		FORM_CHANGE.CRACK_DELAY,
		FORM_CHANGE.REVEAL_TIME,
		FORM_CHANGE.HOLD_TIME,
		FORM_CHANGE.FADE_TIME,
	])),
	"counter": (("카운터 — parry %.0f · shock %.0f · caster=영웅, target=적\n" % [
		COUNTER_VFX.PARRY_R,
		COUNTER_VFX.SHOCK_R,
	]) + ("parry %.2fs → streak → hit %.2fs · hold %.2fs · fade %.2fs (major = charge 보스 차지 무효 변형)" % [
		COUNTER_VFX.PARRY_DELAY,
		COUNTER_VFX.HIT_DELAY,
		COUNTER_VFX.HOLD_TIME,
		COUNTER_VFX.FADE_TIME,
	])),
	"counter_major": (("카운터 — parry %.0f · shock %.0f · caster=영웅, target=적\n" % [
		COUNTER_VFX.PARRY_R,
		COUNTER_VFX.SHOCK_R,
	]) + ("parry %.2fs → streak → hit %.2fs · hold %.2fs · fade %.2fs (major = charge 보스 차지 무효 변형)" % [
		COUNTER_VFX.PARRY_DELAY,
		COUNTER_VFX.HIT_DELAY,
		COUNTER_VFX.HOLD_TIME,
		COUNTER_VFX.FADE_TIME,
	])),
	"enthrall_aura": "반함 표시 — 머리 위로 커다란 하트가 %.1fs마다 솟음 (반함 해제 시 사라짐)"
			% ENTHRALL_AURA.SPAWN_INTERVAL,
}
