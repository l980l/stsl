extends SceneTree
# 데모 영상용 장면. MARK IN 과 OUT 사이만 잘라 쓴다(edit.py).
var d: RefCounted
const NAMES := {"napoleon": "나폴레옹", "cleopatra": "클레오파트라", "yi": "이순신", "joan": "잔 다르크", "genghis": "칭기즈 칸", "musashi": "미야모토 무사시"}
func _initialize() -> void: _run.call_deferred()
func shot(name: String) -> void: d.mark("IN " + name)
func out() -> void: d.mark("OUT")
func one(name: String, team: Dictionary, foes: Array, myth: String, card: String, to: Variant, ready: Callable, settle: float, chapter: int = 1) -> void:
	await d.cut(team, foes, myth, 1, chapter)
	ready.call()
	for h in team: d.hero_hp(h, 100)
	await d.plate(NAMES[name], "")
	await d.wait(0.5)
	shot(name)
	await d.play(card, to, settle)
	out()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(21): return
	d.captions = false
	d.show_cursor(false)
	d.quiet = true

	await one("napoleon", {"napoleon": ["보로디노 포격", "군단의 진격", "경기병 돌격", "일기당천"]}, ["greek.minotaur"], "greek", "보로디노 포격", 0,
		func() -> void: d.bm._hero_status.get_or_add("napoleon", {})["morale"] = 6, 1.7)
	await one("cleopatra", {"cleopatra": ["파라오의 역병", "독의 향연", "유혹", "독침"]}, ["egyptian.mummy_warrior", "egyptian.sand_ifrit"], "egyptian", "파라오의 역병", null,
		func() -> void:
			for i in 2:
				d.bm._enemy_status[i]["poison_dmg"] = 34
				d.bm._enemy_status[i]["poison_dur"] = 3
				d.scene()._update_enemy_ui(i), 2.0)
	await one("yi", {"yi_sun_sin": ["철갑 충각", "거북선 방패", "거북선 돌격", "반격"]}, ["japanese.oni", "japanese.ronin_ghost"], "japanese", "철갑 충각", null,
		func() -> void:
			d.open_guard(0)
			d.open_guard(1)
			d.bm._hero_block["yi_sun_sin"] = 48
			d.scene()._update_hero_ui("yi_sun_sin"), 2.0, 2)
	await one("joan", {"joan_of_arc": ["성녀의 화염", "신성 강타", "순교의 의지", "신성 화살"]}, ["norse.frost_giant", "norse.draugr"], "norse", "성녀의 화염", null, func() -> void: pass, 2.0)
	await one("genghis", {"genghis_khan": ["토큰 일제 사격", "기마 돌격", "측면 우회", "징기스의 분노"]}, ["norse.jotun_soldier", "norse.berserker"], "norse", "토큰 일제 사격", null,
		func() -> void:
			d.bm._hero_status.get_or_add("genghis_khan", {})["tokens"] = 5
			d.scene()._update_hero_ui("genghis_khan"), 2.6)
	await one("musashi", {"musashi": ["마지막 결투", "이도 베기", "선풍참", "청풍명월"]}, ["japanese.samurai_ghost"], "japanese", "마지막 결투", 0,
		func() -> void:
			d.bm.mech_state(0, "sig_japanese")["ward"] = 0
			d.hp(0, 30), 2.6, 2)
	d.finish()
