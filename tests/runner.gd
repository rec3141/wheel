extends Node
## Headless test runner. Run:
##   godot --headless --path . res://tests/runner.tscn
## Every tests/test_*.gd is loaded; each method named test_* is run with a
## fresh Bus. A test fails by calling fail(msg) or check(cond, msg).
## Exit code is the number of failures.

var failures := 0
var current := ""

func _ready() -> void:
	var dir := DirAccess.open("res://tests")
	var files: Array = Array(dir.get_files())
	files.sort()
	var only := OS.get_environment("WHEEL_TEST")
	var total := 0
	for fn in files:
		if not (String(fn).begins_with("test_") and String(fn).ends_with(".gd")):
			continue
		if only != "" and not only.contains(":") and not String(fn).contains(only):
			continue
		var script: Script = load("res://tests/" + fn)
		if script == null or not script.can_instantiate():
			failures += 1
			printerr("  could not load ", fn)
			continue
		var suite = script.new()
		suite.set("runner", self)
		for m in suite.get_method_list():
			var mname: String = m["name"]
			if not mname.begins_with("test_"):
				continue
			if only != "" and not (fn + ":" + mname).contains(only):
				continue
			current = "%s:%s" % [fn, mname]
			Bus.reset()
			Bus.subscribe_all(Game._on_any)
			Tuning.clear_overrides()
			Game.new_run(1234)
			total += 1
			var before := failures
			suite.call(mname)
			print(("PASS " if failures == before else "FAIL ") + current)
	print("%d tests, %d failures" % [total, failures])
	get_tree().quit(failures)

func fail(msg: String) -> void:
	failures += 1
	printerr("  ", current, ": ", msg)
