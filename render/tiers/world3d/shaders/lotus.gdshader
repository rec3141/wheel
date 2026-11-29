// P6: lotuses that emit their own colour ("blue, of blue splendour").
// Petals graded from base to tip, faint veins, a translucent glow at the
// rim; the pod is gold-green. MultiMesh COLOR is the lotus colour; mesh COLOR.r
// is the petal ring (0 outer), COLOR.g = 1 on the pod. INSTANCE_CUSTOM.x is a
// phase for a slow bob on the water. `open` lifts the inner petals (arrival).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float emission_energy = 2.2;
uniform float bob = 0.04;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float body_light = 1.0;
uniform float joyless = 0.0;
uniform float wilt = 0.0;
uniform vec3 single_color : source_color = vec3(1.0);
uniform float use_single = 0.0;

varying vec3 lc;
varying float ring;
varying float pod;

void vertex() {
	lc = mix(COLOR.rgb, single_color, use_single);
	ring = COLOR.r;
	pod = COLOR.g;
	if (use_single < 0.5) {
		lc = INSTANCE_CUSTOM.yzw;
	}
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	VERTEX.y += sin(time_s * 0.6 * motion + ph) * bob * motion;
	// wilt: petals droop
	VERTEX.y -= wilt * 0.4 * length(VERTEX.xz) * length(VERTEX.xz);
}

void fragment() {
	float tip = UV.y;
	float vein = 0.85 + 0.15 * sin(UV.x * 40.0);
	vec3 base = mix(lc * 0.55, mix(lc, vec3(1.0), 0.35), smoothstep(0.0, 0.9, tip));
	vec3 c = mix(base * vein, vec3(1.0, 0.82, 0.35), pod);
	vec3 brown = vec3(0.32, 0.2, 0.1);
	c = mix(c, brown, wilt);
	ALBEDO = c * 0.6;
	ROUGHNESS = 0.45;
	SPECULAR = 0.3;
	float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float glow = (0.35 + 0.65 * tip + rim * 0.6) * emission_energy;
	EMISSION = c * glow * light_level * body_light * (1.0 - wilt * 0.9) * (1.0 - joyless * 0.6);
}
