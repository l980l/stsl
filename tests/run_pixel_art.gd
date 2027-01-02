extends SceneTree

# 픽셀 그림 — 시트 표와 그림이 맞는지, 동작 우선순위, 실제 전투 화면에서 HP 묶음·겨눔 표시·옛 그림 되돌리기.
# 전투 화면은 자동 로드를 이름으로 쓰므로 test_runner 가 아니라 따로 돈다:
#   bash tools/run_live_balance_checks.sh run_pixel_art

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const MOTIONS := ["idle", "attack", "cast", "hurt", "death", "buff", "debuff"]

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


func _run() -> void:
	if not ProjectSettings.globalize_path("user://").get_base_dir().get_file().begins_with("STSL-"):
		printerr("Use an isolated user directory (tools/run_live_balance_checks.sh).")
		quit(2)
		return
	AudioServer.set_bus_mute(0, true)
	_check_sheets()
	_check_icons()
	_check_motion_rules()
	_check_foe_poses()
	await _check_motions()
	_check_saved_run()
	await _check_illustrations()
	await _check_small_text()
	_check_bold_titles()
	await _check_battle()
	print("Pixel art: %d passed, %d failed" % [passed, failed])
	# 전투 음악이 재생 중인 채로 끝나면 재생 객체가 종료 때 남는다 (run_rest_revive 와 같은 정리).
	for player in root.get_node("AudioManager").find_children(
			"*", "AudioStreamPlayer", true, false
	):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	quit(1 if failed else 0)


func _check_sheets() -> void:
	print("[PixelArt] 시트 표와 그림")
	var no_sheet: Array = HeroRegistry.all_hero_ids().filter(
			func(id: String) -> bool: return not PixelSprite.has(id)
	)
	_check(no_sheet.is_empty(), "영웅 모두 픽셀 시트가 있다 (빠짐 %s)" % str(no_sheet))
	var arts := Array(
			ResourceLoader.list_directory("res://assets/art/enemies/")
	).filter(func(f: String) -> bool: return f.get_extension() == "png")
	var no_art: Array = arts.filter(
			func(f: String) -> bool: return not PixelSprite.has(f.get_basename())
	)
	_check(
			arts.size() > 200 and no_art.is_empty(),
			"적 그림 %d장(단계 포함)이 모두 픽셀 시트를 가진다 (빠짐 %s)" % [arts.size(), str(no_art)]
	)
	for id: String in PixelSprite.SHEETS:
		var m: Dictionary = PixelSprite.SHEETS[id]
		var img := Image.load_from_file(
				ProjectSettings.globalize_path("res://assets/pixel/characters/%s.png" % id)
		)
		var cell := Rect2i(0, 0, m["w"], m["h"])
		var empty: Array = []
		var moves: Image = null
		for anim: String in m["anims"]:
			var a: Dictionary = m["anims"][anim]
			for i in a["holds"].size():
				var at := Rect2i(
						i * cell.size.x, a.get("row", 0) * cell.size.y, cell.size.x, cell.size.y
				)
				var from := img
				if a.has("frames"):  # 따로 짠 동작
					if moves == null:
						moves = Image.load_from_file(
								ProjectSettings.globalize_path(
										"res://assets/pixel/moves/%s.png" % id
								)
						)
					from = moves
					at = Rect2i(
							a["frames"][i][0],
							a["frames"][i][1],
							a["frames"][i][2],
							a["frames"][i][3]
					)
				if (
						not Rect2i(Vector2i.ZERO, from.get_size()).encloses(at)
						or from.get_region(at).is_invisible()
				):
					empty.append("%s:%d" % [anim, i])
		_check(empty.is_empty(), "%s — 모든 프레임이 시트 안에 있고 비어 있지 않다 (got %s)" % [id, str(empty)])
		if id.begins_with("soldier_"):
			continue  # 병사는 동작이 다르다 (run_soldiers)
		_check(
				MOTIONS.all(
						func(k: String) -> bool: return m["anims"].has(k)
				) and m["anims"]["idle"]["loop"],
				"%s — 일곱 동작이 있고 대기만 되풀이한다" % id
		)
		var face := Rect2i(
				m["root"][0] + m["face"][0], m["root"][1] + m["face"][1], m["face"][2], m["face"][2]
		)
		_check(cell.encloses(face), "%s — 얼굴 칸이 첫 프레임 안에 있다" % id)


func _check_icons() -> void:
	print("[PixelArt] 아이콘")
	var icons: Node = root.get_node("IconUtils")
	var tex: Texture2D = icons.get_relic_icon("relic.hourglass.name")
	_check(icons.is_pixel_icon(tex), "모래시계 렐릭은 픽셀 아이콘을 쓴다")
	var plain: Array = RelicCatalog.get_all_relics().map(
			func(r: Resource) -> String: return r.relic_name
	).filter(
			func(n: String) -> bool: return not icons.is_pixel_icon(icons.get_relic_icon(n)))
	_check(plain.is_empty(), "얻을 수 있는 렐릭은 모두 픽셀 아이콘이 있다 (빠짐 %s)" % str(plain))
	_check(
			icons.get_relic_icon(
					"relic.sacred_scroll_1.name"
			) == icons.get_relic_icon("relic.sacred_scroll.name"),
			"변형 렐릭은 원래 렐릭의 픽셀 아이콘을 쓴다"
	)
	_check_icon_files(icons)
	var rect := TextureRect.new()
	rect.texture = tex
	icons.fit_icon(rect, 28.0, 48.0)
	_check(
			rect.custom_minimum_size == Vector2(48, 48),
			"전투·지도의 렐릭 줄에서는 2배(48)로 놓인다 (got %s)" % rect.custom_minimum_size
	)
	icons.fit_icon(rect, 60.0, 48.0)
	_check(rect.custom_minimum_size == Vector2(48, 48), "상점 원 안에서는 2배(48)로 놓인다")
	rect.free()
	var cell := Control.new()
	var holder := Control.new()
	holder.size = Vector2(100, 100)
	cell.add_child(holder)
	root.add_child(cell)
	cell.set_meta("holder", holder)
	cell.set_meta("relic_name", "relic.hourglass.name")
	cell.set_meta("owned", true)
	cell.set_meta("realized", false)
	var tab: RefCounted = load("res://scenes/ui/codex/codex_relic_tab.gd").new()
	tab.realize(cell)
	_check(
			holder.get_child(0).get_rect() == Rect2(14, 14, 72, 72),
			"도감 칸 한가운데에 3배(72)로 놓인다 (got %s)" % holder.get_child(0).get_rect()
	)
	cell.free()
	PixelSprite.enabled = false
	var kept: Array = [icons.get_relic_icon(
			"relic.hourglass.name"
	), icons.get_status_icon("poison"), icons.get_power_icon("power.block_per_turn"),
			icons.get_intent_named("warning"), icons.get_signature_icon("karma"),
			icons.get_toast_icon("victory"), icons.get_room_icon(0),
			icons.get_synergy_icon("synergy.joan_yi.name"), icons.get_energy_icon(),
			icons.get_counter_icon(), icons.get_ui_icon("icons/deck-fan")]
	for t in 3:
		kept.append(icons.get_card_type_icon(t))
	_check(
			kept.all(func(t: Texture2D) -> bool: return t != null and not icons.is_pixel_icon(t)),
			"끄면 모든 종류가 옛 아이콘으로 돌아간다"
	)
	var lbl := Label.new()
	root.add_child(lbl)
	icons.set_gold_text(lbl, 75)
	_check(lbl.text == "⛬ 75g", "끄면 금화 표시가 옛 글자로 돌아간다 (got %s)" % lbl.text)
	PixelSprite.enabled = true
	icons.set_gold_text(lbl, 75)
	_check(
			lbl.text.replace("\u00a0", "") == "75g" and lbl.get_meta("icon_marks").size() == 1,
			"켜면 금화가 도트 그림으로 나온다 (got %s)" % lbl.text
	)
	lbl.free()
	PixelSprite.enabled = true


# 픽셀 아이콘 파일이 종류마다 정한 크기이고, 이름이 같은 옛 아이콘이 있다 (이름이 틀리면 조용히 옛 그림이 나온다)
func _check_icon_files(icons: Node) -> void:
	var sides := {
		"relic": 24,
		"synergy": 24,
		"status": 12,
		"intent": 16,
		"signature": 16,
		"map": 18,
		"toast": 48,
	}
	var bad: Array = []
	for kind: String in sides:
		for f in ResourceLoader.list_directory(icons.PIXEL_DIR + kind):
			var tex: Texture2D = load(icons.PIXEL_DIR + kind + "/" + f)
			if (
					tex.get_size() != Vector2.ONE * sides[kind]
					or not ResourceLoader.exists(
							"res://assets/art/ui/%s/%s.svg" % [kind, f.get_basename()]
					)
			):
				bad.append(kind + "/" + f)
	_check(bad.is_empty(), "아이콘 크기와 이름이 맞다 (틀림 %s)" % str(bad))
	var missing: Array = []
	for at in 18:
		for st in [
			"",
			"strength",
			"block",
			"speed_bonus",
			"weak",
			"vulnerable",
			"poison",
			"charm",
			"speed_penalty",
			"stun",
			"silence",
		]:
			var tex: Texture2D = icons.get_intent_icon_for(
					{"action_type": at, "status_type": st, "target": 3}
			)
			if not icons.is_pixel_icon(tex):
				missing.append("의도 %d %s" % [at, st])
	for f in ResourceLoader.list_directory("res://assets/art/ui/status/"):
		var key := f.get_basename()
		if (
				not key.begins_with("sig_")
				and key not in ["power_heal_per_turn", "power_sacrifice_bank"]
				and not icons.is_pixel_icon(icons.get_status_icon(key))
		):
			missing.append("상태 " + key)
	for room in 6:
		if not icons.is_pixel_icon(icons.get_room_icon(room)):
			missing.append("방 %d" % room)
	for st in ["", "strength", "block"]:
		for at in [0, 1, 2, 6]:
			if not icons.is_pixel_icon(
					icons.get_intent_icon_for({"action_type": at, "status_type": st, "target": 0})
			):
				missing.append("한 명 의도 %d %s" % [at, st])
	for n in ["warning", "dead"]:
		if not icons.is_pixel_icon(icons.get_intent_named(n)):
			missing.append("의도 " + n)
	for n in ["poison_dmg", "counter_pending", "duel_lock"]:
		if not icons.is_pixel_icon(icons.get_status_icon(n)):
			missing.append("상태 " + n)
	for n in ["hubris", "ragnarok", "karma", "kekkai", "egyptian_curse", "yin_yang"]:
		if not icons.is_pixel_icon(icons.get_signature_icon(n)):
			missing.append("시그니처 " + n)
	for n in ["victory", "defeat"]:
		if not icons.is_pixel_icon(icons.get_toast_icon(n)):
			missing.append("토스트 " + n)
	for t in 3:
		if not icons.is_pixel_icon(icons.get_card_type_icon(t)):
			missing.append("카드 종류 %d" % t)
	for n in [
		"icons/deck-fan",
		"icons/end-turn-skip",
		"hud/energy",
		"clock",
		"lock_icon",
		"back_arrow",
		"arrow_chevron",
		"icon_codex",
		"icon_settings",
		"chapter1_crest",
		"chapter2_crest",
		"gold",
		"block",
		"check",
		"svc_heal",
		"svc_remove",
		"svc_upgrade",
	]:
		if not icons.is_pixel_icon(icons.get_ui_icon(n)):
			missing.append("화면 " + n)
	# 코드가 쓰는 시너지·지속 효과 이름을 그대로 모아, 옛 그림이 있는 것은 모두 도트 그림도 있어야 한다
	var names := RegEx.create_from_string("synergy\\.\\w+\\.name|power\\.[a-z_]+")
	var used := {}
	for path in _scripts("res://autoload") + _scripts("res://resources"):
		for m in names.search_all(FileAccess.get_file_as_string(path)):
			used[m.get_string()] = true
	_check(
			used.keys().filter(
					func(k: String) -> bool: return k.begins_with("synergy")
			).size() >= 15,
			"시너지 15가지를 모두 살핀다"
	)
	for k: String in used:
		if k.begins_with("synergy"):
			if not icons.is_pixel_icon(icons.get_synergy_icon(k)):
				missing.append(k)
		elif (
				k != "power.sacrifice_bank"
				and icons.get_power_icon(k) != null
				and not icons.is_pixel_icon(icons.get_power_icon(k))
		):
			missing.append(k)
	for f in ResourceLoader.list_directory("res://assets/art/scenes/"):
		if f.begins_with("rest_") and not ResourceLoader.exists("res://assets/pixel/bg/" + f):
			missing.append("휴식처 " + f)
	_check(
			missing.is_empty(),
			"의도·상태·방·시너지·시그니처·토스트·카드 종류·화면 그림마다 픽셀 아이콘이 있다 (빠짐 %s)" % str(missing)
	)

	# 전투 밖 화면의 입자는 도트 처리를 거치지 않으므로 새로 생기면 여기서 걸린다
	var loose: Array = _scripts("res://scenes").filter(func(p: String) -> bool:
		if (
				p.contains("/battle/")
				or p.contains("/vfx/")
				or p.contains("/debug/")
				or p.ends_with("weather_particles.gd")
		):
			return false
		var code := FileAccess.get_file_as_string(p)
		return code.contains("Particles2D") or code.contains("scenes/vfx/"))
	_check(loose.is_empty(), "전투 밖 화면에는 도트 처리를 안 거치는 이펙트가 없다 (got %s)" % str(loose))


func _scripts(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gd":
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + d))
	return out


func _enemy(id: String) -> Node2D:
	var node: Node2D = load("res://characters/enemies/enemy_placeholder.tscn").instantiate()
	node.scale = Vector2(-1.44, 2.4)
	root.add_child(node)
	node.set_enemy_id(id)
	return node


func _check_illustrations() -> void:
	print("[PixelArt] 카드·이벤트 그림")
	var scene: PackedScene = load("res://scenes/card/card_scene_v2.tscn")
	var cards: Array = load("res://resources/card_catalog.gd").get_all_cards()
	var missing: Array = []
	var card: Control = scene.instantiate()
	root.add_child(card)
	for c in cards:
		card.setup(c, 1)
		if (
				card._art_texture == null
				or card._art_texture.get_size() != Vector2(472, 394)
				or not card._art_texture.get_image().has_mipmaps()
		):
			missing.append(c.card_name)
	_check(
			cards.size() > 200 and missing.is_empty(),
			"카드 %d장이 모두 원본 일러스트를 쓴다 (빠짐 %s)" % [cards.size(), missing]
	)
	# 상점·손패·고르기·올린 카드: 그림이 틀의 칸을 채우고 부드럽게 줄어든다
	for k: float in [1.0 / 1.4, 1.0, 1.0714, 1.4]:
		card.scale = Vector2.ONE * k
		for i in 4:
			await process_frame
		var art: TextureRect = card._art_rect
		var shown: Vector2 = art.size * art.get_global_transform().get_scale()
		_check(
				shown.distance_to(Vector2(168, 140 - card._face.lift) * k) < 1.5
						and art.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
				"%.2f배 카드의 그림이 칸을 채운다 (%s)" % [k, shown]
		)
	card.scale = Vector2.ONE
	PixelSprite.enabled = false
	card.dress_pixel()
	_check(card._art_rect.size.is_equal_approx(Vector2(168, 140)), "도트를 꺼도 카드 그림 칸은 그대로다")
	PixelSprite.enabled = true
	card.dress_pixel()
	card.queue_free()
	var Illustration: Variant = load("res://scenes/event/event_scene.gd").Illustration
	var seen := {}
	for act: String in ["act1", "act2", "act3", "buddhist", "daoist", "japanese"]:
		for e in load("res://resources/events/events_%s.gd" % act).build_pool():
			seen[String(e.event_name).split(".")[2]] = true
	var off: Array = []
	for id: String in seen:
		var pic: TextureRect = Illustration.new()
		pic.id = id
		pic.dress_pixel()
		if pic.texture == null or pic.texture.get_size() != Vector2(880, 340):
			off.append(id)
		pic.free()
	_check(
			seen.size() >= 60 and off.is_empty(),
			"이벤트 %d개가 모두 도트 그림을 쓴다 (빠짐 %s)" % [seen.size(), off]
	)


# 자세 그림을 바꿔 끼우는 몬스터: 가까이 치는 공격은 달려들고, 날아가는 공격은 내민 손이나 입에서 나간다
func _check_foe_poses() -> void:
	var pick: GDScript = load("res://characters/motion_pick.gd")
	var foes: Array = PixelSprite.SHEETS.keys().filter(
			func(id: String) -> bool: return PixelSprite.SHEETS[id]["anims"].has("throw")
	)
	var drawn := DirAccess.get_files_at("res://tools/pixel/cut/poses") as Array
	drawn = drawn.filter(
			func(f: String) -> bool: return f.ends_with("_wind.webp") and f.split("_")[0] in [
				"greek",
				"norse",
				"egyptian",
				"daoist",
				"buddhist",
				"japanese",
			]
	)
	var all: Array = PixelSprite.SHEETS.keys().filter(
			func(id: String) -> bool: return id.split("_")[0] in [
				"greek",
				"norse",
				"egyptian",
				"daoist",
				"buddhist",
				"japanese",
			]
	)
	var undrawn: Array = all.filter(
			func(id: String) -> bool: return not (id + "_wind.webp") in drawn or not id in foes
	)
	_check(
			all.size() == 237 and drawn.size() == 237 and undrawn.is_empty(),
			"몬스터 237장 모두 자세 그림과 새 동작을 쓴다 (%d장, 빠짐 %s)" % [all.size(), undrawn]
	)
	for id: String in [
		"greek_hades",
		"greek_hades_p1",
		"greek_charon",
		"greek_centaur",
		"greek_medusa",
	]:
		_check(
				PixelSprite.SHEETS[id]["anims"].values().all(
						func(a: Dictionary) -> bool: return not a.has("go")
				),
				"%s 은 달려들지 않는다" % id
		)
	var bad: Array = foes.filter(func(id: String) -> bool:
		var a: Dictionary = PixelSprite.SHEETS[id]["anims"]
		return not (["throw", "throw_strong", "hex"].all(
				func(k: String) -> bool: return a[k].has("tip") and a[k]["tip"][1] < 0
		) and a.has("strong")))
	_check(bad.is_empty(), "모두 내쏘는 자리와 강한 공격이 있다 (빠짐 %s)" % str(bad))
	_check(
			pick._attack("greek_hydra", "acid_spray", false) == "throw"
					and pick._attack("greek_hydra", "bite_attack", true) == "strong",
			"산은 내뿜고 물 때는 달려든다"
	)
	var node := _enemy("enemy.greek.minotaur")
	node.scale.x = -absf(node.scale.x)
	node.global_position = Vector2(1400, 500)
	node.play_pixel("attack", 0.4, false, Vector2(500, 520))
	var px: Sprite2D = node.pixel
	px._process(0.45)
	_check(
			px.rushed().x < -400.0 and absf(px.rushed().y - 20.0) < 3.0,
			"미노타우로스가 왼쪽의 영웅 앞까지 달려간다 (got %s)" % px.rushed()
	)
	node.play_pixel("throw")
	_check(
			px.tip().x < node.global_position.x and px.tip().y < node.global_position.y + 102.0,
			"내쏘는 자리는 영웅 쪽이다 (got %s)" % px.tip()
	)
	node.free()


# 숨을 몇 번 쉬면 대기 변화가 한 번 나오고, 맞으면 바로 그친다
func _check_fidget() -> void:
	var still := PixelSprite.SHEETS.keys().filter(
			func(id: String) -> bool:
				return (
						not id.begins_with("soldier_")
						and not PixelSprite.SHEETS[id]["anims"].has("fidget")
				)
	)
	_check(still.is_empty(), "영웅과 몬스터 모두 대기 변화가 있다 (빠짐: %s)" % ", ".join(still))
	var node := _enemy("enemy.greek.minotaur")
	var px: Sprite2D = node.pixel
	var waited := 0.0
	while px._anim == "idle" and waited < 30.0:
		px._process(0.02)
		waited += 0.02
	_check(
			px._anim == "fidget" and waited > 3.0 and waited < 13.0,
			"숨을 몇 번 쉬면 대기 변화가 나온다 (%.1f초, got %s)" % [waited, px._anim]
	)
	node.play_pixel("hurt")
	_check(px._anim == "hurt", "대기 변화 중에 맞으면 움찔한다")
	px._process(1.0)
	px.play("fidget")
	while px._anim == "fidget":
		px._process(0.02)
	_check(px._anim == "idle" and px._frame == 0, "대기 변화가 끝나면 숨쉬기로 이어진다")
	node.free()


func _check_motion_rules() -> void:
	print("[PixelArt] 동작 우선순위")
	var node := _enemy("enemy.greek.satyr")
	var px: Sprite2D = node.pixel
	_check(px != null and px.global_scale.abs().is_equal_approx(Vector2(2, 2)), "점 하나가 화면 2픽셀 정사각형")
	node.play_pixel("attack")
	node.play_pixel("hurt")
	_check(px._anim == "attack", "공격하는 중에 맞아도 공격을 마친다")
	px._process(5.0)
	_check(px._anim == "idle", "한 번짜리 동작이 끝나면 대기로 돌아온다 (got %s)" % px._anim)
	node.play_pixel("hurt")
	_check(px._anim == "hurt", "대기 중에 맞으면 움찔한다")
	node.play_pixel("debuff")
	_check(px._anim == "hurt", "움찔하는 동안 디버프가 걸리면 먼저 움찔함을 마친다")
	while px._anim == "hurt":
		px._process(0.02)
	_check(px._anim == "debuff", "마치면 디버프 동작이 이어진다 (got %s)" % px._anim)
	while px._anim == "debuff":
		px._process(0.02)
	_check(px._anim == "idle", "디버프 동작이 끝나면 대기로 돌아온다")
	node.play_pixel("cast")
	node.play_pixel("buff")
	node.play_pixel("death")
	px._process(9.0)
	node.play_pixel("hurt")
	node.play_pixel("attack")
	_check(
			px._anim == "death" and px._frame == px._meta["anims"]["death"]["holds"].size() - 1,
			"쓰러지면 마지막 자세로 남고 다른 동작을 받지 않는다"
	)
	node.play_pixel("idle")
	_check(px._anim == "idle" and px.is_processing(), "되살아나면 다시 움직인다")
	_check_fidget()
	node.swap_to_phase(1)
	_check(
			node.pixel != null and node._illust_sprite == null,
			"단계 시트가 없으면 직전 모습을 지킨다 (옛 그림이 겹치지 않는다)"
	)
	node.free()
	node = _enemy("enemy.greek.no_such_enemy")
	node.play_pixel("attack")
	_check(node.pixel == null, "시트가 없는 적은 동작 호출을 무시한다")
	node.free()


# 시범 전투는 연습 판이다. 이기면 맵에서 save(), 지면 clear_save() 가 불리는데 둘 다 하던 판의 저장을 건드리면 안 된다.
func _check_saved_run() -> void:
	print("[PixelArt] 저장된 판")
	var gm := root.get_node("GameManager")
	var sm := root.get_node("SaveManager")
	var pm := root.get_node("ProgressManager")
	gm.start_run("yi_sun_sin")
	sm.save()
	var saved := FileAccess.get_file_as_string(sm.SAVE_PATH)
	var runs: int = pm.run_count
	gm.start_run("napoleon", 1, true)
	sm.save()
	_check(
			saved != "" and FileAccess.get_file_as_string(sm.SAVE_PATH) == saved,
			"연습 판은 저장된 판을 덮어쓰지 않는다"
	)
	sm.clear_save()
	_check(sm.has_save(), "연습 판은 저장된 판을 지우지 않는다")
	_check(pm.run_count == runs, "연습 판은 판 횟수로 세지 않는다")
	gm.start_run("cleopatra")
	sm.save()
	_check(FileAccess.get_file_as_string(sm.SAVE_PATH) != saved, "연습 판 뒤의 보통 판은 저장된다")
	sm.clear_save()
	_check(not sm.has_save(), "보통 판은 저장을 지울 수 있다")


func _check_battle() -> void:
	print("[PixelArt] 전투 화면")
	root.get_node("DebugManager")._start_pixel_pilot(["satyr", "snake"])
	_check(root.get_node("GameManager").practice_run, "시범 전투는 연습 판으로 시작한다")
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.scene_file_path.ends_with("battle_scene.tscn"):
			break
	var sc: Node = current_scene
	for i in 5:
		await process_frame
	var entry: Dictionary = sc._enemy_nodes[0]
	var node: Node2D = sc._enemy_char_nodes[0]
	var body := Rect2(node.position + node.pixel.box().position, node.pixel.box().size)
	var brackets: Control = entry["panel"].get_meta("brackets")
	_check(
			entry["base_positions"]["status_box"].y + 26.0 <= body.position.y + 0.01,
			"이름·HP·상태 줄이 뿔 위에 있다"
	)
	_check(Rect2(entry["btn"].position, entry["btn"].size).encloses(body), "클릭 칸이 몸 전체를 덮는다")
	_check(not entry["frame"].visible and not brackets.visible, "픽셀 캐릭터는 액자와 모서리 표시 없이 선다")
	sc.drag.SlotBrackets.start_glow(entry["panel"], Color.RED)
	_check(
			brackets.visible and Rect2(
					entry["panel"].position + brackets.position, brackets.size
			).encloses(body),
			"카드로 겨누면 모서리 표시가 몸을 감싼다"
	)
	sc.drag.SlotBrackets.stop_glow(entry["panel"])
	_check(not brackets.visible, "겨눔이 끝나면 모서리 표시가 사라진다")
	var with_pixel: Dictionary = entry["base_positions"].duplicate()
	PixelSprite.enabled = false
	sc.refresh_pixel_look()
	_check(
			node.pixel == null
					and node._illust_sprite.visible
					and entry["frame"].visible
					and brackets.visible,
			"끄면 액자 속 일러스트로 돌아간다"
	)
	_check(
			entry["base_positions"]["panel"] == entry["panel"].position
					and entry["btn"].size == entry["panel"].size,
			"끄면 이름·HP·클릭 칸이 제자리로 돌아간다"
	)
	PixelSprite.enabled = true
	sc.refresh_pixel_look()
	_check(entry["base_positions"] == with_pixel, "다시 켜면 올린 높이가 처음과 같다")
	var home: Vector2 = entry["base_positions"]["panel"]
	var labels_at := func(screen: Vector2) -> Dictionary:
		return {"base_positions": {"panel": home + (screen - Vector2(
			960, 540
	)) / sc.camera.HERO_ZOOM}}
	_check(
			sc.sidebar.is_label_covered(labels_at.call(Vector2(1560, 150)), home, 1),
			"확대했을 때 오른쪽 목록 밑에 깔리는 적 이름은 목록으로 보낸다"
	)
	_check(
			not sc.sidebar.is_label_covered(labels_at.call(Vector2(1560, 200)), home, 1)
					and not sc.sidebar.is_label_covered(labels_at.call(Vector2(900, 150)), home, 1),
			"목록과 떨어진 적 이름은 제자리에 둔다"
	)
	_check(
			sc.sidebar.is_label_covered(labels_at.call(Vector2(900, 150)), home, 4),
			"목록이 왼쪽으로 길어지면 그 밑에 깔리는 이름도 보낸다"
	)
	var slash: Resource = load("res://resources/card_catalog.gd").get_all_cards().filter(
			func(c: Resource) -> bool: return c.owner_id == "napoleon" and load(
					"res://characters/motion_pick.gd"
			).for_card(
					"napoleon", c, root.get_node("BattleManager").card_vfx_steps(c, 0)
			) == "attack"
	)[0]
	var hero: Node2D = sc._hero_char_nodes["napoleon"]
	for i in [0, 1]:
		root.get_node(
				"BattleManager"
		).vfx_steps = root.get_node("BattleManager").card_vfx_steps(slash, i)
		sc.card_vfx.on_card_charge(slash, i, "")
		var foe: Vector2 = sc._enemy_char_nodes[i].global_position
		_check(
				hero.pixel._rush.x > hero.pixel._meta["anims"]["attack"]["go"].max()
						and is_equal_approx(hero.global_position.y + hero.pixel.rushed().y, foe.y),
				"카드를 내면 고른 적(%d번) 앞까지 달려간다" % i
		)
	await create_timer(2.0).timeout
	await _check_foe_shots(sc)
	await _check_hands(sc)
	sc._on_enemy_died(0)
	_check(node.pixel._anim == "death", "적이 죽으면 쓰러지는 동작이 나온다")
	for i in 3:
		await process_frame


# 전투 화면에서 몬스터가 행동할 때: 날아가는 공격은 내민 손이나 입에서, 내쏘는 순간에. 가까이 치면 영웅 앞까지 갔다가 돌아온다
func _check_foe_shots(sc: Node) -> void:
	var node: Node2D = sc._enemy_char_nodes[0]
	var hero: Node2D = sc._hero_char_nodes["napoleon"]
	var intents: GDScript = load("res://resources/intent_resource.gd")
	var was: String = node.sheet_id()
	for row: Array in [["greek_hydra", 0, "acid_spray", ""], [
		"greek_centaur",
		0,
		"projectile",
		"",
	], ["greek_hephaestus_automaton", 0, "explosive", ""], ["greek_kronos", 0, "holy_arrow", ""],
			["greek_cerberus", 0, "fire", ""], ["norse_bone_archer", 0, "slash", ""],
			["greek_scylla", 2, "", "poison"], ["greek_lamia", 2, "", "vulnerable"],
			["greek_stymphalian_bird", 2, "", "weak"]]:
		node.set_enemy_id(
				"enemy." + String(row[0]).replace("greek_", "greek.").replace("norse_", "norse.")
		)
		var it: Resource = intents.new()
		it.action_type = row[1]
		it.damage_type = row[2]
		it.status_type = row[3]
		if row[0] == "norse_bone_archer":
			it = load(
					"res://resources/enemies/norse/norse_normals.gd"
			).bone_archer(null).intent_pattern[1]
			_check(it.damage_type == "slash", "뼈 궁수는 화살로 보여도 피해 종류는 베기다")
		var before := sc.get_children()
		sc.intent_vfx.on_intent_charge(0, it, "napoleon")
		var mouth: Vector2 = node.pixel.tip()
		var fx: Node = null
		var gone := -1.0
		var release := -1.0
		var t := 0.0
		while t < 1.6 and (fx == null or release < 0.0 or (gone < 0.0 and t < 1.2)):
			await process_frame
			t += root.get_process_delta_time()
			if fx == null:
				for c in sc.get_children():
					if not c in before and "_caster" in c:
						fx = c
			if release < 0.0 and not node.pixel._before_hit():
				release = t
			if fx != null and gone < 0.0:
				for k: String in ["_proj_t", "_arrow_t", "_bullet_t", "_bomb_t", "_spike_prog"]:
					if k in fx and fx.get(k) >= 0.0:
						gone = t
		var from: Vector2 = (
				Vector2.INF
				if fx == null
				else fx._caster + (fx._mouths()[1] if fx.has_method("_mouths") else Vector2.ZERO)
		)
		_check(
				mouth.is_finite() and from.distance_to(mouth) < 10.0,
				"%s %s%s — 내민 손이나 입에서 나간다 (벗어남 %.0fpx)" % [
					row[0],
					row[2],
					row[3],
					from.distance_to(mouth),
				]
		)
		if gone >= 0.0:
			_check(
					absf(gone - release) < 0.09,
					"%s %s%s — 내쏘는 순간에 떠난다 (차이 %.2f초)" % [
						row[0],
						row[2],
						row[3],
						absf(gone - release),
					]
			)
		await create_timer(1.0).timeout
	for id: String in ["greek.minotaur", "greek.charon"]:
		node.set_enemy_id("enemy." + id)
		var it: Resource = intents.new()
		it.action_type = 0
		it.damage_type = "blunt"
		var before := sc.get_children()
		var shown := -1.0
		var left := -1.0
		sc.intent_vfx.on_intent_charge(0, it, "napoleon")
		var far: float = 0.0
		var t := 0.0
		while t < 1.8:
			await process_frame
			t += root.get_process_delta_time()
			far = minf(far, node.pixel.global_position.x - node.global_position.x)
			for c in sc.get_children():
				if not c in before and "_caster" in c and c.visible and shown < 0.0:
					shown = t
			if node.pixel._off and left < 0.0:
				left = t
		if id == "greek.charon":
			_check(absf(far) < 60.0, "배를 탄 적은 자리를 뜨지 않는다 (%.0fpx)" % far)
		else:
			_check(
					left > 0.0 and shown >= left - 0.02,
					"근접 이펙트는 몸이 절반 넘게 다가온 뒤에 보인다 (다가옴 %.2f초, 이펙트 %.2f초)" % [left, shown]
			)
			_check(
					node.global_position.x + far < hero.global_position.x + 420.0
							and absf(node.pixel.global_position.x - node.global_position.x) < 60.0,
					"가까이 치는 적은 영웅 앞까지 갔다가 돌아온다 (%.0fpx)" % far
			)
	node.set_enemy_id("enemy.egyptian.serqet")
	var sting: Resource = intents.new()
	sting.action_type = 2
	sting.damage_type = "needle_sting"
	sting.status_type = "poison"
	var had := sc.get_children()
	sc.intent_vfx.on_intent_charge(0, sting, "napoleon")
	var tail: Node = null
	for i in 60:
		await process_frame
		for c in sc.get_children():
			if tail == null and not c in had and "_base" in c and "_caster" in c:
				tail = c
	_check(
			tail != null
					and tail._caster.distance_to(node.global_position) < 4.0
					and tail.tail_shown,
			"제자리에서 거는 독은 꼬리가 몸에서 뻗는다"
	)
	await create_timer(1.5).timeout
	sting.action_type = 0
	had = sc.get_children()
	tail = null
	sc.intent_vfx.on_intent_charge(0, sting, "napoleon")
	for i in 60:
		await process_frame
		for c in sc.get_children():
			if tail == null and not c in had and "_base" in c and "_caster" in c:
				tail = c
	_check(tail != null and not tail.tail_shown, "달려가 찌르면 꼬리를 따로 그리지 않는다")
	await create_timer(1.5).timeout
	node.set_enemy_id("enemy." + was.replace("greek_", "greek."))


# 투사체와 주문은 손(활은 화살촉)에서, 내쏘는 자세로 바뀌는 순간에 나간다. 화면 흔들림은 봐준다.
func _check_hands(sc: Node) -> void:
	var home: Node2D = sc._hero_char_nodes["napoleon"]
	for id: String in [
		"napoleon",
		"cleopatra",
		"yi_sun_sin",
		"joan_of_arc",
		"genghis_khan",
		"musashi",
	]:
		var node: Node2D = home
		node.pixel.setup(id)
		sc._hero_char_nodes[id] = node
		var seen := {}
		for card: Resource in load("res://resources/card_catalog.gd").get_all_cards():
			var key: String = load("res://characters/motion_pick.gd").flight_key(card)
			if (
					card.owner_id != id
					or seen.has(key)
					or not key in [
						"explosive",
						"bullet",
						"poison",
						"curse",
						"holy_bolt",
						"holy_fire",
						"projectile",
						"charm",
						"vulnerable",
						"weak",
						"mark",
					]
			):
				continue
			seen[key] = true
			var before := sc.get_children()
			root.get_node(
					"BattleManager"
			).vfx_steps = root.get_node("BattleManager").card_vfx_steps(card, 0)
			sc.card_vfx.on_card_charge(card, 0, "")
			var fx: Node = null
			var held := false
			var off := 0.0
			var gap := -1.0
			var release := -1.0
			var left := -1.0
			var t := 0.0
			while t < 1.6 and (release < 0.0 or left < 0.0):
				await process_frame
				t += root.get_process_delta_time()
				if fx == null:
					for c in sc.get_children():
						if not c in before and "_caster" in c:
							fx = c
				# 포탄처럼 쏘는 순간 생기는 이펙트도 있어 처음 보인 때는 늘 잰다
				if (
						fx != null
						and (not held or node.pixel._before_hit())
						and node.pixel.hand().is_finite()
				):
					off = maxf(off, fx._caster.distance_to(node.pixel.hand()))
					held = true
				if release < 0.0 and node.pixel._anim != "" and not node.pixel._before_hit():
					release = t
				if fx != null and left < 0.0:
					for k: String in ["_proj_t", "_arrow_t", "_bullet_t", "_bomb_t", "_spike_prog"]:
						if k in fx and fx.get(k) >= 0.0:
							left = t
			gap = absf(left - release)
			_check(held, "%s %s — 손 자리가 있다" % [id, key])
			_check(held and off < 10.0, "%s %s — 손에서 나간다 (벗어남 %.0fpx)" % [id, key, off])
			if left >= 0.0:
				_check(gap < 0.07, "%s %s — 내쏘는 순간에 떠난다 (차이 %.2f초)" % [id, key, gap])
			await create_timer(1.2).timeout
		if id != "napoleon":
			sc._hero_char_nodes.erase(id)
	# 다음 동작이 시작되면 앞 카드의 이펙트를 놓는다
	home.pixel.setup("genghis_khan")
	home.pixel.play("projectile")
	var old := Node2D.new()
	old.set_script(load("res://scenes/vfx/arrow_shot.gd"))
	home.pixel.carry(old)
	var before: int = home.pixel.take
	home.pixel.play("projectile")
	home.pixel.release(old)
	_check(
			home.pixel._before_hit() and sc.card_vfx.UnitMotion.still_acting(home, before) == null,
			"앞 카드의 화살이 다음 카드의 동작을 넘기지 않는다"
	)
	old.free()
	var motion: GDScript = load("res://characters/motion_pick.gd")
	var bm := root.get_node("BattleManager")
	for card: Resource in load("res://resources/card_catalog.gd").get_all_cards():
		if card.card_name == "card.joan_of_arc.last_shield.name":
			_check(
					motion.for_card("joan_of_arc", card, bm.card_vfx_steps(card, 0)) != "hex",
					"아군만 돕는 카드는 저주 동작을 쓰지 않는다"
			)
		elif card.card_name == "card.cleopatra.strike.name":
			_check(
					motion.flight_key(card) == "curse" and card.effects[0].damage_type == "slash",
					"기본 공격은 저주로 보이고 피해 종류는 베기다"
			)
		if card.owner_id == "cleopatra":
			for e: Resource in card.effects:
				_check(
						not e.look in ["charm", "curse"] or e.damage_type == "slash",
						"%s — 겉모습만 바뀌고 피해 종류는 그대로" % card.card_name
				)
	home.pixel.setup("napoleon")


# 카드·적 행동에 맞는 동작을 고르고, 무기가 닿는 순간과 이펙트가 닿는 순간이 같은가
func _check_motions() -> void:
	print("[PixelArt] 무기와 스킬에 맞춘 동작")
	var pick := load("res://characters/motion_pick.gd")
	var ids: Array = PixelSprite.SHEETS.keys().filter(
			func(id: String) -> bool: return PixelSprite.SHEETS[id]["anims"].values().any(
					func(a: Dictionary) -> bool: return a.has("frames")
			)
	)
	for id: String in ids:
		var anims: Dictionary = PixelSprite.SHEETS[id]["anims"]
		var late := ""
		for anim: String in anims:
			var strike: bool = not anim in [
				"cast",
				"guard",
				"power",
				"heal",
				"sacrifice",
				"mark",
				"hex",
				"command",
				"buff",
				"debuff",
				"hurt",
				"death",
				"fidget",
			]
			if not anims[anim].has("frames"):
				continue
			var t := PixelSprite.hit_time(id, anim)
			var most := 1.0 if anim.ends_with("strong") else 0.7
			if (
					(strike and (t <= 0.0 or t > most))
					or anims[anim]["frames"].size() != anims[anim]["holds"].size()
			):
				late += " %s(%.2f초)" % [anim, t]
		_check(late == "", "%s — 공격마다 닿는 순간이 제때 있다%s" % [id, late])
	var cards: Array = load("res://resources/card_catalog.gd").get_all_cards()
	var missing := ""
	for card: Resource in cards:
		if (
				PixelSprite.SHEETS.has(card.owner_id)
				and not PixelSprite.SHEETS[card.owner_id]["anims"].has(
						pick.for_card(
								card.owner_id,
								card,
								root.get_node("BattleManager").card_vfx_steps(card, 0)
						)
				)
		):
			missing += " " + card.card_name
	_check(missing == "", "카드마다 동작이 있다%s" % missing)
	_check_card_looks(cards, pick)
	var hit := PixelSprite.hit_time("musashi", "strong")
	var slash: Dictionary = pick.sync("musashi", "strong", "slash", 0.0, 1.0)
	_check(
			is_equal_approx(slash["wait"], hit) and is_equal_approx(slash["hit"], hit),
			"베기는 칼이 닿을 때까지 이펙트를 늦춘다"
	)
	var blunt: Dictionary = pick.sync("musashi", "attack", "blunt", 0.6, 1.0)
	_check(blunt["wait"] == 0.0 and is_equal_approx(blunt["hit"], 0.6), "이펙트가 더 늦게 닿으면 동작을 늦춘다")
	var holder := Node2D.new()
	root.add_child(holder)
	var px: Sprite2D = PixelSprite.new()
	holder.add_child(px)
	px.setup("musashi")
	for strong: bool in [false, true]:
		px.play("strong", 0.5, strong)
		var at := 0.0
		while px._before_hit():
			px._process(0.01)
			at += 0.01
		_check(absf(at - 0.5) < 0.03, "정한 시각에 칼이 닿는다 (%.2f초)" % at)
		var ghosts := holder.get_children().filter(func(n: Node) -> bool: return n != px).size()
		_check((ghosts > 0) == strong, "잔상은 강한 공격에만 남는다 (%d장)" % ghosts)
		px.play("idle")
	_check_rush(holder, px)
	holder.free()


# 카드의 이펙트와 동작이 어울리는가: 방어막에 공격 동작이 나오거나, 포탄을 쏘며 칼을 휘두르지 않는다
func _check_card_looks(cards: Array, pick: GDScript) -> void:
	var calm := ["cast", "guard", "power", "command", "heal", "sacrifice", "hex", "mark", "charm"]
	var fits := {
		"block": ["guard"],
		"heal": ["heal", "power"],
		"purge": ["heal", "power"],
		"power": ["power", "command"],
		"speed": ["power", "command"],
		"summon": ["command"],
		"morale": ["command"],
		"taunt": ["command"],
		"sacrifice": ["sacrifice", "power"],
		"slow": ["hex"],
		"weak": ["hex"],
		"vulnerable": ["hex"],
		"poison": ["hex"],
		"charm": ["charm"],
		"enthrall": ["charm"],
		"mark": ["mark"],
	}
	var bad := ""
	var seen := 0
	for card: Resource in cards:
		var id: String = card.owner_id
		if not PixelSprite.SHEETS.has(id):
			continue
		seen += 1
		var steps: Array = root.get_node("BattleManager").card_vfx_steps(card, 0)
		var anim: String = pick.for_card(id, card, steps)
		var looks: Array = steps.map(func(s: Dictionary) -> String: return s["look"])
		var ok := anim in calm
		if "hit" in looks:
			var dtype: String = steps[looks.find("hit")]["effect"].vfx_type()
			var runs: bool = PixelSprite.SHEETS[id]["anims"][anim].has("go")
			ok = not anim in calm or anim == "charm"
			# 날아가는 공격은 제자리에서 쏘고, 베고 치는 공격은 달려간다
			ok = ok and runs == (dtype in ["slash", "holy_slash", "blunt", "holy_blunt"])
			if dtype in ["explosive", "blunt", "holy_blunt", "holy_strike", "projectile", "charm"]:
				ok = ok and anim.trim_suffix("_strong") == dtype
		elif not looks.is_empty():
			# 날아가는 저주가 먼저, 없으면 처음 뜨는 이펙트를 따른다
			var thrown: Array = looks.filter(
					func(l: String) -> bool: return pick._THROWN_MOTIONS.has(l)
			)
			ok = anim in fits.get((thrown + looks)[0], [])
		if not ok:
			bad += " %s(%s→%s)" % [card.card_name, looks, anim]
	_check(seen == 216 and bad == "", "카드 %d장의 동작이 이펙트와 어울린다%s" % [seen, bad])
	var heroes := {}
	for card: Resource in cards:
		heroes[card.owner_id] = PixelSprite.SHEETS.has(card.owner_id)
	for id: String in heroes.keys().filter(func(h: String) -> bool: return heroes[h]):
		var anims: Dictionary = PixelSprite.SHEETS[id]["anims"]
		var swings := {}
		for a: String in anims:
			if a.trim_suffix("_strong") in ["attack", "strong", "blunt", "explosive", "projectile"]:
				for f: Array in anims[a]["frames"].slice(0, anims[a]["hits"][0] + 1):
					swings[f.slice(0, 4)] = true
		var same := ["guard", "sacrifice"].filter(func(a: String) -> bool:
			return anims.has(a) and swings.has(anims[a]["frames"][0].slice(0, 4)))
		_check(same.is_empty(), "%s — 방어·희생은 공격 자세를 쓰지 않는다 %s" % [id, same])


# 달려드는 공격은 칼끝이 표적에 닿을 때까지 나가고, 끝나면 그림자까지 제자리로 돌아온다.
func _check_rush(holder: Node2D, px: Sprite2D) -> void:
	holder.scale = Vector2(1.44, 2.4)
	px._ready()
	var shadow := Polygon2D.new()
	root.add_child(shadow)
	holder.set_meta("ground_shadow", shadow)
	var home := px.position
	var foe := Vector2(700, -40)
	var bad := ""
	for id: String in ["napoleon", "yi_sun_sin", "joan_of_arc", "genghis_khan", "musashi"]:
		px.setup(id)
		for anim: String in ["attack", "strong"]:
			px.play(anim, -1.0, false, foe)
			while px._before_hit():
				px._process(0.005)
			var tip: float = (
					(px.position.x * holder.scale.x)
					+ (px.offset.x + px.region_rect.size.x) * PixelSprite.DOT
			)
			if absf(tip - foe.x) > 12.0 or absf(shadow.offset.y - foe.y) > 2.0 or px.z_as_relative:
				bad += " %s %s(끝 %.0f, 그림자 %s)" % [id, anim, tip, shadow.offset]
			while px._anim == anim:
				px._process(0.02)
			if (
					not px.position.is_equal_approx(home)
					or shadow.offset != Vector2.ZERO
					or not px.z_as_relative
			):
				bad += " %s %s(돌아오지 않음)" % [id, anim]
	_check(bad == "", "달려드는 공격은 칼끝이 표적에 닿고 제자리로 돌아온다%s" % bad)
	px.play("attack", -1.0, false, foe)
	while px._before_hit():
		px._process(0.005)
	var far := px.position.x
	px.play("strong")
	_check(px.position.x > far * 0.9, "공격 중에 다음 카드를 내도 순간이동하지 않는다")
	for i in 60:
		px._process(0.005)
	_check(
			px.position.is_equal_approx(home) and shadow.offset == Vector2.ZERO,
			"0.3초 안에 미끄러져 돌아온다 (%s)" % shadow.offset
	)
	px.play("strong")
	while px._before_hit():
		px._process(0.005)
	_check(px.position.is_equal_approx(home) and px.reach(1.0) > 0.0, "표적이 없으면 표에 적힌 만큼만 나간다")
	shadow.free()


# 상점 크기(0.714배) 카드: 설명이 길면 그림을 접어서라도 도트 글꼴로 넣는다.
func _check_small_text() -> void:
	print("[PixelArt] 작은 카드의 긴 설명")
	var before := TranslationServer.get_locale()
	var scene: PackedScene = load("res://scenes/card/card_scene_v2.tscn")
	var cards: Array = load("res://resources/card_catalog.gd").get_all_cards()
	for loc: String in ["ko", "en", "de", "fr", "ja", "zh", "ru", "el"]:
		TranslationServer.set_locale(loc)
		var holder := Control.new()
		root.add_child(holder)
		var plain := 0
		var names := 0
		var folded := 0
		var out := 0
		for card: Resource in cards:
			var node: Control = scene.instantiate()
			node.scale = Vector2.ONE / 1.4
			holder.add_child(node)
			node.setup(card, node.Mode.REWARD)
			var font: Font = node._desc_label.get_theme_font("font")
			plain += int(not font.has_meta("_px"))
			names += int(not node._title_label.get_theme_font("font").has_meta("_px"))
			folded += int(node._face.lift > 0.0)
			var art_end: float = (
					node._art_rect.position.y
					+ node._art_rect.size.y * node._art_rect.scale.y
			)
			out += int(art_end > node._desc_label.position.y + 7.0)
		var most: int = {"ru": 10, "el": 5}.get(loc, 0)  # 아주 긴 몇 장은 원래 글꼴로 남는다
		_check(
				plain <= most and folded > 0 and out == 0,
				"%s — 도트로 못 넣은 설명 %d장(최대 %d), 그림을 접은 카드 %d장, 그림과 글 겹침 %d장" % [
					loc,
					plain,
					most,
					folded,
					out,
				]
		)
		_check(names == 0, "%s — 도트로 못 넣은 이름 %d장" % [loc, names])
		holder.free()
	TranslationServer.set_locale(before)
	await process_frame


# 번역에 나오는 글자가 큰 제목에서 모두 굵게 나오는가. 실패하면 tools/pixel/bold_fonts.py 를 다시 돌린다.
func _check_bold_titles() -> void:
	print("[PixelArt] 큰 제목의 굵은 글꼴")
	var pixel_ui := load("res://assets/pixel/ui/pixel_ui.gd")
	var used := {}
	for file: String in DirAccess.get_files_at("res://resources/translations/"):
		if not (file.begins_with("strings") and file.ends_with(".csv")):
			continue
		var f := FileAccess.open("res://resources/translations/" + file, FileAccess.READ)
		var head := f.get_csv_line()
		while not f.eof_reached():
			var row := f.get_csv_line()
			for i in range(1, mini(row.size(), head.size())):
				for ch in row[i]:
					used.get_or_add(head[i], {})[ch] = true
	for loc: String in ["ko", "en", "pl", "ja", "ru", "el", "zh", "zh_TW"]:
		for px: int in [26, 36, 48]:  # 24·25 로 달라고 하면 20px 보통 굵기가 나온다
			var v: FontVariation = pixel_ui.font(px, loc)
			var bold: Array = [v.base_font]
			if loc not in ["zh", "zh_TW"]:
				bold.append(v.fallbacks[0])
			var regular: Font = v.fallbacks[bold.size() - 1]
			var thin := ""
			for ch: String in used[loc]:
				var code := ch.unicode_at(0)
				if code > 0x20 and regular.has_char(code) and not bold.any(
						func(b: Font) -> bool: return b.has_char(code)
				):
					thin += ch
			_check(
					thin == "" and v.base_font != regular,
					"%s %dpx — 굵은 글꼴에 없는 글자 %d개 %s" % [loc, px, thin.length(), thin.left(20)]
			)
			# 글자가 있어도 글꼴이 그 문자를 지원한다고 적혀 있지 않으면 엔진이 건너뛴다 → 실제로 그려지는 글꼴을 본다
			var line := TextLine.new()
			var text := ""
			for ch: String in used[loc]:
				var code := ch.unicode_at(0)
				if code > 0x20 and bold.any(func(b: Font) -> bool: return b.has_char(code)):
					text += ch
			line.add_string(text, v, px, loc)
			var ts := TextServerManager.get_primary_interface()
			var off := ""
			for glyph: Dictionary in ts.shaped_text_get_glyphs(line.get_rid()):
				var drawn := ts.font_get_name(glyph["font_rid"])
				if not drawn.to_lower().contains("bold") and not drawn.contains("Emoji"):
					off += text.substr(
							glyph["start"], 1
					) + "(" + ts.font_get_name(glyph["font_rid"]) + ")"
			_check(off == "", "%s %dpx — 굵게 그려지지 않는 글자 %s" % [loc, px, off.left(200)])
	for loc: String in ["ru", "el"]:
		_check(
				not pixel_ui.font(32, loc).base_font.has_char("一".unicode_at(0))
						or pixel_ui.font(32, loc).base_font.has_char("я".unicode_at(0)),
				"%s 32px — 문장 부호만 굵어지지 않는다" % loc
		)
