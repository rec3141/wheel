// The dance stage's carpet (Taima dance stage, met_45594 detail): a round red
// carpet with gold borders, a ring of lotus petals and a central rosette.
// UV: a disc, centre at (0.5, 0.5).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 red : source_color = vec3(0.72, 0.10, 0.08);
uniform vec3 red_dark : source_color = vec3(0.42, 0.04, 0.05);
uniform vec3 gold : source_color = vec3(1.0, 0.76, 0.36);
uniform vec3 green : source_color = vec3(0.12, 0.45, 0.32);
uniform vec3 blue : source_color = vec3(0.10, 0.25, 0.62);
uniform float emission_energy = 0.25;
uniform float light_level = 1.0;
uniform float joyless = 0.0;
uniform float stays = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float aa = fwidth(r) * 1.5;
	vec3 c = mix(red, red_dark, 0.35 + 0.35 * sin(r * 40.0) * sin(a * 24.0));
	float metal = 0.0;
	// borders
	float b1 = smoothstep(0.93 - aa, 0.93, r) * (1.0 - smoothstep(0.985 - aa, 0.985, r));
	float b2 = smoothstep(0.80 - aa, 0.80, r) * (1.0 - smoothstep(0.815 - aa, 0.815, r));
	float band = smoothstep(0.815, 0.82, r) * (1.0 - smoothstep(0.93, 0.935, r));
	// ring of lotus petals in the band
	float pa = fract(a / 6.2831 * 32.0) - 0.5;
	float petal = 1.0 - smoothstep(0.3, 0.33, abs(pa) / max(0.01, 1.0 - (r - 0.82) / 0.11));
	c = mix(c, blue, band);
	c = mix(c, mix(vec3(1.0, 0.8, 0.82), vec3(1.0), 0.5), band * petal * step(r, 0.92));
	c = mix(c, gold, max(b1, b2));
	metal = max(b1, b2);
	// rosette at the centre: eight lobes of green and gold
	float ro = 0.22 + 0.06 * cos(a * 8.0);
	float rose = 1.0 - smoothstep(ro - aa, ro, r);
	c = mix(c, green, rose);
	float rose2 = 1.0 - smoothstep(0.1 + 0.03 * cos(a * 8.0 + 0.4) - aa, 0.1 + 0.03 * cos(a * 8.0 + 0.4), r);
	c = mix(c, gold, rose2);
	metal = max(metal, rose2);
	// scattered gold flowers in the field
	vec2 g = fract(p * 6.0) - 0.5;
	float fl = 1.0 - smoothstep(0.08, 0.1, length(g) * (1.0 + 0.4 * cos(atan(g.y, g.x) * 5.0)));
	c = mix(c, gold, fl * 0.7 * step(r, 0.78) * step(0.26, r));
	c = mix(c, c * vec3(0.6, 0.55, 0.5), joyless * 0.6);
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = mix(0.85, 0.3, metal);
	EMISSION = c * emission_energy * light_level;
}
