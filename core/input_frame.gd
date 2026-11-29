class_name InputFrame
extends RefCounted
## One tick of player intent. The live game fills it from devices
## (core/input_reader.gd); tests and echoes build it directly.

var move := Vector2.ZERO     ## x = strafe right, y = forward; length <= 1
var look := 0.0              ## yaw delta this tick, radians; + turns right
var action := false          ## primary held (fire / click / reach)
var action_pressed := false  ## primary went down this tick
var interact := false
var interact_pressed := false
var sprint := false
var trigger := 0.0           ## analog primary 0..1 (pad trigger; keys give 0 or 1)

func any_input(deadzone: float) -> bool:
	return move.length() > deadzone or absf(look) > 1e-5 or action or interact

static func idle() -> InputFrame:
	return InputFrame.new()

static func make(mv := Vector2.ZERO, lk := 0.0, act := false, inter := false) -> InputFrame:
	var f := InputFrame.new()
	f.move = mv
	f.look = lk
	f.action = act
	f.action_pressed = act
	f.interact = inter
	f.interact_pressed = inter
	return f
