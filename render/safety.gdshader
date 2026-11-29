shader_type canvas_item;
// Safety limiter, display pass. Always on; the last thing before the UI.
// Draws the post output nearest-upscaled to native resolution and pulls each
// region's brightness toward the limited target from render/safety_state:
// darkens a too-sudden brightening, lifts a too-sudden blackout. Then the
// accessibility brightness cap.

uniform sampler2D state : filter_linear;
uniform float cap = 1.0;          // accessibility brightness cap (max channel)
uniform float deadband = 0.012;   // ignore 8-bit rounding between target and raw
uniform float enabled = 1.0;

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	if (enabled > 0.5) {
		vec4 s = texture(state, UV);
		float d = s.r - s.b;
		d = sign(d) * max(abs(d) - deadband, 0.0);
		float target = s.b + d;
		if (d < 0.0) {
			c *= target / max(s.b, 1e-3);
		} else if (d > 0.0) {
			c += vec3(d);
		}
	}
	c = min(c, vec3(cap));
	COLOR = vec4(c, 1.0);
}
