# scenes/debug/vfx_preview.gd
# VFX 프리뷰 디버그 씬 — 에디터에서 이 씬을 열고 F6로 실행. 게임 진입 없이 모든 VFX 반복 재생.
# 좌측 버튼으로 VFX 선택, 빈 곳 클릭 → 타겟 지점 이동+재생. 시전자/타겟 마커는 드래그 가능.
extends "res://scenes/debug/vfx_preview_stage.gd"

const VfxInfo := preload("res://scenes/debug/vfx_info.gd")
const BloodSpray := preload("res://scenes/vfx/blood_spray.gd")
const CardExhaust := preload("res://scenes/vfx/card_exhaust.gd")
const CardData := preload("res://resources/card_resource.gd")
const _CARD_SCENE := preload("res://scenes/card/card_scene_v2.tscn")

# kind: "impact"=피격 버스트(타겟 위치) / "self"=자기 버프 버스트 / "beam"=시전자→타겟 빔
# 현재버전 — 게임에서 실제 사용 중
const VFX_CURRENT := [
	{
		"name": "slash+blood",
		"kind": "impact",
		"path": "res://scenes/vfx/slash_particle.tscn",
		"with_blood": true,
	},
	{"name": "fire", "kind": "beam", "path": "res://scenes/vfx/fire_blast.gd"},
	{"name": "ice", "kind": "beam", "path": "res://scenes/vfx/ice_shards.gd"},
	{"name": "lightning_beam", "kind": "beam", "path": "res://scenes/vfx/lightning_beam.gd"},
	{"name": "debuff", "kind": "beam", "path": "res://scenes/vfx/debuff_hex.gd"},
	{"name": "charm", "kind": "beam", "path": "res://scenes/vfx/charm_kiss.gd"},
	{"name": "poison", "kind": "beam", "path": "res://scenes/vfx/poison_splash.gd"},
	{"name": "poison_tick", "kind": "beam", "path": "res://scenes/vfx/poison_tick.gd"},
	{"name": "death", "kind": "beam", "path": "res://scenes/vfx/death_dissolve.gd"},
	{"name": "revive", "kind": "beam", "path": "res://scenes/vfx/revive_blessing.gd"},
	{"name": "heal", "kind": "beam", "path": "res://scenes/vfx/heal_blessing.gd"},
	{"name": "blood", "kind": "beam", "path": "res://scenes/vfx/blood_spray.gd"},
	{"name": "arrow", "kind": "beam", "path": "res://scenes/vfx/arrow_shot.gd"},
	{"name": "explosion", "kind": "beam", "path": "res://scenes/vfx/explosion_blast.gd"},
	{"name": "blunt", "kind": "beam", "path": "res://scenes/vfx/blunt_smash.gd"},
	{"name": "stun", "kind": "beam", "path": "res://scenes/vfx/stun_stars.gd"},
	{"name": "bullet", "kind": "beam", "path": "res://scenes/vfx/bullet_shot.gd"},
	{"name": "holy_strike", "kind": "beam", "path": "res://scenes/vfx/holy_strike.gd"},
	{"name": "holy_slash", "kind": "beam", "path": "res://scenes/vfx/holy_slash.gd"},
	{"name": "holy_arrow", "kind": "beam", "path": "res://scenes/vfx/holy_arrow.gd"},
	{"name": "holy_fire", "kind": "beam", "path": "res://scenes/vfx/holy_fire.gd"},
	{"name": "holy_blunt", "kind": "beam", "path": "res://scenes/vfx/holy_blunt.gd"},
	{"name": "holy_buff", "kind": "beam", "path": "res://scenes/vfx/holy_buff.gd"},
	{"name": "warrior_buff", "kind": "beam", "path": "res://scenes/vfx/warrior_buff.gd"},
	{"name": "infatuation", "kind": "beam", "path": "res://scenes/vfx/infatuation.gd"},
	{"name": "defense_buff", "kind": "beam", "path": "res://scenes/vfx/defense_buff.gd"},
	{"name": "summon_burst", "kind": "beam", "path": "res://scenes/vfx/summon_burst.gd"},
	{"name": "power_up", "kind": "beam", "path": "res://scenes/vfx/power_up.gd"},
	{"name": "summon_circle", "kind": "beam", "path": "res://scenes/vfx/summon_circle.gd"},
	{"name": "speed_buff", "kind": "beam", "path": "res://scenes/vfx/speed_buff.gd"},
	{"name": "slow_debuff", "kind": "beam", "path": "res://scenes/vfx/slow_debuff.gd"},
	{"name": "target_marking", "kind": "beam", "path": "res://scenes/vfx/target_marking.gd"},
	{"name": "mimic", "kind": "beam", "path": "res://scenes/vfx/mimic.gd"},
	{"name": "sacrifice", "kind": "beam", "path": "res://scenes/vfx/sacrifice.gd"},
	{"name": "counter_prepare","kind": "beam", "path": "res://scenes/vfx/counter_prepare.gd"},
	{"name": "steal_card", "kind": "beam", "path": "res://scenes/vfx/steal_card.gd"},
	{"name": "purge_status", "kind": "beam", "path": "res://scenes/vfx/purge_status.gd"},
	{"name": "morale_boost", "kind": "beam", "path": "res://scenes/vfx/morale_boost.gd"},
	{"name": "prepare", "kind": "beam", "path": "res://scenes/vfx/prepare.gd"},
	{"name": "boss_phase", "kind": "beam", "path": "res://scenes/vfx/boss_phase_changed.gd"},
	{"name": "sig_hubris", "kind": "beam", "path": "res://scenes/vfx/sig_hubris.gd"},
	{"name": "sig_ragnarok", "kind": "beam", "path": "res://scenes/vfx/sig_ragnarok.gd"},
	{"name": "sig_karma", "kind": "beam", "path": "res://scenes/vfx/sig_karma.gd"},
	{"name": "sig_yin_yang", "kind": "beam", "path": "res://scenes/vfx/sig_yin_yang.gd"},
	{
		"name": "sig_egyptian_curse",
		"kind": "beam",
		"path": "res://scenes/vfx/sig_egyptian_curse.gd",
	},
	{"name": "sig_kekkai", "kind": "beam", "path": "res://scenes/vfx/sig_kekkai.gd"},
	{"name": "taunt", "kind": "beam", "path": "res://scenes/vfx/taunt.gd"},
	{"name": "card_exhaust", "kind": "beam", "path": "res://scenes/vfx/card_exhaust.gd"},
	{"name": "boss_death", "kind": "beam", "path": "res://scenes/vfx/boss_death.gd"},
	{"name": "dispel", "kind": "beam", "path": "res://scenes/vfx/dispel.gd"},
	{"name": "form_change", "kind": "beam", "path": "res://scenes/vfx/form_change.gd"},
	{"name": "counter", "kind": "beam", "path": "res://scenes/vfx/counter.gd"},
	{"name": "counter_major", "kind": "beam", "path": "res://scenes/vfx/counter.gd"},
	{"name": "enthrall_aura", "kind": "beam", "path": "res://scenes/vfx/enthrall_aura.gd"},
	{"name": "life_drain", "kind": "beam", "path": "res://scenes/vfx/life_drain.gd"},
	{"name": "acid_spray", "kind": "beam", "path": "res://scenes/vfx/acid_spray_gpu.gd"},
	{"name": "needle_sting", "kind": "beam", "path": "res://scenes/vfx/needle_sting.gd"},
	{"name": "bite_attack", "kind": "beam", "path": "res://scenes/vfx/bite_attack.gd"},
	{"name": "claw_attack", "kind": "beam", "path": "res://scenes/vfx/claw_attack_gpu.gd"},
	{
		"name": "monster_phase",
		"kind": "beam",
		"path": "res://scenes/vfx/monster_phase_changed_gpu.gd",
	},
]

# 구버전 — 더 이상 사용 X. 참조용으로 vfx_preview 에 표시.
const VFX_LEGACY := [
	{"name": "slash", "kind": "impact", "path": "res://scenes/vfx/slash_particle.tscn"},
	{"name": "projectile", "kind": "impact", "path": "res://scenes/vfx/projectile_particle.tscn"},
	{"name": "explosive", "kind": "impact", "path": "res://scenes/vfx/explosive_particle.tscn"},
	{"name": "curse", "kind": "impact", "path": "res://scenes/vfx/curse_particle.tscn"},
	{"name": "default", "kind": "impact", "path": "res://scenes/vfx/default_particle.tscn"},
	{"name": "block", "kind": "self", "path": "res://scenes/vfx/block_particle.tscn"},
]

# 시전자 마커를 무시하고 타겟 자리만 쓰는 것
const _TARGET_ONLY := [
	"power_up", "summon_circle", "speed_buff", "slow_debuff", "sacrifice", "counter_prepare",
	"purge_status", "morale_boost", "prepare", "boss_phase", "monster_phase", "sig_hubris",
	"sig_ragnarok", "sig_yin_yang", "sig_egyptian_curse", "sig_kekkai", "boss_death", "form_change",
]


func _ready() -> void:
	_selected = VFX_LEGACY.back()
	var panel := _build_panel("VFX 버튼 선택 → 빈 곳 클릭으로 타겟 이동+재생   /   [Space] 재생")
	_add_text(panel, "── 현재버전 ──", Color(0.7, 1.0, 0.7))
	_add_vfx_grid(panel, VFX_CURRENT, Color.WHITE)
	_add_text(panel, "── 구버전 (사용 X) ──", Color(0.7, 0.7, 0.7))
	_add_vfx_grid(panel, VFX_LEGACY, Color(0.75, 0.75, 0.75))
	_add_auto_check(panel)
	_add_particle_row(panel)
	_add_compare_check(panel)
	_finish_panel(panel)


func _add_vfx_grid(panel: Control, entries: Array, tint: Color) -> void:
	var grid := GridContainer.new()
	grid.columns = 15
	panel.add_child(grid)
	for entry: Dictionary in entries:
		var button := _add_button(grid, entry["name"], 105.0, _select_and_play.bind(entry))
		button.modulate = tint


func _update_info() -> void:
	var text := "선택: %s (%s)\n" % [_selected["name"], _selected["kind"]]
	text += VfxInfo.TEXTS.get(
		_selected["name"], "시전자 마커는 beam 전용 — impact/self는 타겟 위치에서 재생"
	)
	if _selected["kind"] == "beam":
		text += _script_info(load(_selected["path"]))
	_info.text = text


# 이펙트 스크립트에서 읽는 줄: 임팩트 시점(battle_manager 가 동기화에 사용)과 파티클 갯수 적용 여부
func _script_info(script: GDScript) -> String:
	var text := ""
	if "IMPACT_DELAY" in script:
		text += "\n⏱ 임팩트 시점: %.2fs (이때 데미지/SFX 적용)" % script.IMPACT_DELAY
	var scales := script.get_script_method_list().any(
		func(method: Dictionary) -> bool: return method["name"] == "_pcount"
	)
	if scales:
		text += "\n🎚 파티클 갯수 적용 ✓ — 현재 %s (x%s)" % [
			GameSettings.particle_key, str(GameSettings.particle_count_scale())
		]
	else:
		text += "\n🎚 파티클 갯수 미적용 (단일 spawn / 폴리곤 점)"
	return text


func _play(entry: Dictionary) -> void:
	match entry["kind"]:
		"beam" when _compare_4way:
			_play_beam_compare(entry)
		"beam" when entry["name"] == "card_exhaust":
			_play_card_exhaust(entry)
		"beam":
			_play_beam(entry)
		"impact" when _compare_4way:
			for pair: Array in _COMPARE:
				var spot := _target_pos + Vector2(pair[1], 0.0)
				_play_impact(entry, spot, pair[0])
				_spawn_compare_label(spot, "x" + str(pair[0]))
		"impact":
			_play_impact(entry, _target_pos)
		"self":
			var fx := _add_packed(entry, _target_pos)
			fx.call("burst")
			var shield := fx.get_node_or_null("ShieldIcon")
			if shield:
				shield.call("play_shield")


func _play_beam(entry: Dictionary) -> void:
	var fx := _add_fx(load(entry["path"]))
	_watch_impact(fx, _marker_text(entry["name"]))
	# 타겟을 중심으로 좌우 3 슬롯 자동 spawn (실제 게임에선 토큰 그리드 좌표)
	if entry["name"] == "summon_burst":
		fx.call("set_spawn_positions", [
			_target_pos + Vector2(-130.0, 0.0),
			_target_pos,
			_target_pos + Vector2(130.0, 0.0),
		])
	# counter VFX 의 major (charge 보스 무효) 변형
	if entry["name"] == "counter_major":
		fx.call("set_is_major", true)
	var from := _target_pos if entry["name"] in _TARGET_ONLY else _caster_pos
	_apply_ground_anchor(fx, entry["name"], from, _target_pos)
	fx.call("play", from, _target_pos)


# 4개 인스턴스 동시 spawn — 각 다른 _particle_scale_override + 화면 가로 4분할
func _play_beam_compare(entry: Dictionary) -> void:
	for pair: Array in _COMPARE:
		var fx := _add_fx(load(entry["path"]))
		if "_particle_scale_override" in fx:
			fx.set("_particle_scale_override", pair[0])
		var to := _target_pos + Vector2(pair[1], 0.0)
		var from := _caster_pos + Vector2(pair[1], 0.0)
		if entry["name"] in _TARGET_ONLY or entry["name"] == "taunt":
			from = to
		_apply_ground_anchor(fx, entry["name"], from, to)
		if pair[0] == 0.5:
			# x0.5 인스턴스만 임팩트 마커 (4개가 거의 동시 발동 — 라벨은 1개)
			_watch_impact(fx, _marker_text("%s — 4way" % entry["name"]))
		fx.call("play", from, to)
		_spawn_compare_label(to, "x" + str(pair[0]))


# 실제 게임 카드를 타겟 위치, VFX 위에 놓고 sweep 에 맞춰 지운다.
func _play_card_exhaust(entry: Dictionary) -> void:
	var fx := _add_fx(load(entry["path"]))
	_watch_impact(fx, _marker_text(entry["name"]))
	var dummy := _make_dummy_card(_target_pos)
	add_child(dummy)
	var card_size: Vector2 = dummy.size
	if card_size == Vector2.ZERO:
		card_size = Vector2(180.0, 250.0)
	dummy.position = _target_pos - card_size * 0.5
	if fx.has_method("set_card_size"):
		fx.call("set_card_size", card_size)
	fx.call("play", _target_pos, _target_pos)
	var tween := create_tween()
	tween.tween_interval(CardExhaust.IMPACT_DELAY)
	tween.tween_property(dummy, "modulate:a", 0.0, CardExhaust.SWEEP_TIME)
	tween.tween_callback(dummy.queue_free)


func _play_impact(entry: Dictionary, spot: Vector2, particle_scale: float = 1.0) -> void:
	var fx := _add_packed(entry, spot)
	if particle_scale != 1.0:
		_scale_packed_amounts(fx, particle_scale)
	var slash_rot := randf_range(0.0, TAU)
	if entry.get("with_blood", false):
		fx.rotation = slash_rot
		# battle_scene과 동일하게 slash는 피 분출을 베기 방향으로 추가 발동
		_add_fx(BloodSpray).call("play", spot, spot, slash_rot)
	elif entry["name"] == "slash":
		fx.rotation = slash_rot
	fx.call("burst")


func _add_packed(entry: Dictionary, spot: Vector2) -> Node2D:
	var fx: Node2D = (load(entry["path"]) as PackedScene).instantiate()
	if "autostart" in fx:
		fx.set("autostart", false)
	if "repeat" in fx:
		fx.set("repeat", false)
	add_child(fx)
	fx.global_position = spot
	return fx


func _scale_packed_amounts(node: Node, scale: float) -> void:
	if node is GPUParticles2D:
		(node as GPUParticles2D).amount = maxi(
				1, int(round((node as GPUParticles2D).amount * scale))
		)
	elif node is CPUParticles2D:
		(node as CPUParticles2D).amount = maxi(
				1, int(round((node as CPUParticles2D).amount * scale))
		)
	for child in node.get_children():
		_scale_packed_amounts(child, scale)


func _marker_text(vfx_name: String) -> String:
	return "💥 IMPACT — %s\n(데미지/SFX 적용 시점)" % vfx_name


func _apply_ground_anchor(
		fx: Node2D, vfx_name: String, c_center: Vector2, t_center: Vector2
) -> void:
	if fx.has_method("set_ground_anchors"):
		fx.set_ground_anchors(_foot_pos(c_center), _foot_pos(t_center))
		return
	if not fx.has_method("set_ground_anchor"):
		return
	var anchor: Vector2 = _foot_pos(c_center) if vfx_name == "taunt" else _foot_pos(t_center)
	fx.set_ground_anchor(anchor)


func _make_dummy_card(center: Vector2) -> Control:
	var card_res: Variant = CardData.new()
	card_res.card_name = "card.napoleon.strike"  # 번역 키 — 폴백으로 키 표시
	card_res.cost = 2
	card_res.card_type = CardData.CardType.ATTACK
	card_res.rarity = CardData.Rarity.RARE
	card_res.is_exhaust = true
	card_res.description = "EXHAUST 데모"
	card_res.owner_id = "napoleon"
	var card: Control = _CARD_SCENE.instantiate()
	card.setup(card_res, card.Mode.HAND)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 위치는 호출자에서 size 확인 후 재조정
	card.position = center
	return card
