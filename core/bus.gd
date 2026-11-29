extends Node
## Event bus. Systems never call each other directly: they emit named events
## here and subscribe to the ones they care about. Delivery is synchronous and
## in subscription order, so a seeded life replays identically.
##
## Event payloads are plain Dictionaries. Every payload gets "t" (sim seconds)
## stamped on emit if it is missing.
##
## Canonical event names live in EVENTS.md. Add new ones there.

var _subs: Dictionary = {}          # StringName -> Array[Callable]
var _wild: Array[Callable] = []     # receive every event: (name, data)
var time_source: Callable = Callable()
## When true, every event is appended to `history` (tests, debug overlay).
var record_history := false
var history: Array = []

func subscribe(name: StringName, cb: Callable) -> void:
	if not _subs.has(name):
		_subs[name] = []
	if not _subs[name].has(cb):
		_subs[name].append(cb)

func unsubscribe(name: StringName, cb: Callable) -> void:
	if _subs.has(name):
		_subs[name].erase(cb)

func subscribe_all(cb: Callable) -> void:
	if not _wild.has(cb):
		_wild.append(cb)

func unsubscribe_all(cb: Callable) -> void:
	_wild.erase(cb)

func emit(name: StringName, data: Dictionary = {}) -> void:
	if not data.has("t") and time_source.is_valid():
		data["t"] = time_source.call()
	if record_history:
		history.append([name, data])
	if _subs.has(name):
		for cb in _subs[name].duplicate():
			if cb.is_valid():
				cb.call(data)
	for cb in _wild.duplicate():
		if cb.is_valid():
			cb.call(name, data)

## Drop every subscriber whose object is gone or matches `owner`.
func clear_owner(owner: Object) -> void:
	for k in _subs.keys():
		_subs[k] = _subs[k].filter(func(c: Callable): return c.is_valid() and c.get_object() != owner)
	_wild = _wild.filter(func(c: Callable): return c.is_valid() and c.get_object() != owner)

func reset() -> void:
	_subs.clear()
	_wild.clear()
	history.clear()
