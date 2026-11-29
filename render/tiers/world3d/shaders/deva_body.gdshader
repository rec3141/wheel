// P16: bodies of light. Self-lit: an emissive base (a large share of the
// albedo), a soft fresnel rim, kirikane cut-gold line patterns on the robes.
// Unaffected by scene darkness: they bring their own light. `body_light`
// (decay: the body's radiance fades) and `soil` (garments soil, sweat:
// a dull sheen) are the decay states. Mesh COLOR.r = 1 on skin, 0 on robe;
// UV is the lathe's (around, along).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 skin : source_color = vec3(0.92, 0.52, 0.18);
uniform vec3 robe : source_color = vec3(0.86, 0.22, 0.16);
uniform vec3 robe2 : source_color = vec3(0.16, 0.55, 0.40);
uniform vec3 gold : source_color = vec3(1.0, 0.78, 0.38);
uniform float self_light = 0.5;
uniform float rim = 1.3;
uniform float kirikane = 1.0;
uniform float body_light = 1.0;
uniform float soil = 0.0;
uniform float light_level = 1.0;
uniform float melt = 0.0;
uniform float time_s = 0.0;
uniform float motion = 1.0;

varying float is_skin;
varying float is_hair;
varying float is_gold;

void vertex() {
	is_skin = COLOR.r;
	is_hair = COLOR.b;
	is_gold = COLOR.g;
	// the melt smears bodies into ribbons of gold
	VERTEX.x += sin(VERTEX.y * 5.0 + time_s * 2.0 * motion) * melt * 0.12;
}

void fragment() {
	// robes: two colours in bands with fine gold kirikane lattice
	float band = step(0.5, fract(UV.y * 3.0));
	vec3 r = mix(robe, robe2, band * 0.35);
	vec2 k = vec2(UV.x * 48.0, UV.y * 60.0);
	// kirikane: sparse cut-gold roundels on the cloth (no fine lattice: it shimmers at distance)
	vec2 kc = vec2(UV.x * 20.0, UV.y * 18.0);
	vec2 kf = fract(kc + vec2(0.5 * mod(floor(kc.y), 2.0), 0.0)) - 0.5;
	float lat = 1.0 - smoothstep(0.12, 0.16, length(kf));
	float hem = 1.0 - smoothstep(0.0, 0.015, abs(fract(UV.y * 3.0) - 0.03));
	float kiri = max(lat * 0.7, hem) * kirikane * (1.0 - is_skin) * (1.0 - is_hair) * (1.0 - is_gold);
	r = mix(r, gold, kiri);
	vec3 c = mix(r, skin, is_skin);
	c = mix(c, vec3(0.025, 0.02, 0.03), is_hair);
	c = mix(c, gold, is_gold);
	vec3 grime = vec3(0.45, 0.38, 0.3);
	c = mix(c, c * grime * 1.4, soil * 0.6);
	ALBEDO = c;
	METALLIC = max(kiri * 0.8, is_gold) * (1.0 - soil * 0.5);
	ROUGHNESS = mix(0.55, 0.4, max(is_skin, kiri)) + soil * 0.3;
	SPECULAR = 0.5;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - ndv, 3.0);
	vec3 em = c * self_light * mix(0.3, 1.25, max(is_skin, is_gold)) * (1.0 - is_hair) + gold * fr * rim * (1.0 - is_hair * 0.7);
	EMISSION = em * body_light * mix(0.6, 1.0, light_level) + gold * melt * 0.8;
}
