// P16: bodies of light. Self-lit: an emissive base (a large share of the
// albedo), a soft fresnel rim, kirikane cut-gold line patterns on the robes.
// Unaffected by scene darkness: they bring their own light. `body_light`
// (decay: the body's radiance fades) and `soil` (garments soil, sweat:
// a dull sheen) are the decay states. Mesh COLOR.r = 1 on skin, 0 on robe;
// UV is the lathe's (around, along).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 skin : source_color = vec3(1.0, 0.80, 0.48);
uniform vec3 robe : source_color = vec3(0.86, 0.22, 0.16);
uniform vec3 robe2 : source_color = vec3(0.16, 0.55, 0.40);
uniform vec3 gold : source_color = vec3(1.0, 0.78, 0.38);
uniform float self_light = 0.55;
uniform float rim = 1.4;
uniform float kirikane = 1.0;
uniform float body_light = 1.0;
uniform float soil = 0.0;
uniform float light_level = 1.0;
uniform float melt = 0.0;
uniform float time_s = 0.0;
uniform float motion = 1.0;

varying float is_skin;

void vertex() {
	is_skin = COLOR.r;
	// the melt smears bodies into ribbons of gold
	VERTEX.x += sin(VERTEX.y * 5.0 + time_s * 2.0 * motion) * melt * 0.12;
}

void fragment() {
	// robes: two colours in bands with fine gold kirikane lattice
	float band = step(0.5, fract(UV.y * 3.0));
	vec3 r = mix(robe, robe2, band * 0.35);
	vec2 k = vec2(UV.x * 48.0, UV.y * 60.0);
	float lat = max(1.0 - smoothstep(0.0, 0.08, abs(fract(k.x + k.y) - 0.5) - 0.42), 1.0 - smoothstep(0.0, 0.08, abs(fract(k.x - k.y) - 0.5) - 0.42));
	float hem = 1.0 - smoothstep(0.0, 0.02, abs(fract(UV.y * 3.0) - 0.02));
	r = mix(r, gold, max(lat * 0.55, hem) * kirikane);
	vec3 c = mix(r, skin, is_skin);
	vec3 grime = vec3(0.45, 0.38, 0.3);
	c = mix(c, c * grime * 1.4, soil * 0.6);
	ALBEDO = c;
	ROUGHNESS = mix(0.45, 0.3, is_skin) + soil * 0.3;
	METALLIC = max(lat * 0.6 * (1.0 - is_skin), 0.0);
	SPECULAR = 0.5;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - ndv, 2.5);
	vec3 em = c * self_light * mix(1.0, 1.4, is_skin) + mix(gold, vec3(1.0, 0.95, 0.85), 0.4) * fr * rim;
	EMISSION = em * body_light * mix(0.6, 1.0, light_level) + gold * melt * 0.8;
}
