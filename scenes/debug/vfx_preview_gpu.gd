# scenes/debug/vfx_preview_gpu.gd
# GPU 하이브리드 VFX 프리뷰 — vfx_preview.gd 와 같은 패턴 (1:2 사각형, drag, 4-way, particle quality toggle)
# 단 신규 `*_gpu.gd` 5 개만 등록. 기존 vfx_preview.tscn 과 별개로 F6 실행해서 시각 비교.
extends "res://scenes/debug/vfx_preview_stage.gd"

# 같은 VFX 의 GPU/CPU 버전 페어 — 토글로 전환 비교
const VFX_PAIRS := [
	# Phase 1
	{
		"name": "warrior_buff",
		"gpu": "res://scenes/vfx/warrior_buff_gpu.gd",
		"cpu": "res://scenes/vfx/warrior_buff.gd",
	},
	{
		"name": "holy_buff",
		"gpu": "res://scenes/vfx/holy_buff_gpu.gd",
		"cpu": "res://scenes/vfx/holy_buff.gd",
	},
	{
		"name": "boss_death",
		"gpu": "res://scenes/vfx/boss_death_gpu.gd",
		"cpu": "res://scenes/vfx/boss_death.gd",
	},
	{
		"name": "sig_ragnarok",
		"gpu": "res://scenes/vfx/sig_ragnarok_gpu.gd",
		"cpu": "res://scenes/vfx/sig_ragnarok.gd",
	},
	{
		"name": "fire_blast",
		"gpu": "res://scenes/vfx/fire_blast_gpu.gd",
		"cpu": "res://scenes/vfx/fire_blast.gd",
	},
	# Phase 2 — 잔다르크 holy 공격 5종
	{
		"name": "holy_strike",
		"gpu": "res://scenes/vfx/holy_strike_gpu.gd",
		"cpu": "res://scenes/vfx/holy_strike.gd",
	},
	{
		"name": "holy_arrow",
		"gpu": "res://scenes/vfx/holy_arrow_gpu.gd",
		"cpu": "res://scenes/vfx/holy_arrow.gd",
	},
	{
		"name": "holy_fire",
		"gpu": "res://scenes/vfx/holy_fire_gpu.gd",
		"cpu": "res://scenes/vfx/holy_fire.gd",
	},
	{
		"name": "holy_slash",
		"gpu": "res://scenes/vfx/holy_slash_gpu.gd",
		"cpu": "res://scenes/vfx/holy_slash.gd",
	},
	{
		"name": "holy_blunt",
		"gpu": "res://scenes/vfx/holy_blunt_gpu.gd",
		"cpu": "res://scenes/vfx/holy_blunt.gd",
	},
	# Phase 3 — 일반 데미지 5종
	{
		"name": "lightning_beam",
		"gpu": "res://scenes/vfx/lightning_beam_gpu.gd",
		"cpu": "res://scenes/vfx/lightning_beam.gd",
	},
	{
		"name": "ice_shards",
		"gpu": "res://scenes/vfx/ice_shards_gpu.gd",
		"cpu": "res://scenes/vfx/ice_shards.gd",
	},
	{
		"name": "explosion_blast",
		"gpu": "res://scenes/vfx/explosion_blast_gpu.gd",
		"cpu": "res://scenes/vfx/explosion_blast.gd",
	},
	{
		"name": "blunt_smash",
		"gpu": "res://scenes/vfx/blunt_smash_gpu.gd",
		"cpu": "res://scenes/vfx/blunt_smash.gd",
	},
	{
		"name": "bullet_shot",
		"gpu": "res://scenes/vfx/bullet_shot_gpu.gd",
		"cpu": "res://scenes/vfx/bullet_shot.gd",
	},
	# Phase 4 — 시그너처 2 + 클레오 조종 3
	{
		"name": "sig_hubris",
		"gpu": "res://scenes/vfx/sig_hubris_gpu.gd",
		"cpu": "res://scenes/vfx/sig_hubris.gd",
	},
	{
		"name": "sig_karma",
		"gpu": "res://scenes/vfx/sig_karma_gpu.gd",
		"cpu": "res://scenes/vfx/sig_karma.gd",
	},
	{
		"name": "charm_kiss",
		"gpu": "res://scenes/vfx/charm_kiss_gpu.gd",
		"cpu": "res://scenes/vfx/charm_kiss.gd",
	},
	{
		"name": "poison_splash",
		"gpu": "res://scenes/vfx/poison_splash_gpu.gd",
		"cpu": "res://scenes/vfx/poison_splash.gd",
	},
	{
		"name": "infatuation",
		"gpu": "res://scenes/vfx/infatuation_gpu.gd",
		"cpu": "res://scenes/vfx/infatuation.gd",
	},
	# Phase 5 — 치유·소환·사기
	{
		"name": "heal_blessing",
		"gpu": "res://scenes/vfx/heal_blessing_gpu.gd",
		"cpu": "res://scenes/vfx/heal_blessing.gd",
	},
	{
		"name": "revive_blessing",
		"gpu": "res://scenes/vfx/revive_blessing_gpu.gd",
		"cpu": "res://scenes/vfx/revive_blessing.gd",
	},
	{
		"name": "summon_burst",
		"gpu": "res://scenes/vfx/summon_burst_gpu.gd",
		"cpu": "res://scenes/vfx/summon_burst.gd",
	},
	{
		"name": "summon_circle",
		"gpu": "res://scenes/vfx/summon_circle_gpu.gd",
		"cpu": "res://scenes/vfx/summon_circle.gd",
	},
	{
		"name": "morale_boost",
		"gpu": "res://scenes/vfx/morale_boost_gpu.gd",
		"cpu": "res://scenes/vfx/morale_boost.gd",
	},
	# Phase 6 — 면역·이동 조종
	{
		"name": "speed_buff",
		"gpu": "res://scenes/vfx/speed_buff_gpu.gd",
		"cpu": "res://scenes/vfx/speed_buff.gd",
	},
	{
		"name": "slow_debuff",
		"gpu": "res://scenes/vfx/slow_debuff_gpu.gd",
		"cpu": "res://scenes/vfx/slow_debuff.gd",
	},
	{
		"name": "purge_status",
		"gpu": "res://scenes/vfx/purge_status_gpu.gd",
		"cpu": "res://scenes/vfx/purge_status.gd",
	},
	{
		"name": "debuff_hex",
		"gpu": "res://scenes/vfx/debuff_hex_gpu.gd",
		"cpu": "res://scenes/vfx/debuff_hex.gd",
	},
	{
		"name": "target_marking",
		"gpu": "res://scenes/vfx/target_marking_gpu.gd",
		"cpu": "res://scenes/vfx/target_marking.gd",
	},
	# Phase 7 — 기타 (sig 3종은 폴리곤 only 라 mimic/sacrifice/power_up/steal_card/card_exhaust 로 대체)
	{"name": "mimic", "gpu": "res://scenes/vfx/mimic_gpu.gd", "cpu": "res://scenes/vfx/mimic.gd"},
	{
		"name": "sacrifice",
		"gpu": "res://scenes/vfx/sacrifice_gpu.gd",
		"cpu": "res://scenes/vfx/sacrifice.gd",
	},
	{
		"name": "power_up",
		"gpu": "res://scenes/vfx/power_up_gpu.gd",
		"cpu": "res://scenes/vfx/power_up.gd",
	},
	{
		"name": "steal_card",
		"gpu": "res://scenes/vfx/steal_card_gpu.gd",
		"cpu": "res://scenes/vfx/steal_card.gd",
	},
	{
		"name": "card_exhaust",
		"gpu": "res://scenes/vfx/card_exhaust_gpu.gd",
		"cpu": "res://scenes/vfx/card_exhaust.gd",
	},
	# Phase 8 — 실해·한택
	{
		"name": "arrow_shot",
		"gpu": "res://scenes/vfx/arrow_shot_gpu.gd",
		"cpu": "res://scenes/vfx/arrow_shot.gd",
	},
	# blood_spray 는 vel 방향 streak ↔ 원 동적 변화 → GPU 표준 파티클 불가, CPU 유지
	{
		"name": "boss_phase_changed",
		"gpu": "res://scenes/vfx/boss_phase_changed_gpu.gd",
		"cpu": "res://scenes/vfx/boss_phase_changed.gd",
	},
	{
		"name": "death_dissolve",
		"gpu": "res://scenes/vfx/death_dissolve_gpu.gd",
		"cpu": "res://scenes/vfx/death_dissolve.gd",
	},
	{
		"name": "poison_tick",
		"gpu": "res://scenes/vfx/poison_tick_gpu.gd",
		"cpu": "res://scenes/vfx/poison_tick.gd",
	},
	# Phase 9 — 하이브리드 추가 변환 (폴리곤 도형 CPU 유지 + 파티클 GPU)
	{
		"name": "dispel",
		"gpu": "res://scenes/vfx/dispel_gpu.gd",
		"cpu": "res://scenes/vfx/dispel.gd",
	},
	{
		"name": "form_change",
		"gpu": "res://scenes/vfx/form_change_gpu.gd",
		"cpu": "res://scenes/vfx/form_change.gd",
	},
	{
		"name": "counter",
		"gpu": "res://scenes/vfx/counter_gpu.gd",
		"cpu": "res://scenes/vfx/counter.gd",
	},
	{
		"name": "life_drain",
		"gpu": "res://scenes/vfx/life_drain_gpu.gd",
		"cpu": "res://scenes/vfx/life_drain.gd",
	},
	# Phase 10 — 신규 단독 GPU (CPU 베이스 없음 — cpu 모드/both 모드 무동작)
	{"name": "acid_spray", "gpu": "res://scenes/vfx/acid_spray_gpu.gd", "cpu": ""},
	# Phase 11 — needle_sting (CPU base + GPU 하이브리드)
	{
		"name": "needle_sting",
		"gpu": "res://scenes/vfx/needle_sting_gpu.gd",
		"cpu": "res://scenes/vfx/needle_sting.gd",
	},
	# Phase 12 — bite_attack
	{
		"name": "bite_attack",
		"gpu": "res://scenes/vfx/bite_attack_gpu.gd",
		"cpu": "res://scenes/vfx/bite_attack.gd",
	},
	# Phase 13 — claw_attack (GPU 단독 — CPU 베이스 없음)
	{"name": "claw_attack", "gpu": "res://scenes/vfx/claw_attack_gpu.gd", "cpu": ""},
	# Phase 14 — monster_phase_changed (GPU 단독, 일반 몬스터 페이즈 전환)
	{"name": "monster_phase", "gpu": "res://scenes/vfx/monster_phase_changed_gpu.gd", "cpu": ""},
	# Phase 15 — vulnerable_debuff (취약 — CPU base + GPU 하이브리드)
	{
		"name": "vulnerable_debuff",
		"gpu": "res://scenes/vfx/vulnerable_debuff_gpu.gd",
		"cpu": "res://scenes/vfx/vulnerable_debuff.gd",
	},
	# Phase 16 — weaken_debuff (약화 — CPU base + GPU 하이브리드)
	{
		"name": "weaken_debuff",
		"gpu": "res://scenes/vfx/weaken_debuff_gpu.gd",
		"cpu": "res://scenes/vfx/weaken_debuff.gd",
	},
]

# 타겟 위치 발치 anchor 만 쓰는 VFX
const _TARGET_ONLY_VFX := [
	"boss_death", "sig_ragnarok", "warrior_buff", "holy_buff", "power_up", "form_change",
	"monster_phase",
]
const _BOTH_X_OFFSET := 320.0  # both 모드 좌/우 offset

var _mode: String = "gpu"  # "gpu" or "cpu" — 토글로 전환
var _both_mode: bool = false  # true 면 한 번 클릭 시 GPU(좌) + CPU(우) 동시 spawn


func _ready() -> void:
	_actor_w = 115.0  # placeholder 80×80 × scale (1.44, 2.4)
	_selected = VFX_PAIRS[0]
	var panel := _build_panel(
		"GPU 하이브리드 VFX 프리뷰 — 버튼 선택 → 빈 곳 클릭으로 타겟 이동+재생 / [Space] 재생"
	)
	_add_mode_row(panel)
	var panel_w := get_viewport_rect().size.x - 48.0  # 패널 좌우 여백 제외한 가용 폭
	_add_vfx_grid(panel, panel_w)
	_add_auto_check(panel)
	_add_particle_row(panel)
	_add_compare_row(panel, panel_w)
	_finish_panel(panel)


func _add_mode_row(panel: Control) -> void:
	var label := _add_text(panel, "── 모드 (현재: GPU) ──", Color(1.0, 1.0, 0.6))
	var row := HBoxContainer.new()
	panel.add_child(row)
	for mode: String in ["gpu", "cpu"]:
		_add_button(row, mode.to_upper(), 120.0, func() -> void:
			_mode = mode
			label.text = "── 모드 (현재: %s) ──" % _mode.to_upper()
			_update_info())


func _add_vfx_grid(panel: Control, panel_w: float) -> void:
	var title := "── VFX (%d 종 — GPU/CPU 토글로 같은 위치 비교) ──" % VFX_PAIRS.size()
	_add_text(panel, title, Color(0.7, 1.0, 0.7))
	var grid := GridContainer.new()
	grid.columns = maxi(5, int(panel_w / 160.0))  # 버튼이 가로로 꽉 차게
	grid.custom_minimum_size = Vector2(panel_w, 0.0)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	panel.add_child(grid)
	for entry: Dictionary in VFX_PAIRS:
		var button := _add_button(grid, entry["name"], 120.0, _select_and_play.bind(entry))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # 셀(열) 가득 채움
		button.clip_text = true


# 4-way / Both 비교 토글 — 한 줄에 절반씩
func _add_compare_row(panel: Control, panel_w: float) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(panel_w, 0.0)
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	_add_compare_check(row).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_add_check(
		row,
		"Both 비교 (좌: GPU | 우: CPU 동시 spawn)",
		func(on: bool) -> void: _both_mode = on
	).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _update_info() -> void:
	var text := "선택: %s (모드: %s)\n" % [_selected["name"], _mode.to_upper()]
	text += "GPU 하이브리드 — 표준 파티클은 GPUParticles2D, 폴리곤 effect 는 CPU 유지.\n"
	text += "모드 토글로 같은 VFX 의 GPU/CPU 버전 비교 가능."
	var path: String = _selected[_mode]
	if path != "":
		var script: GDScript = load(path)
		if "IMPACT_DELAY" in script:
			text += "\n임팩트 시점: %.2fs" % script.IMPACT_DELAY
	_info.text = text


func _play(entry: Dictionary) -> void:
	# Both 비교 모드 — 4-way 무시. 좌 (GPU) / 우 (CPU) 동시 spawn. 임팩트 표시는 GPU 쪽만.
	if _both_mode:
		_spawn(entry, "gpu", -_BOTH_X_OFFSET, "%s [GPU]" % entry["name"], "GPU")
		_spawn(entry, "cpu", _BOTH_X_OFFSET, "", "CPU")
		return
	var marker := "%s [%s]" % [entry["name"], _mode.to_upper()]
	if not _compare_4way:
		_spawn(entry, _mode, 0.0, marker)
		return
	for pair: Array in _COMPARE:
		var pair_marker := "%s — 4way" % marker if pair[0] == 0.5 else ""
		_spawn(entry, _mode, pair[1], pair_marker, "x" + str(pair[0]), pair[0])


# marker가 비면 임팩트 표시 없이, label이 비면 타겟 위 라벨 없이 재생한다.
func _spawn(
	entry: Dictionary,
	mode: String,
	offset_x: float,
	marker: String,
	label: String = "",
	particle_scale: float = -1.0,
) -> void:
	if entry[mode] == "":
		return
	var fx := _add_fx(load(entry[mode]))
	if particle_scale > 0.0 and "_particle_scale_override" in fx:
		fx.set("_particle_scale_override", particle_scale)
	if marker != "":
		_watch_impact(fx, "IMPACT — %s" % marker)
	var to := _target_pos + Vector2(offset_x, 0.0)
	var from := to if entry["name"] in _TARGET_ONLY_VFX else _caster_pos + Vector2(offset_x, 0.0)
	if fx.has_method("set_ground_anchor"):
		fx.call("set_ground_anchor", _foot_pos(to))
	fx.call("play", from, to)
	if label != "":
		_spawn_compare_label(to, label)
