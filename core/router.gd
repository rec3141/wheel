class_name Router
extends RefCounted
## Rebirth routing. Each realm's score is its weight row (data/routing.json)
## dotted with the blended karma vector. A softmax at `routing.temperature`
## turns scores into odds; the life seed rolls. Human birth is excluded unless
## the human gate is open.

static func table() -> Dictionary:
	return JsonUtil.load_dict("res://data/routing.json")

static func human_gate_earned(k: Karma) -> bool:
	var dom := k.dominant()
	return k.slow["responsiveness"] >= Tuning.f("routing.human_gate_responsiveness", 0.35) \
		and (dom == "" or k.blended(dom) < Tuning.f("routing.poison_dominance", 0.55))

## Returns {realm -> probability}.
static func odds(k: Karma, gate_open: bool) -> Dictionary:
	var t: Dictionary = table().get("realms", {})
	var temp := maxf(0.01, Tuning.f("routing.temperature", 0.6))
	var scores := {}
	for realm in t:
		if realm == "humans" and not gate_open:
			continue
		var row: Dictionary = t[realm]
		var s := float(row.get("bias", 0.0))
		for key in Karma.KEYS:
			s += float(row.get(key, 0.0)) * k.blended(key)
		scores[realm] = s
	var mx := -INF
	for r in scores:
		mx = maxf(mx, scores[r])
	var total := 0.0
	var out := {}
	for r in scores:
		out[r] = exp((scores[r] - mx) / temp)
		total += out[r]
	for r in out:
		out[r] /= total
	return out

## Roll. Returns {realm, odds, why}.
static func roll(k: Karma, gate_open: bool, rng: RandomNumberGenerator) -> Dictionary:
	var o := odds(k, gate_open)
	var keys := o.keys()
	keys.sort()
	var x := rng.randf()
	var acc := 0.0
	var pick: String = keys[keys.size() - 1]
	for r in keys:
		acc += o[r]
		if x <= acc:
			pick = r
			break
	var dom := k.dominant()
	var why := "%s (%.0f%%): dominant %s %.2f, responsiveness %.2f, human gate %s" % [
		pick, o[pick] * 100.0, dom, k.blended(dom) if dom != "" else 0.0,
		k.blended("responsiveness"), "open" if gate_open else "closed"]
	return {"realm": pick, "odds": o, "why": why}

## Within the realm the router picked, maybe draw one Weaver variant
## (candidates: [{id, realm_data}]). Only after `min_visits` earlier visits,
## with probability `chance`, uniformly among candidates. {} = authored realm.
static func pick_variant(cands: Array, rng: RandomNumberGenerator, prior_visits: int, chance: float, min_visits: int) -> Dictionary:
	if cands.is_empty() or prior_visits < min_visits:
		return {}
	if rng.randf() >= chance:
		return {}
	return cands[rng.randi_range(0, cands.size() - 1)]
