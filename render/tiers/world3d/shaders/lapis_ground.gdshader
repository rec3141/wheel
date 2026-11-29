// P3: the lapis ground ruled with gold cords (Amitayurdhyana, SBE 49 p. 170-171):
// "ground consisting of lapis lazuli, transparent and shining both within and
// without. Beneath ... a golden banner with the seven jewels ... golden ropes
// intertwined crosswise". World-space: the cords follow the grid blueprint's
// cells (cord_spacing = cell size), with a jewel at every crossing whose gem
// follows the seven-gem rotation. A parallax layer shows the golden lattice
// below the transparent surface. Clear-coat for SSR reflections.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 lapis_deep : source_color = vec3(0.04, 0.10, 0.36);
uniform vec3 lapis_mid : source_color = vec3(0.10, 0.25, 0.66);
uniform vec3 calcite : source_color = vec3(0.75, 0.80, 0.90);
uniform vec3 gold : source_color = vec3(1.0, 0.76, 0.38);
uniform float cord_spacing = 2.0;
uniform vec2 cord_offset = vec2(0.0);
uniform float cord_width = 0.035;
uniform float knot_radius = 0.09;
uniform float depth_m = 1.6;
uniform float lattice_glow = 1.4;
uniform float fleck_density = 0.06;
uniform float emission_gain = 1.0;
uniform float light_level = 1.0;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float joyless = 0.0;
uniform float carpet_mask_soft = 0.0;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_scale = 0.25;
uniform float detail_strength = 0.25;

varying vec3 wpos;

const vec3 GEMS[7] = vec3[7](
	vec3(1.0, 0.76, 0.33), vec3(0.86, 0.88, 0.92), vec3(0.30, 0.85, 0.58), vec3(0.75, 0.90, 1.0),
	vec3(1.0, 0.36, 0.26), vec3(0.95, 0.40, 0.52), vec3(0.95, 0.98, 1.0));

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// world projection by the surface's facing (floors use xz; walls their own plane)
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec2 p = abs(wn.y) > 0.5 ? wpos.xz : (abs(wn.x) > abs(wn.z) ? wpos.zy : wpos.xy);
	// lapis stone: deep blue with cloudy mid tones and thin calcite veins
	float n = fbm(p * 0.6);
	float n2 = fbm(p * 2.3 + 4.0);
	vec3 stone = mix(lapis_deep, lapis_mid, smoothstep(0.25, 0.8, n));
	float vein = 1.0 - smoothstep(0.0, 0.025, abs(n2 - 0.5));
	stone = mix(stone, calcite, vein * 0.25);
	// pyrite flecks: tiny gold points
	vec2 fc = floor(p * 40.0);
	float fh = hash12(fc);
	vec2 ff = fract(p * 40.0) - 0.5;
	float fleck = (fh < fleck_density) ? 1.0 - smoothstep(0.08, 0.2, length(ff)) : 0.0;
	// the golden lattice below, seen through the stone (parallax)
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);   // surface -> camera, world
	vec2 below = p - V.xz / max(V.y, 0.08) * depth_m;
	vec2 g2 = abs(fract((below - cord_offset) / cord_spacing * 2.0 + 0.25) - 0.5) * cord_spacing * 0.5;
	float lat = 1.0 - smoothstep(0.02, 0.09, min(g2.x, g2.y));
	vec2 d2 = abs(fract((below - cord_offset) / cord_spacing) - 0.5);
	float diag = 1.0 - smoothstep(0.015, 0.05, abs(d2.x - d2.y));
	float banner = max(lat, diag * 0.35) * (0.35 + 0.65 * smoothstep(0.45, 0.95, n));
	float through = (1.0 - smoothstep(0.2, 0.7, n)) * 0.85 + 0.15;    // clearer where the stone is paler
	// gold cords on the surface, raised
	vec2 q = (p - cord_offset) / cord_spacing;
	vec2 g = abs(fract(q) - 0.5);
	vec2 dist = (0.5 - g) * cord_spacing;     // metres to the nearest cord line
	float dmin = min(dist.x, dist.y);
	float cord = 1.0 - smoothstep(cord_width, cord_width + 0.012, dmin);
	// twisted rope: alternating highlight along the cord
	float along = (dist.x < dist.y) ? p.y : p.x;
	float twist = 0.75 + 0.25 * sin(along * 60.0 + dmin * 80.0);
	// jewels at the crossings, by the seven-gem rotation
	vec2 kc = floor(q + 0.5);
	float kd = length((q - kc) * cord_spacing);
	float knot = 1.0 - smoothstep(knot_radius - 0.01, knot_radius, kd);
	int gi = int(mod(kc.x + kc.y * 3.0 + 700.0, 7.0));
	vec3 gem = GEMS[gi];
	// combine
	vec3 alb = stone;
	float metal = 0.0;
	float rough = 0.32 + 0.15 * n2;
	vec3 em = gold * banner * lattice_glow * through * 0.3;
	alb = mix(alb, gold, fleck);
	metal = max(metal, fleck);
	alb = mix(alb, gold * twist, cord);
	metal = mix(metal, 1.0, cord);
	rough = mix(rough, 0.22, cord);
	em += gold * cord * 0.08;
	alb = mix(alb, gem * 0.6, knot);
	rough = mix(rough, 0.05, knot);
	float kshine = knot * (0.6 + 0.4 * sin(time_s * 1.7 * motion + kc.x * 3.1 + kc.y * 1.7));
	em += gem * kshine * 2.2;
	// decay: the light within goes out, the stone greys a little
	em *= light_level * emission_gain * (1.0 - 0.7 * joyless);
	alb = mix(alb, vec3(dot(alb, vec3(0.3, 0.5, 0.2))) * 0.8, joyless * 0.4);
	// the cord's round profile in the normal
	vec3 nrm = vec3(0.0, 0.0, 1.0);
	if (cord > 0.01 && knot < 0.5) {
		float s = clamp(dmin / cord_width, 0.0, 1.0);
		vec2 dir = (dist.x < dist.y) ? vec2(sign(fract(q.x) - 0.5), 0.0) : vec2(0.0, sign(fract(q.y) - 0.5));
		nrm = normalize(vec3(-dir * (1.0 - s) * 0.8, 1.0));
	}
	vec3 dn = texture(detail_normal, p * detail_scale).xyz * 2.0 - 1.0;
	nrm = normalize(nrm + vec3(dn.xy * detail_strength * (1.0 - cord), 0.0));
	ALBEDO = alb;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.6;
	EMISSION = em;
	NORMAL_MAP = nrm * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	CLEARCOAT = 1.0 - cord;
	CLEARCOAT_ROUGHNESS = 0.08;
}
