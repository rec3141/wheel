shader_type spatial;
// Y-axis billboard sprite with dithered alpha (no sorting needed), fog and tint.
render_mode unshaded, cull_disabled;

uniform sampler2D albedo : source_color, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha = 1.0;
uniform vec2 size = vec2(1.0, 1.6);
uniform vec4 fog_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float fog_start = 4.0;
uniform float fog_end = 30.0;
uniform float light = 1.0;
uniform float glow = 0.0;      // ignore fog/light (bardo lights, lures)

varying float vdist;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 world = origin + right * VERTEX.x * size.x + vec3(0.0, 1.0, 0.0) * (VERTEX.y + 0.5) * size.y;
	vec4 view = VIEW_MATRIX * vec4(world, 1.0);
	vdist = length(view.xyz);
	POSITION = PROJECTION_MATRIX * view;
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0;
}

void fragment() {
	vec4 c = texture(albedo, UV) * tint;
	if (c.a * alpha < bayer4(FRAGCOORD.xy)) {
		discard;
	}
	vec3 col = c.rgb * mix(light, 1.0, glow);
	float f = clamp((vdist - fog_start) / max(0.001, fog_end - fog_start), 0.0, 1.0) * (1.0 - glow);
	ALBEDO = mix(col, fog_color.rgb, f);
}
