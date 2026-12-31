# resources/effect_resource.gd
class_name EffectResource
extends Resource

const EffectText := preload("res://resources/effect_text.gd")

enum EffectType {
	DAMAGE,  # 피해
	BLOCK,  # 방어도
	APPLY_STATUS,  # 상태이상 부여 (status_type 참조)
	DRAW,  # 카드 드로우
	ENERGY,  # 에너지 획득
	SUMMON_TOKEN,  # 병사 토큰 소환
	CHARM,  # 매혹 부여
	HEAL,  # HP 회복
	GAIN_MORALE,  # 사기 +value (나폴레옹)
	CONSUME_MORALE,  # 사기 value 소모 → 피해 bonus_value
	POISON_BURST,  # 대상 독 스택만큼 즉시 피해 + 독 초기화
	COUNTER_BLOCK,  # 피해 = 현재 방어도 × (value / 100)
	BLOCK_ALL,  # 팀 전체 BLOCK value
	HEAL_ALL,  # 팀 전체 HP value 회복
	FORMATION_BLOCK,  # 생존 영웅 수 × value BLOCK
	COST_NEXT,  # 이번 턴 다음 카드 비용 -value
	CONDITIONAL_DMG,  # 조건 충족 시 bonus_value, 아니면 value 피해. status_type=조건키
	REVIVE,  # 사망한 아군 1명을 max_hp의 value% HP로 부활 (잔다르크)
	SACRIFICE_HP,  # 시전자 HP value만큼 즉시 소모 (방어도 무시). 순교 카드
	COST_ZERO_TURN,  # 이번 턴 남은 카드 비용 전부 0 (칭기즈칸 대칸의 명령)
	BLOCK_PER_CARDS_PLAYED,  # 이번 턴 카드 사용 횟수 × value BLOCK (칭기즈칸 만리 원정)
	ON_KILL_DRAW,  # 적 처치 시 DRAW n (칭기즈칸 붉은 지평선)
	PURGE_STATUS,  # 아군 디버프(POISON/WEAK/VULNERABLE) 제거. target=SINGLE/ALL
	PER_DRAW_DMG,  # 이번 턴 드로우 카드 수 × value 데미지 (칭기즈칸 사막 기마)
	DAMAGE_PER_BLOCK,  # caster 현재 BLOCK × value/100 데미지
	DAMAGE_PER_DEAD_ALLY,  # 사망 아군 수 × value 데미지
	DOUBLE_NEXT_DAMAGE,  # 다음 DAMAGE 효과 ×2 (power 슬롯 등록)
	DISCARD_PICK_DRAW,  # 핸드에서 1장 직접 선택 버림 → DRAW value장 + 에너지 +1
	MORALE_TO_BLOCK,  # caster morale × value BLOCK
	DAMAGE_PER_HAND_SIZE,  # 손패 1장당 value 데미지
	DAMAGE_PER_TOKEN,  # caster 살아있는 토큰 수 × value 데미지
	HEAL_PER_DEAD_ALLY,  # 사망 아군 수 × value HP 회복. target=SINGLE/ALL
	ENERGY_TO_DAMAGE,  # 남은 에너지 × value 데미지 + 에너지 소진
	STATUS_DOUBLE,  # 대상 적 weak/vulnerable/poison/charm 스택 ×2
	# power.sacrifice_bank 읽기 → (뱅크/100) × value dmg 또는 block (status_type="block")
	SACRIFICE_PAYOFF,
	CHARM_TO_DAMAGE,  # 대상 적 charm 스택 소비 → 스택당 bonus_value dmg
	MULTI_HIT_RANDOM,  # 랜덤 적에게 hit_count회 value 피해 (같은 적 반복 가능)
	DAMAGE_PER_STATUS_TYPE,  # 대상 적의 디버프 종류 수(weak/vuln/poison/charm) × value 피해
	DRAW_PER_ENTHRALL,  # 이 카드 사용 중 반함(enthrall) 발동 횟수 × value 드로우 (클레오 입맞춤)
	DAMAGE_PER_CHARMED_ENEMY,  # 현재 charm 스택 보유 적 수 × value 피해 (황금 왕좌)
	BUFF_SPEED,  # 영웅 speed +value, bonus_value 턴 일정 지속 (SELF/ALL_ALLIES/ALLY)
	DEBUFF_SPEED,  # 적 speed -value, bonus_value 턴 일정 지속 (SINGLE/ALL)
	MARK_ENEMY,  # 영웅이 적에게 마킹 — 적 status.marked_by 에 owner_id 추가. 모든 영웅 공격 치명타 확률 +30%.
	# 보스 CHARGE_UP + counter_window 활성 → 차지 무효 + stun. 그 외 → counter_pending 부여 (다음 공격 50% 반감 + 100%
	# 반사).
	COUNTER_REFLECT,
	DAMAGE_PER_TEAM_MORALE,  # 교차 영웅: 생존 영웅 전원의 사기 합산 × value 피해
	CONSUME_TEAM_MORALE,  # 교차 영웅: 생존 영웅 각자 value 사기 소모 → 소모 총량 × bonus_value 페이오프
	DAMAGE_PER_TEAM_TOKEN,  # 교차 영웅: 생존 영웅 전원의 토큰 합산 × value 피해
}

@export var effect_type: EffectType = EffectType.DAMAGE
@export var value: int = 0
@export var target: String = "SINGLE"  # SINGLE / ALL / SELF
# APPLY_STATUS 시 상태이상 종류: "poison","weak","vulnerable","taunt","strength"
@export var status_type: String = ""
@export var bonus_value: int = 0  # 조건부/추가 효과에 사용
@export var base_value: int = 0  # 0강 기준값. 강화 공식의 베이스.
@export var base_bonus_value: int = 0  # bonus_value의 0강 기준값.
@export var hit_count: int = 1  # DAMAGE 히트 횟수 (이도류, 징기스의 분노)
@export var condition: String = ""  # 빈 문자열=무조건 발동. "hand_size_0"등 조건 키 설정 시 조건 불충족이면 이 효과 스킵
# DAMAGE 계열 시각 타입. "" → slash fallback.
# slash/blunt/projectile/bullet/explosive/poison/curse/holy_strike/holy_slash/holy_bolt/holy_blunt/holy_fire
@export var damage_type: String = ""
@export var look: String = ""  # 겉모습만 다른 종류로 보일 때. 피해 계산(약점 등)은 damage_type 그대로다

# v3 카드 개편의 명시 강화와 자원 정산 계약.
# upgrade_* 가 -1이면 해당 필드는 강화해도 유지한다.
# rule_id 는 BattleManager가 카드별 특수 처리에 사용하는 안정 식별자다.
@export var upgrade_value: int = -1
@export var upgrade_bonus_value: int = -1
@export var upgrade_target: String = ""
@export var rule_id: String = ""
@export var rule_params: Dictionary = {}
@export var upgrade_rule_params: Dictionary = {}


func vfx_type() -> String:
	return look if look != "" else damage_type


# 적에게 날아가는 연출의 종류. 없으면 빈 문자열
func thrown() -> String:
	if damage_type != "":
		return vfx_type()
	match rule_id:
		"curse_weave":
			return "vulnerable"
		"marked_scout":
			return "mark"
		"purge_to_poison", "poison_by_debuff", "poison_existing_all_bonus":
			return "poison"
	match effect_type:
		EffectType.CHARM:
			return "charm"
		EffectType.MARK_ENEMY:
			return "mark"
		EffectType.APPLY_STATUS:
			if status_type == "duel_lock":
				return "mark"
			return (
					status_type
					if target != "SELF"
							and status_type in ["weak", "vulnerable", "poison", "enthrall"]
					else ""
			)
	return ""


func display_text(override_value: int = -1) -> String:
	return EffectText.of(self, override_value)


# 번역문은 "%d을"처럼 조사를 하나로 고정해 두었으므로, 숫자의 마지막 읽기
# (2·4·5·9로 끝나면 모음: 이·사·오·구)에 맞춰 을/를·이/가·은/는·과/와를 고른다.
# 조사 뒤가 공백·문장부호·끝일 때만 바꿔 "2이상" 같은 낱말은 건드리지 않는다.
static func fix_korean_number_particles(text: String) -> String:
	var re := RegEx.new()
	re.compile("(\\d)(을|를|이|가|은|는|과|와)(?=[\\s.,)\\]]|$)")
	var pairs := {"을": "를", "이": "가", "은": "는", "과": "와"}
	var out := ""
	var last := 0
	for m in re.search_all(text):
		var digit := m.get_string(1)
		var particle := m.get_string(2)
		var consonant_form: String = particle if pairs.has(particle) else pairs.find_key(particle)
		var vowel_end := digit in ["2", "4", "5", "9"]
		out += text.substr(
				last, m.get_start() - last
		) + digit + (pairs[consonant_form] if vowel_end else consonant_form)
		last = m.get_end()
	return out + text.substr(last)
