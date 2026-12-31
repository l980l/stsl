extends SceneTree

# 도트 이펙트 — 전투가 쓰는 이펙트를 실제 전투 화면에서 모두 재생해 끝까지 가는지, 켜고 끌 때 길이와 타격 시점이 같은지.
#   bash tools/run_live_balance_checks.sh run_pixel_fx

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const BEAMS := [
	"lightning",
	"ice",
	"fire",
	"poison",
	"acid_spray",
	"needle_sting",
	"bite_attack",
	"claw_attack",
	"projectile",
	"explosive",
	"blunt",
	"bullet",
	"holy_strike",
	"holy_slash",
	"holy_bolt",
	"holy_arrow",
	"holy_fire",
	"holy_blunt",
	"curse",
	"charm",
]

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


# 이름 → 재생 함수. 전투가 실제로 부르는 함수를 그대로 부른다 (h 영웅, e 적).
static func jobs(sc: Node) -> Dictionary:
	var hero_id: String = sc._hero_char_nodes.keys()[0]
	var h: Vector2 = sc._hero_char_nodes[hero_id].global_position
	var e: Vector2 = sc._enemy_char_nodes[0].global_position
	var foot := Vector2(0.0, sc.Layout.CHAR_FOOT_Y_OFFSET)
	var fx: Node = sc.effects
	var out := {}
	for dtype: String in BEAMS:
		out[dtype] = func() -> void: fx.fire(dtype, h, e, e + foot, null)
	for stype: String in ["weak", "vulnerable", "charm", "enthrall", "poison"]:
		out["debuff_" + stype] = func() -> void: fx.afflict(stype, h, e, e + foot)
	out["slash"] = func() -> void: fx.burst(e, "slash", false)
	out["default_hit"] = func() -> void: fx.burst(e, "", false)
	out["poison_tick"] = func() -> void: sc.reactions.on_poison_tick("enemy_0", 1)
	out["life_drain"] = func() -> void: sc.reactions.on_synergy_drain([hero_id], 1, 0)
	out["heal"] = func() -> void: fx.play("heal", h, h, h + foot)
	out["revive"] = func() -> void: fx.play("revive", h, h, h + foot)
	out["holy_buff"] = func() -> void: fx.play("holy_buff", h, h, h + foot)
	out["warrior_buff"] = func() -> void: fx.play("warrior_buff", h, h, h + foot)
	out["defense_buff"] = func() -> void: fx.play("block", h, h, h + foot)
	out["ward_dome"] = func() -> void: fx.play("ward", e, e, e + foot)
	out["summon_burst"] = func() -> void: sc.card_vfx.summon_soldiers(hero_id, h, 3)
	out["summon_circle"] = func() -> void: fx.play("summon_circle", e, e, e + foot)
	out["power_up"] = func() -> void: fx.play("charge_up", e, e, e + foot)
	out["speed_buff"] = func() -> void: fx.play("speed", h, h, h + foot)
	out["slow_debuff"] = func() -> void: fx.play("slow", e, e, e + foot)
	out["target_marking"] = func() -> void: fx.play("mark", e, h, h + foot)
	out["mimic"] = func() -> void: fx.play("mimic", e, h, h + foot)
	out["sacrifice"] = func() -> void: fx.play("sacrifice", e, e, e + foot)
	out["counter_prepare"] = func() -> void: fx.play("counter_prepare", e, e, e + foot)
	out["steal_card"] = func() -> void: fx.play("steal_card", e, h)
	out["purge_status"] = func() -> void: fx.play("purge", h, h, h + foot)
	out["dispel"] = func() -> void: fx.play("dispel", e, h)
	out["form_change"] = func() -> void: fx.play("form_change", e, e, e + foot)
	out["counter"] = func() -> void: sc.reactions.on_counter_triggered(hero_id, 0, false)
	out["counter_major"] = func() -> void: sc.reactions.on_counter_triggered(hero_id, 0, true)
	out["morale_boost"] = func() -> void: fx.play("morale", h, h, h + foot)
	out["prepare"] = func() -> void: fx.play("prepare", e, e, e + foot)
	out["taunt"] = func() -> void: fx.play("taunt", e, h, e + foot)
	out["boss_phase"] = func() -> void: fx.play_boss_phase(sc._enemy_char_nodes[0])
	out["monster_phase"] = func() -> void: fx.play("monster_phase", e, e + foot)
	out["boss_death"] = func() -> void: fx.play("boss_death", e, e, e + foot)
	out["death_dissolve"] = func() -> void: fx.play("death", e, e, e + foot)
	out["stun_stars"] = func() -> void: fx.play("stun", e, e)
	out["enthrall_aura"] = func() -> void:
		sc.auras.update("enthrall", "enemy_0", 1)
		sc.create_tween().tween_callback(
				sc.auras.update.bind("enthrall", "enemy_0", 0)
		).set_delay(1.2)
	for sig: String in ["hubris", "ragnarok", "karma", "yin_yang", "egyptian_curse", "kekkai"]:
		out["sig_" + sig] = func() -> void: sc.signatures.play(0, sig, hero_id)
	out["card_exhaust"] = func() -> void: fx.burn_card(sc._card_buttons[2])
	return out


func _run() -> void:
	if not ProjectSettings.globalize_path("user://").get_base_dir().get_file().begins_with("STSL-"):
		printerr("Use an isolated user directory (tools/run_live_balance_checks.sh).")
		quit(2)
		return
	AudioServer.set_bus_mute(0, true)
	root.get_node("DebugManager")._start_pixel_pilot(
			["satyr", "ice_wolf", "snake"], ["joan_of_arc", "cleopatra", "napoleon"]
	)
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.scene_file_path.ends_with("battle_scene.tscn"):
			break
	var sc: Node = current_scene
	for i in 900:  # 손패가 다 깔릴 때까지
		await process_frame
		if sc._card_buttons.size() > 2:
			break
	_check(sc._card_buttons.size() > 2, "손패가 깔렸다")
	await create_timer(1.0).timeout
	print("[PixelFx] 켠 채로 / 끈 채로 모두 재생")
	var on := await _play_all(sc)
	for i in 3:  # 노드가 사라진 다음 프레임에 겹이 정리된다
		await process_frame
	_check(
			sc.pixel_pass.fx._fx.is_empty() and sc.pixel_pass.fx._layers.all(
					func(l: Object) -> bool: return not l.show.visible
			),
			"모두 끝나면 이펙트 겹이 비고 숨는다"
	)
	_check(
			sc.pixel_pass.fx._layers.size() <= 6,
			"겹이 끝없이 늘지 않는다 (got %d)" % sc.pixel_pass.fx._layers.size()
	)
	PixelSprite.enabled = false
	sc.refresh_pixel_look()
	await create_timer(0.5).timeout  # 되돌릴 때 옛 일러스트를 불러오느라 멈춘 시간이 첫 이펙트에 섞이지 않게
	var layers: int = sc.pixel_pass.fx._layers.size()
	var off := await _play_all(sc)
	_check(
			not off["adopted"] and sc.pixel_pass.fx._layers.size() == layers,
			"끄면 옛 이펙트가 원래 자리에 그려진다"
	)
	for id: String in on["life"]:
		var a: float = on["life"][id]
		var b: float = off["life"][id]
		_check(
				a > 0.0 and b > 0.0 and absf(a - b) < 0.15,
				"%s — 끝까지 재생되고 길이가 같다 (켬 %.2f초, 끔 %.2f초)" % [id, a, b]
		)
		if on["hit"].has(id) or off["hit"].has(id):
			_check(
					absf(on["hit"].get(id, -9.0) - off["hit"].get(id, 9.0)) < 0.1,
					"%s — 타격 시점이 같다 (켬 %.2f초, 끔 %.2f초)" % [
						id,
						on["hit"].get(id, -9.0),
						off["hit"].get(id, 9.0),
					]
			)
	PixelSprite.enabled = true
	sc.refresh_pixel_look()
	_check_names()
	await _check_layers(sc)
	await _check_toasts(sc)
	print("Pixel fx: %d passed, %d failed" % [passed, failed])
	for player in root.get_node("AudioManager").find_children(
			"*", "AudioStreamPlayer", true, false
	):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	quit(1 if failed else 0)


# 한꺼번에 재생하고 이펙트마다 노드가 사라질 때까지의 시간과 타격 신호 시점을 잰다.
func _play_all(sc: Node) -> Dictionary:
	var life := {}
	var hit := {}
	var live := {}
	var clock := [0.0]
	var adopted := false
	var all := jobs(sc)
	for solo in [false, true]:  # 큰 반격은 시간을 늦추므로 따로 재생한다
		for id: String in all:
			if (id == "counter_major") != solo:
				continue
			var before: Array = sc.get_children() + sc.board.ui_layer.get_children()
			var start: float = clock[0]
			all[id].call()
			live[id] = (sc.get_children() + sc.board.ui_layer.get_children()).filter(
					func(n: Node) -> bool: return not before.has(n) and _is_fx(n)
			)
			life[id] = -1.0
			for n: Node in live[id]:
				if n.has_signal("screen_effect"):
					n.screen_effect.connect(func() -> void: hit[id] = hit.get(id, clock[0] - start))
			live[id] = {"nodes": live[id], "start": start}
			await process_frame
			clock[0] += root.get_process_delta_time()
		for i in 3000:
			await process_frame
			clock[0] += root.get_process_delta_time()
			adopted = adopted or not sc.pixel_pass.fx._fx.is_empty()
			for id: String in live.keys():
				if not live[id]["nodes"].is_empty() and live[id]["nodes"].all(
						func(n: Variant) -> bool: return not is_instance_valid(n)
				):
					life[id] = clock[0] - live[id]["start"]
					live.erase(id)
			if live.is_empty() or clock[0] > 12.0:
				break
	_check(
			live.is_empty() and sc.effects.active_count == 0,
			"남은 이펙트 노드가 없다 (남음 %s)" % str(live.keys())
	)
	_check(is_equal_approx(Engine.time_scale, 1.0), "시간 배율이 돌아왔다")
	return {"life": life, "hit": hit, "adopted": adopted}


static func _is_fx(n: Node) -> bool:
	var script: Script = n.get_script()
	return (
			script != null
			and (script.resource_path.contains("scenes/vfx/") or script.resource_path.contains(
					"BurstParticles2D"
			))
	)


# 이펙트는 이름으로 찾으므로, 전투 코드가 부르는 이름이 모두 표에 있어야 한다.
func _check_names() -> void:
	# 자동 로드가 뜬 뒤에 읽어야 하므로 preload 하지 않는다
	var known: Dictionary = load("res://scenes/battle/vfx/effect_catalog.gd").EFFECTS
	var call := RegEx.create_from_string('ffects\\.(?:make|play|play_at|play_then)\\("(\\w+)"')
	var used: Array = load("res://scenes/battle/vfx/intent_vfx.gd")._SELF_EFFECTS.values()
	used.append_array(["hubris", "yin_yang", "ragnarok", "ragnarok_quiet"])  # 시그니처 이름 그대로
	for folder: String in ["", "/vfx", "/feedback", "/hud", "/chips", "/board", "/hand", "/debug"]:
		var dir := "res://scenes/battle" + folder
		for file in DirAccess.get_files_at(dir):
			if file.get_extension() == "gd":
				for found in call.search_all(FileAccess.get_file_as_string(dir + "/" + file)):
					used.append(found.get_string(1))
	var missing := used.filter(func(kind: String) -> bool: return kind not in known)
	_check(used.size() > 30 and missing.is_empty(), "이펙트 이름이 모두 표에 있다 (빠짐 %s)" % [missing])


func _check_layers(sc: Node) -> void:
	print("[PixelFx] 겹 나누기와 되돌리기")
	var all := jobs(sc)
	var fx_layer: Node2D = sc.pixel_pass.fx
	all["defense_buff"].call()
	all["card_exhaust"].call()
	await process_frame
	await process_frame
	var shown: Array = fx_layer._layers.filter(func(l: Object) -> bool: return l.show.visible)
	var hero: Node2D = sc._hero_char_nodes.values()[0]
	_check(
			shown.any(func(l: Object) -> bool: return l.show.z_index == sc.Layout.Z_VFX),
			"이펙트는 캐릭터 위에 보인다"
	)
	_check(
			shown.any(func(l: Object) -> bool: return l.show.z_index < hero.z_index and not l.ui),
			"발밑 고리는 캐릭터 뒤에 보인다"
	)
	_check(
			shown.any(func(l: Object) -> bool: return l.ui and l.show.z_index == 1600),
			"카드 소각은 카드 위에 보인다"
	)
	PixelSprite.enabled = false
	await process_frame
	await process_frame
	_check(
			fx_layer._fx.is_empty() and fx_layer._layers.all(
					func(l: Object) -> bool: return not l.show.visible
			),
			"재생 도중에 꺼도 옛 이펙트로 돌아간다"
	)
	PixelSprite.enabled = true
	for i in 600:
		if sc.effects.active_count == 0:
			break
		await process_frame
	await create_timer(1.5).timeout


# 영웅을 확대해도 알림은 화면 가운데에 있고, 가운데 영웅의 이름·체력 막대를 가리지 않는다.
func _check_toasts(sc: Node) -> void:
	print("[PixelFx] 확대했을 때 알림 자리")
	var hero_id: String = root.get_node("BattleManager").get_current_hero_id()
	if hero_id == "":
		hero_id = sc._hero_char_nodes.keys()[0]
	sc.view.state = sc.view.State.HERO_FOCUS
	sc.camera.focus_hero(hero_id)
	await create_timer(1.0).timeout
	_check(sc.camera.zoom.x > 1.4, "확대됐다 (got %s)" % sc.camera.zoom)
	var name_top := INF
	for entry: Dictionary in sc._hero_nodes:
		if entry["hero_id"] == hero_id:
			name_top = (entry["name_lbl"].get_global_transform_with_canvas() * Vector2.ZERO).y
	sc.signatures.shown_this_turn.clear()
	var calls := {
		"신화 효과": func() -> void: sc.signatures.on_fired(0, "hubris"),
		"기절": func() -> void: sc._on_hero_turn_skipped(hero_id),
		"카드 빼앗김": func() -> void: sc.toasts.on_cards_exhausted(["A", "B"]),
	}
	for id: String in calls:
		var before: Array = sc.board.ui_layer.get_children()
		calls[id].call()
		await process_frame
		var added: Array = sc.board.ui_layer.get_children().filter(
				func(n: Node) -> bool: return n is Control and not before.has(n)
		)
		_check(added.size() == 1, "%s 알림이 UI 층에 하나 뜬다 (got %d)" % [id, added.size()])
		if added.size() == 1:
			var r: Rect2 = added[0].get_global_transform_with_canvas() * Rect2(
					Vector2.ZERO, added[0].size
			)
			_check(absf(
					r.get_center().x - 960.0
			) < 1.0 and r.position.y > 70.0 and r.end.y <= name_top,
				"%s 알림이 가운데, 배너와 이름 사이에 있다 (got %s, 이름 %.0f)" % [id, r, name_top])
			added[0].queue_free()
			await process_frame
