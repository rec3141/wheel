class_name Karma
extends RefCounted
## Six values, each with a fast average (half-life ~90 s of play) and a slow
## one (~3 lives). Updated only by events, through the current realm's weight
## table. No single event moves a value more than `karma.max_step`.

const KEYS := ["aversion", "craving", "repetition", "comparison", "absorption", "responsiveness"]

var fast: Dictionary = {}
var slow: Dictionary = {}
## Merit: an uncapped additive stock (not a 0..1 value). Earned through the
## "merit" pseudo-key in the karma tables (tend, helped, responsive...);
## spent on retrying a life (Game.retry) and drawn on by the god realm's
## merit clock. Saved with the vector.
var merit := 0.0

func _init() -> void:
	for k in KEYS:
		fast[k] = 0.0
		slow[k] = 0.0

## Push value k by `amount` in [-1, 1] (scaled, clamped to max_step).
func push(k: String, amount: float) -> void:
	if k == "merit":
		merit = maxf(0.0, merit + amount * Tuning.f("karma.merit_scale", 1.0))
		return
	if not fast.has(k):
		return
	var step := clampf(amount, -1.0, 1.0)
	var cap := Tuning.f("karma.max_step", 0.05)
	var delta := clampf(step * (1.0 - fast[k] if step > 0.0 else fast[k]), -cap, cap)
	fast[k] = clampf(fast[k] + delta, 0.0, 1.0)

## Spend merit if there is enough. Returns false (and spends nothing) if not.
func spend_merit(amount: float) -> bool:
	if merit + 1e-6 < amount:
		return false
	merit = maxf(0.0, merit - amount)
	return true

## Fast values relax toward slow ones with the configured half-life.
func decay(seconds: float) -> void:
	var hl := Tuning.f("karma.fast_half_life", 90.0)
	var a := 1.0 - pow(0.5, seconds / hl)
	for k in KEYS:
		fast[k] = lerpf(fast[k], slow[k], a)

## At the end of a life, the slow average absorbs the fast one.
func end_life() -> void:
	var n := Tuning.f("karma.slow_lives", 3.0)
	for k in KEYS:
		slow[k] = slow[k] + (fast[k] - slow[k]) / n

func blended(k: String) -> float:
	return Tuning.f("karma.fast_weight", 0.6) * fast[k] + Tuning.f("karma.slow_weight", 0.4) * slow[k]

func dominant() -> String:
	var best := ""
	var bv := -1.0
	for k in KEYS:
		if k != "responsiveness" and blended(k) > bv:
			bv = blended(k)
			best = k
	return best

func to_dict() -> Dictionary:
	return {"fast": fast.duplicate(), "slow": slow.duplicate(), "merit": merit}

func from_dict(d: Dictionary) -> void:
	for k in KEYS:
		fast[k] = float(d.get("fast", {}).get(k, 0.0))
		slow[k] = float(d.get("slow", {}).get(k, 0.0))
	merit = float(d.get("merit", 0.0))
