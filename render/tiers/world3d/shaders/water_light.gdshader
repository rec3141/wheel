// P5: water of light. Clear water over a glowing bed of golden sand: you see
// all the way down and the bottom shines (SBE 49 p. 94, 174; Taima gold water).
// Opaque, so SSR and the sky give it true mirror reflections (and the web
// build draws it the same way): the gold bed is drawn *inside* the surface by
// parallax along the refracted view ray, with drifting caustic light and
// sand sparkle, and fades into the Fresnel reflection at grazing angles.
// The waves are the Taima mandala's thin painted wave lines, not an ocean.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 gold : source_color = vec3(1.0, 0.60, 0.18);
uniform vec3 deep : source_color = vec3(0.55, 0.20, 0.06);
uniform vec3 line_col : source_color = vec3(1.0, 0.88, 0.6);
uniform float depth_m = 0.9;
uniform float bed_energy = 0.55;
uniform float caustic_energy = 0.4;
uniform float line_scale = 0.5;
uniform float line_strength = 0.6;
uniform float wave = 0.06;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float joyless = 0.0;
uniform float war = 0.0;
uniform vec3 dull : source_color = vec3(0.16, 0.22, 0.24);

varying vec3 wpos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}
float caustic(vec2 p, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 9.0;
	float d2 = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.5 + 0.5 * sin(t + 6.2831 * hash22(i + g));
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return 1.0 - smoothstep(0.0, 0.1, d2 - d1);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = time_s * 0.12 * motion;
	vec2 p = wpos.xz;
	// painted wave lines: long arcs bent by low noise
	float warp = vnoise(p * 0.08) * 5.0 + vnoise(p * 0.3 + 3.0) * 0.8;
	float b = p.x * line_scale * 0.5 + p.y * line_scale * 0.2 + warp - t;
	float s = sin(b * 6.2831);
	vec2 grad = vec2(0.5, 0.2) * cos(b * 6.2831) * wave;
	grad += (vec2(vnoise(p * 2.1 + t), vnoise(p * 2.1 - t + 5.0)) - 0.5) * wave * 0.5;
	vec3 nw = normalize(vec3(-grad.x, 1.0, -grad.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = clamp(dot(nw, V), 0.0, 1.0);
	float fres = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
	// the bed, seen through the water along the refracted ray
	vec3 r = refract(-V, nw, 1.0 / 1.33);
	vec2 bp = p + r.xz / max(-r.y, 0.15) * depth_m;
	float sand = hash12(floor(bp * 70.0));
	float sparkle = step(0.986, sand) * (0.5 + 0.5 * sin(time_s * 2.0 + sand * 50.0));
	float ca = caustic(bp * 0.9, time_s * 0.5 * motion) * 0.65 + caustic(bp * 2.1 + 3.0, time_s * 0.7 * motion) * 0.35;
	vec3 bed = mix(deep, gold, 0.7 + 0.3 * vnoise(bp * 0.7));
	vec3 glow = bed * bed_energy + gold * ca * caustic_energy + vec3(1.0, 0.95, 0.8) * sparkle * 1.5;
	glow += vec3(1.0, 0.2, 0.05) * war * 0.3 * ca;
	// light falls off a little into the distance of the water (absorption)
	float absorb = exp(-depth_m / max(-r.y, 0.15) * 0.6);
	vec3 bed_seen = glow * absorb;
	bed_seen = mix(bed_seen, dull, joyless * 0.85);
	float crest = smoothstep(0.97, 0.997, s) * (0.25 + 0.75 * vnoise(p * 0.3 + 11.0));
	ALBEDO = vec3(0.0);
	ROUGHNESS = 0.02 + crest * 0.1;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	EMISSION = (bed_seen * (1.0 - fres) + line_col * crest * line_strength * (1.0 - joyless)) * light_level;
}
