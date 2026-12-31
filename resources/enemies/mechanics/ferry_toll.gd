extends RefCounted
# C17 카론의 뱃삯: 카론에게 맞아 체력을 잃을 때마다 금화를 맡긴다. 기한 안에 잡으면 돌려받는다.
# 상태 {"purse": 맡긴 금화, "turns": 끝난 카론 차례, "expired": 기한이 지났나, "loss": 전투 끝에 실제로 잃은 금화}
# 전투 중에는 purse 에만 적고, 실제 금화는 battle_end 에서만 바꾼다. loss 는 보상 화면이 읽는다.
const ID := "ferry_toll"


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_state(me, ID).merge({"purse": 0, "turns": 0, "expired": false, "loss": 0})


static func hero_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.from_enemy != me or ev.amount <= 0:
		return
	var s: Dictionary = bm.mech_state(me, ID)
	var p: Dictionary = bm.mech_params(me, ID)
	var room: int = int(p.n_max) - s["purse"]
	var gm: Object = bm._get_gm()
	if gm != null:  # 테스트처럼 게임 관리자가 없으면 가진 금화를 따지지 않는다
		room = mini(room, gm.gold - s["purse"])
	var toll: int = mini(int(p.n_toll), room)
	if toll > 0:
		s["purse"] += toll
		bm.mech_notify("enemy_%d" % me)


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	s["turns"] += 1
	if s["turns"] >= int(bm.mech_params(me, ID).n_turns) and not s["expired"]:
		s["expired"] = true
		bm.mech_toast.emit(me, "mech.ferry_toll.toast_expired", [], "ui:clock")
	bm.mech_notify("enemy_%d" % me)


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if ev.dead != me or s["expired"] or s["purse"] == 0:
		return
	bm.mech_toast.emit(me, "mech.ferry_toll.toast_back", [s["purse"]], "status:sacrifice_bank")
	s["purse"] = 0


static func battle_end(bm: Object, me: int, ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if not ev.won or not s["expired"] or s["purse"] == 0:
		return
	var gm: Object = bm._get_gm()
	s["loss"] = s["purse"] if gm == null else mini(s["purse"], gm.gold)
	if s["loss"] == 0:
		return
	if gm != null:
		gm.spend_gold(s["loss"])
	bm.mech_toast.emit(me, "mech.ferry_toll.toast_lost", [s["loss"]], "status:sacrifice_bank")


static func readouts(bm: Object, me: int) -> Array:
	var s: Dictionary = bm.mech_state(me, ID)
	var p: Dictionary = bm.mech_params(me, ID)
	if s["expired"]:
		return [{
			"icon": "status:sacrifice_bank",
			"text": str(s["purse"]),
			"tip_key": "mech.ferry_toll.lost_tip",
			"tip_args": [s["purse"]],
			"color": Color(1, 0.4, 0.4),
		}]
	var left: int = int(p.n_turns) - s["turns"]
	var out: Array = [{
		"icon": "ui:clock",
		"text": str(left),
		"tip_key": "mech.ferry_toll.tip",
		"tip_args": [p.n_toll, left, s["purse"]],
	}]
	if s["purse"] > 0:
		out.append(
				{
					"icon": "status:sacrifice_bank",
					"text": str(s["purse"]),
					"tip_key": "mech.ferry_toll.purse_tip",
					"tip_args": [s["purse"]],
				}
		)
	return out


static func describe(_enemy: Resource, params: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.ferry_toll.name",
		"desc_key": "mech.ferry_toll.desc",
		"desc_args": [params.n_toll, params.n_turns],
	}
