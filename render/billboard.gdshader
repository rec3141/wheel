shader_type spatial;
// Y-axis billboard sprite with dithered alpha (no sorting needed), fog and tint.
// mode 1 (bat): write depth-encoded class 6 (shape) or 7 (marked: the
// creature in trouble) for the echo edges in render/post.gdshader.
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
uniform int mode = 0;
uniform float mark = 0.0;
uniform vec4 lamp_pos[4];
uniform vec4 lamp_col[4];
uniform int lamp_count = 0;
uniform float lamp_reach = 6.0;
uniform float lamp_gain = 0.5;
uniform float fade = 0.0;      // god-realm melt: shapes fade out

varying float vdist;
varying vec3 wpos;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 world = origin + right * VERTEX.x * size.x + vec3(0.0, 1.0, 0.0) * (VERTEX.y + 0.5) * size.y;
	wpos = world;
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
	if (c.a * alpha * (1.0 - fade) < bayer4(FRAGCOORD.xy)) {
		discard;
	}
	if (mode == 1) {
		float q = clamp(0.5 / max(vdist, 0.5), 0.0, 1.0);
		ALBEDO = vec3(floor(q * 255.0) / 255.0, fract(q * 255.0), (mark > 0.5 ? 7.0 : 6.0) / 8.0);
	} else {
		vec3 col = c.rgb * mix(light, 1.0, glow);
		for (int i = 0; i < 4; i++) {
			if (i >= lamp_count) break;
			float d = length(wpos - lamp_pos[i].xyz);
			float f = max(0.0, 1.0 - d / lamp_reach);
			float a = lamp_pos[i].w * lamp_gain * f * f;
			col += c.rgb * lamp_col[i].rgb * a * (1.0 - glow);
		}
		float f = clamp((vdist - fog_start) / max(0.001, fog_end - fog_start), 0.0, 1.0) * (1.0 - glow);
		ALBEDO = mix(col, fog_color.rgb, f);
	}
}
