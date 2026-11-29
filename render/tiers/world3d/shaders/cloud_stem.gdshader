// P10: the S-curved cloud stems that carry pavilions (Taima mandalas):
// banded lengthwise in blue, red and white like cloud tails, breathing a
// little, dissolving into light at the base (UV.y = 0) where they rise from
// the cloud sea. UV.x runs around the stem, UV.y along it.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 c0 : source_color = vec3(0.16, 0.36, 0.78);
uniform vec3 c1 : source_color = vec3(0.95, 0.94, 0.90);
uniform vec3 c2 : source_color = vec3(0.86, 0.26, 0.18);
uniform vec3 c3 : source_color = vec3(0.30, 0.65, 0.55);
uniform float stripes = 9.0;
uniform float sway = 0.25;
uniform float emission_energy = 0.35;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float joyless = 0.0;

void vertex() {
	float k = UV.y * UV.y;
	VERTEX.x += sin(time_s * 0.4 * motion + VERTEX.y * 0.05) * sway * k * motion;
	VERTEX.z += cos(time_s * 0.33 * motion + VERTEX.y * 0.04) * sway * k * motion;
}

void fragment() {
	float s = fract(UV.x * stripes);
	int i = int(mod(floor(UV.x * stripes), 4.0));
	vec3 c = c1;
	if (i == 0) { c = c0; } else if (i == 2) { c = c2; }
	// soft painted edges between stripes, a fine dark line on each edge
	float edge = smoothstep(0.0, 0.06, s) * smoothstep(1.0, 0.94, s);
	c *= mix(0.55, 1.0, edge);
	float base = smoothstep(0.0, 0.18, UV.y);
	c = mix(vec3(1.0, 0.95, 0.9), c, base);
	c = mix(c, vec3(0.45, 0.47, 0.5), joyless * 0.6);
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.3;
	EMISSION = c * (emission_energy + (1.0 - base) * 1.2) * light_level;
}
