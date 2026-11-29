shader_type spatial;
// Walls, floors, ceilings. Unlit texture, distance fog, realm light level.
// Extras used by profiles:
//  - mode 1 (bat): write 16-bit 0.5/distance in R,G and a surface class in B
//    for render/post.gdshader's echo edges, instead of colour.
//  - lamps (moth): up to 4 point lights add warm light near light entities.
//  - fade (god-realm melt): blend toward fade_color.
//  - shimmer: seam shimmer near the border of a Pig-swapped slot.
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
uniform vec4 slot_rect = vec4(0.0);   // x0, z0, x1, z1 in metres
uniform int mode = 0;
uniform float cls = 0.0;              // 0 = from geometry; 5 = door
uniform vec4 lamp_pos[4];             // xyz, w = intensity
uniform vec4 lamp_col[4];
uniform int lamp_count = 0;
uniform float lamp_reach = 6.0;
uniform float lamp_gain = 0.5;
uniform float fade = 0.0;
uniform vec4 fade_color : source_color = vec4(1.0, 0.95, 0.8, 1.0);

varying float vdist;
varying vec3 wpos;

void vertex() {
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (mode == 1) {
		vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
		float k = cls;
		if (k < 0.5) {
			if (abs(n.y) > 0.7) {
				k = wpos.y < 0.01 ? 1.0 : 2.0;
			} else {
				k = abs(n.x) > abs(n.z) ? 3.0 : 4.0;
			}
		}
		float q = clamp(0.5 / max(vdist, 0.5), 0.0, 1.0);
		float hi = floor(q * 255.0) / 255.0;
		float lo = fract(q * 255.0);
		ALBEDO = vec3(hi, lo, k / 8.0);
	} else {
		vec4 c = texture(albedo, UV) * tint;
		vec3 col = c.rgb * light;
		for (int i = 0; i < 4; i++) {
			if (i >= lamp_count) break;
			float d = length(wpos - lamp_pos[i].xyz);
			float f = max(0.0, 1.0 - d / lamp_reach);
			float a = lamp_pos[i].w * lamp_gain * f * f;
			col += c.rgb * lamp_col[i].rgb * a;
		}
		if (shimmer > 0.0) {
			float e = min(min(wpos.x - slot_rect.x, slot_rect.z - wpos.x), min(wpos.z - slot_rect.y, slot_rect.w - wpos.z));
			float near_seam = 1.0 - smoothstep(0.0, 2.5, e);
			float s = sin(UV.y * 40.0 + time_s * 6.0 + wpos.x * 3.0 + wpos.z * 3.0) * 0.5 + 0.5;
			col += vec3(0.38, 0.3, 0.55) * s * shimmer * near_seam;
		}
		float f = clamp((vdist - fog_start) / max(0.001, fog_end - fog_start), 0.0, 1.0);
		col = mix(col, fog_color.rgb, f);
		ALBEDO = mix(col, fade_color.rgb, fade);
	}
}
