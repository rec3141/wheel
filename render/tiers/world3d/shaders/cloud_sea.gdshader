// P18: the cloud sea below the islands, lit from within. A heightfield of
// rounded puffs (two scales of cellular noise, slowly drifting); the crowns
// are pale and take the sky's lapis, the hollows between them glow gold-pink
// from the light inside the clouds; far away it melts into the sky's lower
// band. Decay dulls it and lets the asura war-light flicker up from below.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform vec3 crown : source_color = vec3(1.0, 0.97, 0.94);
uniform vec3 sky_tint : source_color = vec3(0.62, 0.70, 0.95);
uniform vec3 glow : source_color = vec3(1.0, 0.66, 0.42);
uniform vec3 deep_glow : source_color = vec3(0.95, 0.42, 0.50);
uniform vec3 horizon : source_color = vec3(1.0, 0.70, 0.45);
uniform float scale = 0.018;
uniform float relief = 14.0;
uniform float glow_energy = 1.6;
uniform float crown_energy = 1.05;
uniform float horizon_dist = 900.0;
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

// rounded puffs: 1 - distance to the nearest feature point
float puffs(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hash22(i + g);
			vec2 r = g + o - f;
			float rr = 0.55 + 0.45 * o.x;
			d = min(d, length(r) / rr);
		}
	}
	return sqrt(max(0.0, 1.0 - d * d));
}

float height(vec2 p) {
	vec2 q = p * scale + vec2(time_s * 0.004 * drift * motion, time_s * 0.0015 * drift * motion);
	float h = puffs(q) * 0.7 + puffs(q * 2.3 + 7.1) * 0.3 + puffs(q * 5.1 + 2.3) * 0.08;
	return h;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = height(wpos.xz);
	VERTEX.y += h * relief;
	wpos.y += h * relief;
}

void fragment() {
	vec2 p = wpos.xz;
	float e = 0.6;
	float h = height(p);
	float hx = height(p + vec2(e, 0.0));
	float hz = height(p + vec2(0.0, e));
	vec3 n = normalize(vec3(-(hx - h) / e * relief, 1.0, -(hz - h) / e * relief));
	// crowns: pale, tinted by the lapis above; hollows: the light inside
	float up = clamp(n.y, 0.0, 1.0);
	vec3 c = mix(crown, crown * sky_tint * 1.15, (1.0 - up) * 0.25) * crown_energy;
	float hollow = 1.0 - smoothstep(0.05, 0.55, h);
	vec3 inner = mix(glow, deep_glow, smoothstep(0.5, 1.0, hollow)) * glow_energy;
	c = mix(c, inner, hollow * 0.85);
	// rim light on each puff's edge
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	c += glow * pow(1.0 - up, 2.0) * 0.35;
	// war-light far below (decay)
	float flick = 0.5 + 0.5 * sin(time_s * 7.0 + p.x * 0.05) * sin(time_s * 3.1 + p.y * 0.07);
	c += war_col * war * hollow * flick * 1.5;
	// the slot over the human world (descent): the clouds part over warm earth
	if (slot_radius > 0.0) {
		float ds = length((p - slot_center) * vec2(0.6, 1.0));
		float open = 1.0 - smoothstep(slot_radius * 0.6, slot_radius, ds);
		c = mix(c, earth_col * (0.55 + 0.25 * h), open * 0.9);
	}
	// melt into the sky's lower band with distance
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float far = smoothstep(horizon_dist * 0.25, horizon_dist, dist);
	c = mix(c, horizon * 1.25, far);
	c = mix(c, vec3(0.42, 0.45, 0.48) * (0.6 + 0.4 * h), joyless * 0.75);
	ALBEDO = c * mix(0.5, 1.0, light_level);
}
