// Malachite-green glazed roof tiles (P12) on a lathe roof: rows of round
// tiles along the slope (UV.y), courses around (UV.x), a gold edge at the
// eave. Glazed: low roughness, a little clear-coat.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 glaze : source_color = vec3(0.18, 0.56, 0.36);
uniform vec3 glaze_dark : source_color = vec3(0.05, 0.25, 0.16);
uniform vec3 gold : source_color = vec3(1.0, 0.76, 0.36);
uniform float courses = 48.0;
uniform float rows = 10.0;
uniform float eave_band = 0.06;
uniform float emission_energy = 0.12;
uniform float light_level = 1.0;
uniform float joyless = 0.0;

void fragment() {
	vec2 t = vec2(UV.x * courses, UV.y * rows);
	float across = abs(fract(t.x) - 0.5) * 2.0;
	float round_tile = sqrt(max(0.0, 1.0 - across * across));
	float lap = fract(t.y);
	vec3 c = mix(glaze_dark, glaze, round_tile * (0.6 + 0.4 * lap));
	float eave = 1.0 - smoothstep(eave_band, eave_band + 0.01, UV.y);
	float ridge = smoothstep(0.97, 0.98, UV.y);
	c = mix(c, gold, max(eave, ridge));
	c = mix(c, vec3(0.4, 0.42, 0.4), joyless * 0.5);
	ALBEDO = c;
	METALLIC = max(eave, ridge);
	ROUGHNESS = mix(0.18, 0.25, max(eave, ridge));
	CLEARCOAT = 0.5;
	CLEARCOAT_ROUGHNESS = 0.1;
	vec3 nrm = normalize(vec3((fract(t.x) - 0.5) * 1.6 * round_tile, (lap - 0.5) * 0.5, 1.0));
	NORMAL_MAP = nrm * 0.5 + 0.5;
	EMISSION = c * emission_energy * light_level;
}
