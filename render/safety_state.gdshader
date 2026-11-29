shader_type canvas_item;
// Safety limiter, state pass. Runs on a tiny grid (safety.grid, 16 x 9
// texels by default). Each texel watches one region of the post output:
//   R = displayed mean luma (the limited target)
//   G = direction of the last significant change and the time since it
//       reversed: 0.5 + 0.5 * dir * t (t in seconds, capped at 1)
//   B = this frame's raw mean luma
// Two rules:
//  - the displayed mean moves at most max_step per 1/60 s;
//  - a change of more than `threshold` against the last direction (a flash
//    edge) waits until 1 / (2 * flash_hz) s have passed since the previous
//    reversal, so no region flashes more than flash_hz times a second.
// Smaller changes pass freely. Ping-ponged by render/pipeline.gd
// (prev_state is the other buffer's last frame).

uniform sampler2D src : filter_linear;
uniform sampler2D prev_state : filter_nearest;
uniform vec2 grid = vec2(16.0, 9.0);
uniform float max_step = 0.12;     // luma per 1/60 s
uniform float flash_hz = 3.0;      // max flashes per second
uniform float threshold = 0.1;     // a luma change this big counts as a flash edge
uniform float dt = 0.016667;
uniform float reset = 0.0;         // 1 = adopt this frame as-is (first frame)

void fragment() {
	vec2 cell = floor(UV * grid);
	float sum = 0.0;
	for (int j = 0; j < 4; j++) {
		for (int i = 0; i < 4; i++) {
			vec2 uv = (cell + (vec2(float(i), float(j)) + 0.5) / 4.0) / grid;
			sum += dot(texture(src, uv).rgb, vec3(0.299, 0.587, 0.114));
		}
	}
	float cur = sum / 16.0;
	vec4 p = texture(prev_state, UV);
	float m = p.r;
	float g = p.g * 2.0 - 1.0;
	float dir = g > 0.004 ? 1.0 : (g < -0.004 ? -1.0 : 0.0);
	float t = abs(g);
	if (reset > 0.5) {
		m = cur;
		dir = 0.0;
		t = 1.0;
	}
	float delta = cur - m;
	float step_max = max_step * dt * 60.0;
	if (abs(delta) <= threshold) {
		m += clamp(delta, -step_max, step_max);
		t = min(1.0, t + dt);
	} else {
		float want = sign(delta);
		if (want != dir && dir != 0.0 && t < 0.5 / flash_hz) {
			t = min(1.0, t + dt);          // too soon after the last edge: hold
		} else {
			if (want != dir) {
				dir = want;
				t = 0.0;
			}
			m += clamp(delta, -step_max, step_max);
			t = min(1.0, t + dt);
		}
	}
	t = max(t, 1.0 / 255.0);
	COLOR = vec4(m, 0.5 + 0.5 * dir * t, cur, 1.0);
}
