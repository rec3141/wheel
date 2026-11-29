// Dancers too small to see one by one (Airavata's tusks, P28): camera-facing
// gold glints that twinkle and circle, so 7^n dancers read as a glittering
// reef of motion. INSTANCE_CUSTOM.x = phase, .y = circle radius (m).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 col : source_color = vec3(1.0, 0.82, 0.45);
uniform float energy = 2.5;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float body_light = 1.0;

varying float tw;

void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	float r = INSTANCE_CUSTOM.y;
	vec3 off = vec3(cos(time_s * 0.6 * motion + ph), 0.0, sin(time_s * 0.6 * motion + ph)) * r;
	tw = 0.5 + 0.5 * sin(time_s * 3.0 * motion + ph * 7.0);
	vec3 center = (MODEL_MATRIX * vec4(off, 1.0)).xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 wp = center + (right * VERTEX.x + up * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float star = max(1.0 - smoothstep(0.0, 1.0, d), 0.0);
	star = pow(star, 3.0) + max(0.0, 1.0 - abs(p.x) * 12.0) * max(0.0, 1.0 - abs(p.y)) * 0.3;
	ALBEDO = col * energy * star * (0.4 + 0.6 * tw) * light_level * body_light;
}
