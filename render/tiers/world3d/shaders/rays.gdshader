// P21: rays from everything. Hair-thin additive light planes (ray fans over
// lotuses, the tower of rays over the pond). UV.y = 0 at the source, 1 at the
// end; UV.x across. Each ray flickers by its own phase (mesh COLOR.r).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 col : source_color = vec3(1.0, 0.85, 0.55);
uniform float energy = 0.6;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float thin = 0.0;

varying float ph;

void vertex() {
	ph = COLOR.r;
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = (1.0 - UV.y) * smoothstep(0.0, 0.05, UV.y);
	float fl = 0.65 + 0.35 * sin(time_s * (0.7 + ph * 1.3) * motion + ph * 40.0);
	float a = pow(across, 3.0) * pow(along, 1.5) * fl;
	ALBEDO = col * energy * a * light_level * (1.0 - thin * 0.8);
}
