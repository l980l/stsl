# 몬스터 장치 만들기

장치 하나 = 이 폴더의 `<id>.gd` 하나. `extends RefCounted`, **정적 함수만**, `class_name` 없음. 등록표는 없다. 파일이 있으면 붙고, 없으면 조용히 건너뛴다.
모든 훅의 모양은 `tests/fixtures/mech_probe.gd`, 검사 예시는 `tests/run_monster_foundation.gd` 에 있다. 디스패처는 `autoload/enemy_mechanic_system.gd`.

```gdscript
extends RefCounted
const ID := "sig_greek"

static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.target != me or ev.is_poison or ev.amount < bm._combat_literal(150):
		return
	bm._apply_status_to_enemy(me, "strength", bm._combat_literal(10))
	bm.mech_notify("enemy_%d" % me)
```

## 붙이기

- **명시**: 적 팩토리에서 `e.mechanics.append({"id": "petrify_gaze", "n_stacks": 3, "amt_break": 150})`. 읽을 때는 `bm.mech_params(me, ID)`.
- **암시**(적 데이터를 보고 저절로): `charge_break`(CHARGE_UP 이 있음), `card_thief`(카드 빼앗기가 있음), `stance_readout`(`turn_modes`), `time_limit_readout`(`time_limit_turns > 0`), `sig_greek`·`sig_daoist`·`sig_japanese`·`sig_buddhist`(그 신화이고 `signatures_enabled`). 단말마·카드 카운터 행동도 훑는다.
- **전역**(전투마다 한 번, `me = -1`): `hero_weakness`, `shared_mark`.
- 같은 id 를 명시하면 암시를 덮는다. 끄려면 `{"id": "charge_break", "off": true}`.
- 전역 장치를 적에 명시로도 붙일 수 있다. 그러면 `me = -1` 과 `me = 적 번호` 로 따로 불리고 상태도 따로다.
- **깃발**: 장치 파일에 `const FLAGS := ["no_mark_crit"]` 를 적으면, 그 장치가 전역이거나 살아 있는 적에 붙어 있는 동안 `EnemyMechanics.has_flag(bm, "no_mark_crit")` 가 true. 기본 규칙이 읽는 깃발은 지금 하나: `no_mark_crit` = 표식 찍힌 영웅을 적이 때릴 때의 치명타 확률 증가를 끈다(영웅이 적에게 찍는 표식은 그대로).
- 매개변수 이름: `amt_` = 옛 단위(×10) 체력류 정수, 전투에 들어갈 때 한 번 나뉜다. `pct_` = 퍼센트, `n_` = 횟수·턴, 둘은 그대로다. 막·엘리트 배율은 `amt_` 를 키우지 않으니 체력에 비례해야 하면 `pct_`.
- 코드 안의 체력류 상수는 `bm._combat_literal(150)`(지금 수치 15, 옛 수치 150).

## 사건 훅 — `static func <이름>(bm, me, ev)`

모두 선택이고 동기다(`await` 금지). 받는 쪽: **주인** = 사건 당사자 적의 장치만, **모두** = 전역 → 살아 있는 적(번호 순서).

| 훅 | 때 | ev | 받는 쪽 |
|---|---|---|---|
| `on_attach` | 전투 준비 끝(첫 차례 순서를 정하기 전), 소환 직후 | `spawned` | 주인. 전역은 전투 준비 때 한 번만 |
| `enemy_turn_start` | 적 차례 시작(약점 무작위 고르기·옛 시그니처 뒤, 취약 감소·독 앞). 기절·매혹된 차례에도 온다 | | 주인 |
| `before_intent` | 행동 하나 직전. 충전 뒤 행동 하나하나·단말마·카드 카운터 행동도 지난다 | `intent`(바꿔 넣을 수 있음) | 주인. `true` = 기본 행동 건너뜀 |
| `special` | `status_type` 이 `mech:<id>[:<arg>]` 인 SPECIAL | `intent`, `arg` | 그 id 파일(적에게 안 붙어 있어도 됨) |
| `enemy_outgoing` | 공격 피해 계산. 공격 행동 하나에 한 번(전체 공격이어도). 의도 숫자를 그릴 때도 `preview: true` 로 온다(충전 뒤 행동마다) | `ctx`, `intent`, `preview` | 주인. `ctx.out_pct`·`flat`·`mitigation` 을 고친다 |
| `enemy_incoming` | 적이 맞기 직전. **독은 오지 않는다** | `ctx`, `damage_type`, `source_hero`, `is_crit`, `card`(이 피해를 주는 카드. 병사·반사처럼 카드가 아니면 `null`), `cancel` | 주인. `ev.cancel = true` = 피해 0. `ctx` 는 취약·방어 태세(×0.5)가 이어서 붙는 바로 그 계산이다 |
| `enemy_damaged` | 방어를 뺀 피해가 1 이상 들어간 뒤(독 포함) | `target`, `amount`(방어를 뺀 피해, 남은 체력을 넘길 수 있음), `hp_lost`(실제로 줄어든 체력), `damage_type`, `source_hero`, `is_poison`, `card`(`enemy_incoming` 과 같다. 독이면 `null`), `hp_left` | 모두 |
| `enemy_lethal` | 체력 0 이 된 순간 | `source_hero` | 주인. `true` = 죽지 않음 |
| `enemy_death` | 죽은 뒤, 표식·도발 정리 앞 | `dead`, `source_hero` | 모두 + 죽은 적 |
| `enemy_turn_end` | 적 차례 끝, 의도 순번을 넘긴 뒤·라운드 기록을 비우기 앞. 여기서 `bm._enemy_intent_index[me]` 를 고치면 그것이 다음 의도다 | `acted`(기절·매혹이면 false) | 주인 |
| `hero_incoming` | 영웅이 맞기 직전 | `hero_id`, `ctx`, `damage_type`, `from_enemy`(없으면 −1), `is_crit` | 모두. `ctx.in_pct`·`mitigation` |
| `hero_damaged` | 영웅이 맞은 뒤(다 막아 0 이어도 온다. 독은 오지 않는다) | `hero_id`, `amount`, `absorbed`, `damage_type`, `from_enemy` | 모두 |
| `card_played` | 카드를 낸 직후, 효과 앞 | `card`, `owner_id`, `target` | 모두 |
| `cards_stolen` | 카드를 빼앗은 직후 | `cards` | 주인 |
| `hero_turn_start` | 카드를 뽑은 뒤, 기절 확인 앞(기절한 영웅의 차례에도 온다) | `hero_id` | 모두 |
| `hero_turn_end` | 영웅 차례 끝, 상태 감소 앞 | `hero_id` | 모두 |
| `battle_end` | 승패가 정해진 순간, 빼앗긴 카드를 돌려주기 앞 | `won` | 모두 + 죽은 적 |

## 화면 — `battle_scene.gd` 는 고치지 않는다

- `readouts(bm, me) -> Array`: 적 상태 줄의 칩. `hero_readouts(bm, me, hero_id) -> Array`: 영웅 상태 줄의 칩(전역·모든 적의 장치에 묻는다. 자기 일이 아니면 `[]`).
  칩: `{"icon": "status:vulnerable", "text": "12", "tip_key": "mech.x.tip", "tip_args": [12], "color": Color, "gray": 0.6}`. 모두 선택. `text` 는 번역하지 않고 그대로 그린다(숫자·기호용, 말이 필요하면 `tip_key`). `icon` 은 `status:`·`intent:`·`signature:`·`ui:` + `assets/pixel/icons/<종류>/` 의 파일 이름(예: `ui:lock_icon`·`ui:clock`·`status:death_rattle`·`intent:charge_up`·`intent:stun`). 없는 이름이면 그림 없이 글자만 나온다. `gray`(0~1)는 적 칩에서만, 살아 있는 동안 캐릭터를 회색으로.
- `intent_info(bm, me, ev{index, intent}) -> Dictionary`: `{"icon", "number", "label_key", "label_args", "tip_key", "tip_args"}` 가운데 **적은 것만** 바뀌고 나머지는 원래 표시. `number < 0` = 숫자 없음. `{"hidden": true}` = 의도를 가린다(다른 답보다 먼저. `tip_key` 가 없으면 기본 문구). 모두에게 묻으니 `ev.index != me` 를 꼭 확인한다.
- `describe(enemy, params) -> Dictionary`: 도감용 `{"name_key", "desc_key", "desc_args"}`. 전투 밖이라 `bm` 이 없다. 상수는 `CombatScale.amount()`.
- 위 답이 달라질 때마다 `bm.mech_notify("enemy_3" / hero_id / "")`. 적은 체력 막대·방어·의도·상태 줄을 모두 다시 그리고, 영웅은 **상태 줄만** 다시 그린다(장치가 `_hero_block` 을 직접 바꿨으면 `bm.hero_block_gained.emit(hero_id, 변화량)` 도 부른다). 알림은 `bm.mech_toast.emit(me, "mech.x.toast", [값], "status:stun")`.
- 문구는 자기 묶음의 `resources/translations/strings_mon_<묶음>.csv` 에. **줄이 하나도 없는 CSV 는 `.translation` 이 만들어지지 않아서** `mon.<묶음>._v` 줄을 넣어 두었다. 지우지 말 것.

## 도우미

`mech_state(me, ID)`·`mech_hero_state(hero_id, ID)`(고칠 수 있는 Dictionary, 새 전투에서 비워짐), `mech_params`, `mech_has`, `mech_has_global`, `mech_break_charge(idx, 기절 턴)`, `mech_is_charging`, `mech_remove_enemy(idx, 이유)`(죽음이 아닌 퇴장. 화면 전체를 다시 그리는 알림까지 낸다), `mech_spawn(적) -> 번호 / −1`, `mech_damage_round(idx[, hero_id])`(그 적의 지난 차례가 끝난 뒤 줄어든 체력), `mech_damage_total(idx) -> {hero_id: 피해, "": 주인 없는 피해}`.

## 조심할 것

- **적 자리는 6개이고 죽은 적·떠난 적도 자리를 차지한다.** `mech_spawn` 은 자리가 없으면 −1. 기존 SUMMON 행동은 상한을 확인하지 않으니(7번째는 화면 자리가 없다) 소환·호위를 겹칠 때 직접 센다.
- `mech_remove_enemy` 는 같은 줄에서 승리 판정까지 한다. 부른 뒤에는 `bm.is_battle_active` 를 확인하고 이어 간다. 자기 차례 도중(`enemy_turn_start`·`before_intent`·`enemy_turn_end`)에 자기 자신을 내보내도 되고, 그 뒤의 행동은 `before_intent` 의 답과 상관없이 취소된다. 소환과 함께 할 때는 `mech_spawn` 을 먼저 부른다(마지막 적이 먼저 떠나면 이긴 것이 된다).
- `before_intent` 가 `true` 면 기본 VFX(`intent_vfx_charge_start`)도 나가지 않는다. 보여 줄 것은 장치가 낸다.
- `enemy_lethal` 이 `true` 를 돌려주기 전에 체력을 정한다. 정하지 않으면 1이다. 언제나 살아남는 적을 만들지 말 것(횟수를 상태에 적는다).
- `enemy_damaged` 안에서 다시 피해를 주면 그 피해로도 불린다. 되돌아오는 고리를 만들지 말 것.
- 피해 기록(`mech_damage_*`)은 실제로 줄어든 체력만 센다. 기존 `damage_taken` 은 넘친 피해까지 세니 섞어 쓰지 않는다.
- 카드 피해의 주인과 카드는 기반이 효과를 넣을 때마다 적어 준다(`ev.source_hero`·`ev.card`). 연출이 끝나기 전에 다음 카드나 차례로 넘어갈 수 있으니 `_thorns_attacker`·`attack_card_resolving`·`_current_actor_id` 같은 전역값으로 카드를 짐작하지 말 것.
- 영웅이 부활하면 `mech_hero_state` 가 모두 비워진다(상태 이상·방어와 같다). 남아야 하는 값은 적 쪽(`mech_state`)에 둔다.
- `husk`(허물)는 동료 회복을 받으면 체력이 1 을 넘는다. 회복하는 적과 같은 조우에 넣지 말 것(지금 조우에는 없다).
- 피해의 주인: `source_owner` → 카드·병사·반사 → 지금 차례인 영웅 → 없음. 독은 마지막에 독을 건 영웅. 장치가 영웅 차례에 "주인 없는 피해"를 주려면 앞뒤로 `bm._mech_source_hint = bm.MECH_NO_SOURCE` 를 넣고 되돌린다.
- 카드에 적힌 예상 피해와 "사망 예정" 표시는 `enemy_incoming` 을 모른다(무적·방어 태세도 원래 반영하지 않는다).
- 장치 상태를 `_enemy_status`/`_hero_status` 에 두어야 하면 키를 `mech_` 로 시작한다. `weakness_` 상태는 `hero_weakness` 파일이 생기는 순간 기본 아이콘 줄에서 빠진다.
- `sig_*` 파일을 만드는 커밋에서 `enemy_signature_system.gd` 의 옛 분기를 지운다. 안 그러면 둘 다 돈다. 설명 문구의 값은 같은 파일의 `desc_args`·`SMALL_TEXT` 에서 고친다.
- 골드·덱처럼 전투 밖에 남는 것은 `battle_end` 에서만 바꾼다. 플레이어 입력을 기다리지 않는다.
- 씬 트리 없는 테스트에서 기절이 2 이상인 적의 차례를 돌리면 기존 코드의 타이머 때문에 오류가 난다. 1씩 건다.
- 도트 글꼴에는 지금까지 쓴 글자만 들어 있다. 처음 쓰는 한자·가나가 있으면 `run_pixel_art` 가 "굵은 글꼴에 없는 글자"로 실패한다(예: 일본어 隠). 글꼴을 고치지 말고 다른 말로 쓴다.
- 새 `.gd` 나 CSV 를 만든 뒤에는 가져오기(import)를 한 번 돌린다.
