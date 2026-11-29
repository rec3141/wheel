// The pond's bed of golden sand (SBE 49 p. 94, 174): gold metal with a sand
// sparkle, emissive so it lights the water and (through SDFGI) the world
// above it, with slow caustic light lines drifting across it.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 gold : source_color = vec3(1.0, 0.74, 0.34);
uniform vec3 deep : source_color = vec3(0.9, 0.5, 0.22);
uniform float emission_energy = 1.1;
uniform float caustic_energy = 0.35;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float joyless = 0.0;
uniform float war = 0.0;

varying vec3 wpos;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
// distance to cell borders of a voronoi: bright caustic network
float caustic(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash22(i + g);
			o = 0.5 + 0.5 * sin(time_s * 0.6 * motion + 6.2831 * o);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return 1.0 - smoothstep(0.0, 0.12, d2 - d1);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float sand = hash12(floor(p * 90.0));
	float sparkle = step(0.985, sand);
	float ca = caustic(p * 1.1) * 0.6 + caustic(p * 2.3 + 3.0) * 0.4;
	vec3 c = mix(deep, gold, 0.75 + 0.25 * hash12(floor(p * 3.0)));
	ALBEDO = c;
	METALLIC = 0.85;
	ROUGHNESS = 0.35 - sparkle * 0.3;
	vec3 em = c * emission_energy + gold * ca * caustic_energy + vec3(1.0, 0.95, 0.8) * sparkle * 2.0;
	em = mix(em, vec3(0.25, 0.22, 0.18), joyless * 0.8);
	em += vec3(1.0, 0.2, 0.05) * war * 0.4 * ca;
	EMISSION = em * light_level;
}
