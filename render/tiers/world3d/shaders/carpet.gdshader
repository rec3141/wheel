// P23 + P4: the renewing flower carpet. A MultiMesh of fallen flowers on the
// ground. INSTANCE_CUSTOM: x = when in the cycle this flower lands (0..1),
// y = random, zw unused. `cycle` (0..1) is the carpet clock: flowers land
// through the cycle and at its end vanish as light ("without leaving
// anything behind", SBE 49 p. 43), then fall again.
// Decay: `stays` (0..1) makes the vanish fail: flowers stay, brown and wilt.
// Soft ground: flowers within `foot_radius` of the player sink and spring back.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float cycle = 0.5;
uniform float vanish_from = 0.9;
uniform float stays = 0.0;
uniform vec3 foot = vec3(0.0, -100.0, 0.0);
uniform float foot_radius = 0.7;
uniform float foot_depth = 0.1;
uniform float emission_energy = 0.8;
uniform float light_level = 1.0;
uniform float joyless = 0.0;
uniform float time_s = 0.0;
uniform float motion = 1.0;

varying float vis;
varying float flare;
varying float brown;
varying vec3 fc;

void vertex() {
	float land = INSTANCE_CUSTOM.x;
	float rnd = INSTANCE_CUSTOM.y;
	fc = COLOR.rgb;
	float grow = smoothstep(land, land + 0.02, cycle);
	float gone = smoothstep(vanish_from + rnd * 0.06, vanish_from + rnd * 0.06 + 0.03, cycle) * (1.0 - stays);
	// once the vanishing fails, every flower stays down
	float present = max(grow, stays * step(0.0, land));
	vis = present * (1.0 - gone);
	flare = present * smoothstep(vanish_from - 0.02, vanish_from + 0.04, cycle) * (1.0 - stays) * (1.0 - gone * 0.6);
	brown = stays * (0.5 + 0.5 * rnd);
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(wp.xz - foot.xz);
	float press = 1.0 - smoothstep(0.0, foot_radius, d);
	VERTEX *= vis;
	VERTEX.y -= press * foot_depth / max(length(MODEL_MATRIX[1].xyz), 0.001);
	// wilted petals curl and flatten
	VERTEX.y *= 1.0 - brown * 0.6;
}

void fragment() {
	if (vis < 0.01) {
		discard;
	}
	vec3 c = fc;
	c = mix(c, vec3(0.36, 0.22, 0.12), brown);
	c = mix(c, vec3(0.5, 0.5, 0.48), joyless * 0.4);
	ALBEDO = c * 0.8;
	ROUGHNESS = 0.5;
	SPECULAR = 0.3;
	float tip = UV.y;
	EMISSION = c * (0.25 + tip * 0.5) * emission_energy * light_level * (1.0 - brown) + vec3(1.0, 0.92, 0.75) * flare * 2.5;
}
