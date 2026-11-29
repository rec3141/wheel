shader_type spatial;
// Walls, floors, ceilings. Unlit texture, distance fog, realm light level.
render_mode unshaded, cull_disabled;

uniform sampler2D albedo : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 fog_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float fog_start = 4.0;
uniform float fog_end = 30.0;
uniform float light = 1.0;
// Seam shimmer for Pig-swapped chunks (0 = off, 1 = full).
uniform float shimmer = 0.0;
uniform float time_s = 0.0;

varying float vdist;

void vertex() {
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec4 c = texture(albedo, UV) * tint;
	vec3 col = c.rgb * light;
	if (shimmer > 0.0) {
		float s = sin(UV.y * 40.0 + time_s * 6.0) * 0.5 + 0.5;
		col += vec3(0.25, 0.2, 0.35) * s * shimmer;
	}
	float f = clamp((vdist - fog_start) / max(0.001, fog_end - fog_start), 0.0, 1.0);
	ALBEDO = mix(col, fog_color.rgb, f);
}
