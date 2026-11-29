// The god realm's sky (heaven.md P20, P14b): hard painted bands, no sun.
// Deep lapis zenith, a narrow luminous white band, gold toward the horizon;
// below the horizon the lit-from-within glow of the cloud sea. The sky is the
// main light: its radiance feeds ambient light and reflections.
// Indra's net hangs in the lapis: a lattice of jewels at every knot of a gold
// net, ray-traced analytically, each jewel reflecting its neighbours (and the
// bands) for `net_bounces` bounces at constant cost.
// Decay (joyless, 0..1) slides the bands toward night-teal and grey.
shader_type sky;
render_mode use_quarter_res_pass;

uniform vec3 zenith_col : source_color = vec3(0.035, 0.09, 0.30);
uniform vec3 lapis_col : source_color = vec3(0.09, 0.24, 0.62);
uniform vec3 white_col : source_color = vec3(0.98, 0.94, 0.85);
uniform vec3 gold_col : source_color = vec3(1.0, 0.70, 0.28);
uniform vec3 horizon_col : source_color = vec3(1.0, 0.60, 0.32);
uniform vec3 below_col : source_color = vec3(0.95, 0.62, 0.55);
uniform vec3 deep_col : source_color = vec3(0.45, 0.30, 0.42);
uniform float lapis_edge = 0.30;
uniform float white_edge = 0.11;
uniform float softness = 0.012;
uniform float e_zenith = 0.35;
uniform float e_lapis = 0.62;
uniform float e_white = 2.2;
uniform float e_gold = 1.0;
uniform float e_below = 1.3;
uniform float energy = 1.0;
uniform float time_s = 0.0;
uniform float motion = 1.0;
// Indra's net
uniform int net_bounces = 2;
uniform float net_height = 70.0;
uniform float net_spacing = 9.0;
uniform float net_radius = 0.75;
uniform float net_start = 0.38;
uniform float net_strength = 1.0;
uniform float net_drift = 0.15;
// flowers drifting in the lapis
uniform float flower_density = 0.22;
// decay
uniform float joyless = 0.0;
uniform vec3 teal_col : source_color = vec3(0.086, 0.204, 0.227);
uniform vec3 grey_col : source_color = vec3(0.42, 0.42, 0.40);
uniform float light_level = 1.0;

const vec3 GEMS[7] = vec3[7](
	vec3(1.0, 0.76, 0.33),   // gold
	vec3(0.86, 0.88, 0.92),  // silver
	vec3(0.35, 0.85, 0.62),  // beryl
	vec3(0.80, 0.92, 1.00),  // crystal
	vec3(1.0, 0.38, 0.30),   // coral
	vec3(0.95, 0.45, 0.55),  // red pearl
	vec3(0.92, 0.97, 1.00)   // diamond
);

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

vec3 bands(vec3 d) {
	float y = d.y;
	float az = atan(d.x, d.z);
	// painterly wobble of the band edges, like a brushed boundary
	float wob = 0.006 * sin(az * 7.0 + 1.3) + 0.004 * sin(az * 17.0 + 0.4) + 0.003 * (vnoise(vec2(az * 9.0, 0.0)) - 0.5);
	float t_l = smoothstep(lapis_edge + wob - softness, lapis_edge + wob + softness, y);
	float t_w = smoothstep(white_edge + wob * 0.7 - softness * 0.7, white_edge + wob * 0.7 + softness * 0.7, y);
	vec3 lap = mix(lapis_col * e_lapis, zenith_col * e_zenith, smoothstep(lapis_edge, 0.95, y));
	// a faint pale rim under the lapis edge, as painted
	lap += white_col * 0.18 * (1.0 - smoothstep(lapis_edge, lapis_edge + 0.05, y));
	vec3 gold = mix(horizon_col * e_gold * 1.1, gold_col * e_gold, smoothstep(0.0, white_edge, y));
	vec3 wht = white_col * e_white * mix(1.0, 0.92, smoothstep(white_edge, lapis_edge, y));
	vec3 c = mix(gold, wht, t_w);
	c = mix(c, lap, t_l);
	if (y < 0.0) {
		// below the horizon: the cloud sea's inner glow, deepening
		float k = smoothstep(0.0, -0.35, y);
		c = mix(horizon_col * e_gold * 1.1, below_col * e_below, smoothstep(0.0, -0.06, y));
		c = mix(c, deep_col * e_below * 0.6, k);
	}
	// silk: the faintest weave
	c *= 0.985 + 0.03 * vnoise(vec2(az * 300.0, y * 300.0));
	// decay: toward night-teal, then grey
	vec3 dull = mix(teal_col * (0.6 + 1.6 * smoothstep(-0.1, 0.4, y)), grey_col, smoothstep(0.0, 0.3, y) * 0.5);
	c = mix(c, dull * (0.6 + 0.6 * smoothstep(0.0, 0.1, abs(y))), joyless * 0.85);
	return c;
}

// small five-petal flowers drifting in the lapis
vec3 flowers(vec3 d, vec3 c) {
	if (d.y < lapis_edge || flower_density <= 0.0) {
		return c;
	}
	float az = atan(d.x, d.z);
	float el = asin(clamp(d.y, -1.0, 1.0));
	vec2 p = vec2(az * 22.0 + time_s * 0.01 * motion, el * 22.0 - time_s * 0.004 * motion);
	vec2 cell = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = hash12(cell);
	if (h > flower_density) {
		return c;
	}
	f += (vec2(hash12(cell + 3.1), hash12(cell + 7.7)) - 0.5) * 0.5;
	float rot = h * 40.0 + time_s * 0.05 * motion;
	float r = length(f);
	float th = atan(f.y, f.x) + rot;
	float size = 0.08 + 0.05 * hash12(cell + 1.7);
	float shape = size * (0.62 + 0.38 * abs(cos(th * 2.5)));
	float m = 1.0 - smoothstep(shape * 0.92, shape, r);
	float core = 1.0 - smoothstep(size * 0.2, size * 0.28, r);
	vec3 petal = mix(vec3(1.0, 0.62, 0.70), vec3(1.0, 0.92, 0.86), step(0.6, hash12(cell + 9.0)));
	vec3 fc = mix(petal * 1.1, vec3(1.0, 0.8, 0.35) * 1.4, core);
	return mix(c, fc * 0.8 * (1.0 - joyless * 0.6), m * 0.85 * smoothstep(lapis_edge + 0.03, lapis_edge + 0.15, d.y));
}

// ---- Indra's net ----
float sphere_hit(vec3 ro, vec3 rd, vec3 c, float r) {
	vec3 oc = ro - c;
	float b = dot(oc, rd);
	float h = b * b - (dot(oc, oc) - r * r);
	if (h < 0.0) return -1.0;
	return -b - sqrt(h);
}

vec3 knot_pos(vec2 k) {
	return vec3(k.x * net_spacing, net_height, k.y * net_spacing);
}

vec3 gem_col(vec2 k) {
	int i = int(mod(k.x + k.y * 3.0, 7.0));
	return GEMS[i];
}

// nearest jewel hit around a ray, searching knots near (kc) within `ring`
vec4 trace_net(vec3 ro, vec3 rd, vec2 kc, int ring, vec2 skip) {
	float best = 1e9;
	vec2 bk = vec2(0.0);
	for (int i = -ring; i <= ring; i++) {
		for (int j = -ring; j <= ring; j++) {
			vec2 k = kc + vec2(float(i), float(j));
			if (k == skip) continue;
			float t = sphere_hit(ro, rd, knot_pos(k), net_radius);
			if (t > 0.001 && t < best) {
				best = t;
				bk = k;
			}
		}
	}
	return vec4(bk, best, 0.0);
}

vec3 net(vec3 ro, vec3 d, vec3 base) {
	if (d.y < net_start * 0.7 || net_bounces <= 0) {
		return base;
	}
	float t = (net_height - ro.y) / d.y;
	vec3 q = ro + d * t;
	vec2 kc = floor(q.xz / net_spacing + 0.5);
	// gold threads between the knots (anti-aliased by projected pixel size)
	vec2 g = abs(fract(q.xz / net_spacing + 0.5) - 0.5) * net_spacing;
	float px = 0.0016 * t;
	float thread_w = 0.03;
	float th = max(1.0 - smoothstep(thread_w, thread_w + px, g.x), 1.0 - smoothstep(thread_w, thread_w + px, g.y)) * 0.18;
	th *= clamp(thread_w * 3.0 / px, 0.0, 1.0);    // fade threads that go sub-pixel
	float fade = smoothstep(net_start * 0.7, net_start + 0.25, d.y) * net_strength * (1.0 - smoothstep(250.0, 700.0, t));
	vec3 col = mix(base, gold_col * 1.6 * light_level, th * 0.55 * fade);
	vec4 hit = trace_net(ro, d, kc, 1, vec2(1e5));
	if (hit.z < 1e8) {
		vec3 acc = vec3(0.0);
		vec3 thru = vec3(1.0);
		vec3 o = ro;
		vec3 rd = d;
		vec4 h = hit;
		vec2 last = vec2(1e5);
		for (int b = 0; b < 4; b++) {
			vec3 p = o + rd * h.z;
			vec3 n = normalize(p - knot_pos(h.xy));
			vec3 tint = gem_col(h.xy);
			float fr = 0.25 + 0.75 * pow(1.0 - max(dot(-rd, n), 0.0), 3.0);
			// the jewel's own fire
			float fire = 0.35 + 0.65 * pow(max(dot(n, vec3(0.0, -1.0, 0.0)), 0.0), 2.0);
			acc += thru * tint * fire * 0.9 * light_level * (1.0 - fr);
			thru *= tint * fr * 1.15;
			last = h.xy;
			rd = reflect(rd, n);
			o = p + n * 0.01;
			if (b + 1 >= net_bounces) {
				break;
			}
			h = trace_net(o, rd, h.xy, 2, last);
			if (h.z > 1e8) {
				break;
			}
		}
		acc += thru * bands(rd);
		// twinkle as the net breathes
		acc *= 1.0 + 0.25 * sin(time_s * 1.3 * motion + dot(hit.xy, vec2(1.7, 2.3)));
		float k = fade * smoothstep(net_radius * 0.5, net_radius * 3.0, net_radius * 1.0 / (0.002 * hit.z));
		col = mix(col, acc, clamp(fade, 0.0, 1.0));
	}
	return col;
}

void sky() {
	vec3 d = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		// radiance for ambient and reflections: the bands only (no net, no flowers)
		COLOR = bands(d) * energy * light_level;
	} else if (AT_QUARTER_RES_PASS) {
		vec3 ro = POSITION + vec3(time_s * net_drift * motion, 0.0, time_s * net_drift * 0.4 * motion);
		vec3 c = net(ro, d, vec3(0.0));
		float a = (d.y > net_start * 0.7) ? 1.0 : 0.0;
		COLOR = c;
		ALPHA = a;
	} else {
		vec3 c = bands(d);
		c = flowers(d, c);
		if (net_bounces > 0 && d.y > net_start * 0.7) {
			vec3 ro = POSITION + vec3(time_s * net_drift * motion, 0.0, time_s * net_drift * 0.4 * motion);
			c = net(ro, d, c);
		}
		COLOR = c * energy * light_level;
	}
}
