class_name InputScript
extends RefCounted
## Scripted input for screenshots and demos (scenes/main.gd --script).
## Comma-separated tokens, ticks counted from the start of each life:
##   look=<radians per tick>     constant turn
##   move=<x>:<y>                constant move (x strafe, y forward)
##   <tick>:<action|interact|sprint>         pressed on that tick
##   <from>-<to>:<action|interact|sprint>    held for that range
##   <from>-<to>:turn=<radians per tick>     turn during that range

var look := 0.0
var move := Vector2.ZERO
var events: Array = []   ## [from, to, flag]

static func parse(text: String) -> InputScript:
	if text.strip_edges() == "":
		return null
	var s := InputScript.new()
	for tok in text.split(","):
		tok = tok.strip_edges()
		if tok.begins_with("look="):
			s.look = float(tok.substr(5))
		elif tok.begins_with("move="):
			var xy := tok.substr(5).split(":")
			s.move = Vector2(float(xy[0]), float(xy[1]) if xy.size() > 1 else 0.0)
		elif tok.contains(":"):
			var parts := tok.split(":")
			var span := parts[0].split("-")
			var a := int(span[0])
			var b := int(span[1]) if span.size() > 1 else a
			s.events.append([a, b, parts[1]])
	return s

func frame(tick: int) -> InputFrame:
	var f := InputFrame.new()
	f.move = move
	f.look = look
	for e in events:
		var on: bool = tick >= int(e[0]) and tick <= int(e[1])
		if not on:
			continue
		match String(e[2]):
			"action":
				f.action = true
				f.action_pressed = tick == int(e[0])
				f.trigger = 1.0
			"interact":
				f.interact = true
				f.interact_pressed = tick == int(e[0])
			"sprint":
				f.sprint = true
			var other:
				if String(other).begins_with("turn="):
					f.look = float(String(other).substr(5))
	return f
