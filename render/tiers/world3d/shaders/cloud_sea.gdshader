// P18: the cloud sea below the islands, lit from within. A heightfield of
// rounded cloud heads (cellular domes with smaller heads piled on them),
// slowly drifting, painted like the thangka lobes: bright crowns, lapis-grey
// flanks, and in the gaps between them the light inside the cloud, gold at
// the edge deepening to rose and violet. Far away it melts into the sky's
// lower band. Decay dulls it and lets the asura war-light flicker up.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform vec3 crown : source_color = vec3(1.0, 0.97, 0.94);
uniform vec3 sky_tint : source_color = vec3(0.52, 0.62, 0.92);
uniform vec3 glow : source_color = vec3(1.0, 0.62, 0.32);
uniform vec3 deep_glow : source_color = vec3(0.95, 0.42, 0.50);
uniform vec3 horizon : source_color = vec3(1.0, 0.70, 0.45);
uniform float scale = 0.04;
uniform float relief = 8.0;
uniform float glow_energy = 1.5;
uniform float crown_energy = 1.05;
uniform float horizon_dist = 1600.0;
uniform float drift = 0.6;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float joyless = 0.0;
uniform float war = 0.0;
uniform vec3 war_col : source_color = vec3(1.0, 0.25, 0.08);
uniform vec2 slot_center = vec2(-60.0, 8.0);
uniform float slot_radius = 0.0;
uniform vec3 earth_col : source_color = vec3(0.85, 0.62, 0.38);

varying vec3 wpos;

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// rounded cloud heads: x = dome height (0 outside), y = signed 1 - d
vec2 puffs2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash22(i + g);
			vec2 r = g + o - f;
			float rr = 0.32 + 0.38 * o.x;
			d = min(d, length(r) / rr);
		}
	}
	return vec2(sqrt(max(0.0, 1.0 - d * d)), 1.0 - d);
}

float puffs(vec2 p) {
	return puffs2(p).x;
}

vec2 q_of(vec2 p) {
	return p * scale + vec2(time_s * 0.004 * drift * motion, time_s * 0.0015 * drift * motion);
}

float height(vec2 p) {
	vec2 q = q_of(p);
	// big heads, with smaller heads piled on them (only where there is cloud)
	float big = puffs(q);
	float mid = puffs(q * 2.3 + 7.1);
	float small = puffs(q * 5.3 + 2.3);
	return max(big * 0.75, mid * 0.55 * smoothstep(0.0, 0.3, big + mid * 0.4)) + small * 0.12 * step(0.01, big + mid);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = height(wpos.xz);
	VERTEX.y += h * relief;
	wpos.y += h * relief;
}

void fragment() {
	vec2 p = wpos.xz;
	float e = 0.35;
	float h = height(p);
	float hx = height(p + vec2(e, 0.0));
	float hz = height(p + vec2(0.0, e));
	vec3 n = normalize(vec3(-(hx - h) / e * relief, 1.0, -(hz - h) / e * relief));
	float up = clamp(n.y, 0.0, 1.0);
	// painted like the lobes: bright crowns, a lapis-grey band on the flanks,
	// and the light inside the cloud glowing up from the gaps, gold at the
	// cloud's edge, deepening to rose and violet further down
	vec2 q = q_of(p);
	float gap = clamp(-max(puffs2(q).y, puffs2(q * 2.3 + 7.1).y * 0.8), 0.0, 1.0);
	float in_gap = 1.0 - smoothstep(0.0, 0.04, h);
	float crown_k = smoothstep(0.3, 0.8, h) * smoothstep(0.5, 0.95, up);
	vec3 flank_c = mix(sky_tint * 0.8, crown * 0.95, smoothstep(0.35, 0.9, up));
	// the flanks low on each puff catch the glow from below
	flank_c = mix(flank_c, glow * 1.1, (1.0 - smoothstep(0.0, 0.3, h)) * 0.6);
	vec3 c = mix(flank_c, crown * 1.1, crown_k) * crown_energy;
	vec3 inner = mix(glow * 1.25, deep_glow, smoothstep(0.0, 0.35, gap));
	inner = mix(inner, vec3(0.45, 0.28, 0.55), smoothstep(0.35, 0.9, gap) * 0.7);
	c = mix(c, inner * glow_energy, in_gap);
	float hollow = in_gap;
	// a thin warm rim where each puff turns away
	c += glow * pow(1.0 - up, 3.0) * 0.4 * (1.0 - hollow);
	// war-light far below (decay)
	float flick = 0.5 + 0.5 * sin(time_s * 7.0 + p.x * 0.05) * sin(time_s * 3.1 + p.y * 0.07);
	c += war_col * war * hollow * flick * 1.5;
	// the slot over the human world (descent): the clouds part over warm earth
	if (slot_radius > 0.0) {
		float ds = length((p - slot_center) * vec2(0.6, 1.0));
		float open = 1.0 - smoothstep(slot_radius * 0.6, slot_radius, ds + (h - 0.5) * slot_radius * 0.5);
		// fields of ochre and barley under an ordinary dusk, whitewashed houses
		vec2 fp = (p - slot_center) * 0.9;
		vec2 fc = floor(fp + vec2(0.0, floor(fp.x) * 0.37));
		float fr = hash22(fc).x;
		vec3 field = mix(earth_col, vec3(0.55, 0.62, 0.28), step(0.6, fr));
		field = mix(field, vec3(0.78, 0.55, 0.32), step(0.85, fr));
		vec2 ff = fract(fp + vec2(0.0, floor(fp.x) * 0.37));
		field *= 0.85 + 0.15 * smoothstep(0.0, 0.06, min(min(ff.x, ff.y), min(1.0 - ff.x, 1.0 - ff.y)));
		float house = step(0.93, hash22(fc + 13.0).y) * step(0.35, ff.x) * step(ff.x, 0.6) * step(0.4, ff.y) * step(ff.y, 0.6);
		field = mix(field, vec3(1.0, 0.97, 0.9), house);
		float well = smoothstep(0.0, slot_radius, ds);
		field *= mix(1.1, 0.55, well);
		c = mix(c, field, open);
	}
	// melt into the sky's lower band with distance
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float far = smoothstep(horizon_dist * 0.3, horizon_dist, dist);
	c = mix(c, horizon * 1.15, far);
	c = mix(c, vec3(0.42, 0.45, 0.48) * (0.6 + 0.4 * h), joyless * 0.75);
	ALBEDO = c * mix(0.5, 1.0, light_level);
}
