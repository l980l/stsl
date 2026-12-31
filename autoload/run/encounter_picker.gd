# autoload/run/encounter_picker.gd
# 일반·엘리트 전투의 조합을 고르고, 이번 런에서 만난 조합과 종을 기억한다.
# 층에 맞는 난이도 창 안에서만 고르며, 그 안에서는 덜 만난 조합을 먼저 낸다.
extends RefCounted

# 동료가 없으면 일반 전투는 쉬운 쪽 여섯 조합(열 가운데)에서만 나온다(2026-12-25 사용자 결정).
const SOLO_STAGES := 6

# Run-local chosen encounters, not the unvisited branches of the map.
var counts: Dictionary = {}  # 조합 키 → 만난 횟수
var species_counts: Dictionary = {}  # "신화:종" → 만난 횟수
var last: Dictionary = {}  # scope → 직전 조합 키


func clear() -> void:
	counts.clear()
	species_counts.clear()
	last.clear()


func to_dict() -> Dictionary:
	return {
		"counts": counts.duplicate(true),
		"species_counts": species_counts.duplicate(true),
		"last": last.duplicate(true),
	}


# 저장 파일은 밖에서 고칠 수 있으므로 모양이 맞는 값만 받아들인다.
func from_dict(history: Variant) -> void:
	clear()
	if not history is Dictionary:
		return
	_load_counts(history.get("counts", {}), counts)
	_load_counts(history.get("species_counts", {}), species_counts)
	var saved_last: Variant = history.get("last", {})
	if saved_last is Dictionary:
		for scope: Variant in saved_last:
			if saved_last[scope] is String:
				last[str(scope)] = saved_last[scope]


# variants: [{"stage": 1~10, "pack": [...]}]. 그 단계가 뽑혔을 때 기본 조합과 번갈아 나온다.
func pick_for_floor(
	encounters: Array, floor_idx: int, solo: bool, scope: String, variants: Array
) -> Array:
	var weights := floor_weights(encounters.size(), floor_idx)
	if solo:
		weights = solo_weights(weights)
	if variants.is_empty():
		return pick_fresh(encounters, weights, scope)
	return pick_fresh_stage(encounters, variants, weights, scope)


func pick_fresh(encounters: Array, weights: Array[float], scope: String) -> Array:
	# Never widen the difficulty window just to force novelty. Within it,
	# exhaust unseen packs first, then reuse the least seen non-consecutive pack.
	var eligible: Array[int] = []
	for i in range(encounters.size()):
		if i < weights.size() and weights[i] > 0.0 and not encounters[i].is_empty():
			eligible.append(i)
	if eligible.is_empty():
		return []
	var previous: String = str(last.get(scope, ""))
	if eligible.size() > 1:
		var non_repeating: Array[int] = eligible.filter(
			func(i: int) -> bool: return key(scope, encounters[i]) != previous
		)
		if not non_repeating.is_empty():
			eligible = non_repeating
	eligible.assign(
		_fewest(eligible, func(i: int) -> int: return _times_seen(scope, encounters[i]))
	)
	eligible.assign(
		_fewest(eligible, func(i: int) -> int: return _species_seen(scope, encounters[i]))
	)
	var chosen: Array = encounters[weighted_pick(eligible, _weights_of(eligible, weights))]
	_record(scope, chosen)
	return chosen


# 변형이 있을 때: 단계를 먼저 고르고 그 단계의 조합 가운데 하나를 고른다.
# 가중치와 본 횟수를 단계로 세므로 변형이 있는 단계가 더 자주 나오지 않고, 층별 난이도 창과 혼자 제한도 그대로 지켜진다.
func pick_fresh_stage(
	encounters: Array, variants: Array, weights: Array[float], scope: String
) -> Array:
	var stages := _stages_with_variants(encounters, variants)
	var previous: String = str(last.get(scope, ""))
	var is_new := func(pack: Array) -> bool: return key(scope, pack) != previous
	var seen := func(pack: Array) -> int: return _times_seen(scope, pack)
	var add_seen := func(sum: int, pack: Array) -> int: return sum + seen.call(pack)
	var open: Array = range(stages.size()).filter(func(i: int) -> bool: return weights[i] > 0.0)
	if open.is_empty():
		return []
	var fresh: Array = open.filter(func(i: int) -> bool: return stages[i].any(is_new))
	if not fresh.is_empty():
		open = fresh
	open = _fewest(open, func(i: int) -> int: return stages[i].reduce(add_seen, 0))
	open = _fewest(open, func(i: int) -> int: return _species_seen(scope, encounters[i]))
	var packs: Array = stages[weighted_pick(open, _weights_of(open, weights))]
	if packs.any(is_new):
		packs = packs.filter(is_new)
	packs = _fewest(packs, seen)
	packs = _fewest(packs, func(pack: Array) -> int: return _species_seen(scope, pack))
	var chosen: Array = packs.pick_random()
	_record(scope, chosen)
	return chosen


static func floor_weights(count: int, floor_idx: int) -> Array[float]:
	# The final normal room can be floor12; floor13 is rest, floor14 boss.
	var progress: float = clampf(float(floor_idx) / maxi(1, MapGenerator.FLOORS - 3), 0.0, 1.0)
	var target: float = progress * float(count - 1)
	var weights: Array[float] = []
	for i in range(count):
		var dist: float = abs(float(i) - target)
		weights.append(maxf(0.0, 4.0 - dist))
	return weights


# 혼자 감당하기 어려운 뒤쪽 조합을 뺀다. 층이 높아 앞쪽 조합의 무게가 모두 0이면 남은 가장 센 쪽을 고른다.
static func solo_weights(weights: Array[float]) -> Array[float]:
	var out: Array[float] = []
	for i in range(weights.size()):
		if i < SOLO_STAGES:
			out.append(maxf(weights[i], 0.0))
		else:
			out.append(0.0)
	if out.all(func(w: float) -> bool: return w <= 0.0):
		for i in range(mini(out.size(), SOLO_STAGES)):
			out[i] = float(i + 1)
	return out


static func weighted_pick(items: Array, weights: Array[float]) -> Variant:
	var total: float = 0.0
	for w in weights:
		total += w
	if total <= 0.0:
		return items.pick_random()
	var roll: float = randf() * total
	var cumulative: float = 0.0
	for i in range(items.size()):
		cumulative += weights[i]
		if roll < cumulative:
			return items[i]
	return items[-1]


static func key(scope: String, encounter: Array) -> String:
	var names: Array = encounter.duplicate()
	names.sort()
	return scope + ":" + JSON.stringify(names)


func _times_seen(scope: String, pack: Array) -> int:
	return int(counts.get(key(scope, pack), 0))


# 이 조합에 든 종을 이번 런에서 만난 횟수의 합 (한 조합 안의 같은 종은 한 번만 센다).
func _species_seen(scope: String, pack: Array) -> int:
	var seen := 0
	for species: String in _species_keys(scope, pack):
		seen += int(species_counts.get(species, 0))
	return seen


func _record(scope: String, chosen: Array) -> void:
	var chosen_key := key(scope, chosen)
	counts[chosen_key] = int(counts.get(chosen_key, 0)) + 1
	last[scope] = chosen_key
	for species: String in _species_keys(scope, chosen):
		species_counts[species] = int(species_counts.get(species, 0)) + 1


static func _species_keys(scope: String, pack: Array) -> Array:
	var myth: String = scope.get_slice(":", 1)
	var unique: Dictionary = {}
	for species: Variant in pack:
		unique[myth + ":" + str(species)] = true
	return unique.keys()


static func _stages_with_variants(encounters: Array, variants: Array) -> Array:
	var stages: Array = encounters.map(func(pack: Array) -> Array: return [pack])
	for variant: Dictionary in variants:
		var at: int = int(variant["stage"]) - 1
		if at < 0 or at >= stages.size():
			push_warning("없는 단계의 조우 변형: %s" % variant)
			continue
		stages[at].append(variant["pack"])
	return stages


static func _weights_of(indices: Array, weights: Array[float]) -> Array[float]:
	var out: Array[float] = []
	for i: int in indices:
		out.append(weights[i])
	return out


# 점수가 가장 낮은 것만 남긴다.
static func _fewest(items: Array, score: Callable) -> Array:
	var best: int = items.map(score).min()
	return items.filter(func(item: Variant) -> bool: return score.call(item) == best)


static func _load_counts(saved: Variant, into: Dictionary) -> void:
	if not saved is Dictionary:
		return
	for entry: Variant in saved:
		var count: Variant = saved[entry]
		if (count is int or count is float) and count > 0:
			into[str(entry)] = int(count)
