// P17: halos as shapes, not smears. A camera-facing quad (or body-fixed with
// billboard = 0) drawing one of the painted halo types:
//   kind 0: flat dark disc with a gold rim and a faint inner gradient
//   kind 1: a burst of hair-fine gold spokes (anti-aliased, slowly flickering)
//   kind 2: concentric rainbow bands (white, pink, red, green, white) over a
//           dark blue-green aura (Tibetan Sukhavati)
// `thin` (decay: the body's light dims) thins the spokes and fades the rings.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform int kind = 2;
uniform float billboard = 1.0;
uniform vec3 gold : source_color = vec3(1.0, 0.8, 0.4);
uniform float energy = 1.6;
uniform float spokes = 360.0;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float thin = 0.0;
uniform float light_level = 1.0;
uniform float opacity = 1.0;

void vertex() {
	if (billboard > 0.5) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float aa = fwidth(r) * 1.5;
	vec3 c = vec3(0.0);
	float alpha = 0.0;
	if (kind == 0) {
		float disc = 1.0 - smoothstep(0.92 - aa, 0.92, r);
		float rimm = smoothstep(0.86 - aa, 0.86, r) * (1.0 - smoothstep(0.98 - aa, 0.98, r));
		c = mix(vec3(0.08, 0.10, 0.09) + gold * 0.15 * (1.0 - r), gold * energy, rimm);
		alpha = max(disc * 0.85, rimm);
	} else if (kind == 1) {
		float w = mix(0.35, 0.12, thin);
		float s = abs(fract(a / 6.2831 * spokes + sin(a * 3.0 + time_s * 0.2 * motion) * 0.02) - 0.5) * 2.0;
		float spoke = 1.0 - smoothstep(w, w + 0.3, s);
		float len = 0.6 + 0.4 * fract(sin(floor(a / 6.2831 * spokes) * 12.9898) * 43758.5453);
		spoke *= 1.0 - smoothstep(len - 0.1, len, r);
		spoke *= smoothstep(0.08, 0.2, r);
		c = gold * energy;
		alpha = spoke * (0.85 - 0.5 * r) * (1.0 - 0.6 * thin);
	} else {
		// rainbow rings over a dark aura, outermost first
		float aura = 1.0 - smoothstep(0.62 - aa, 0.62, r);
		vec3 ring_c[5] = vec3[5](vec3(1.0, 0.98, 0.95), vec3(1.0, 0.62, 0.72), vec3(0.92, 0.18, 0.16), vec3(0.18, 0.62, 0.38), vec3(1.0, 0.98, 0.95));
		float edges[6] = float[6](1.0, 0.93, 0.86, 0.79, 0.72, 0.65);
		c = mix(vec3(0.04, 0.2, 0.2), vec3(0.05, 0.28, 0.26), r);
		// fine gold rays in the aura
		float ray = abs(fract(a / 6.2831 * 120.0) - 0.5) * 2.0;
		c += gold * (1.0 - smoothstep(0.1, 0.3, ray)) * 0.5 * smoothstep(0.1, 0.6, r) * (1.0 - thin);
		alpha = aura * 0.92;
		for (int i = 0; i < 5; i++) {
			float band = smoothstep(edges[i + 1] - aa, edges[i + 1], r) * (1.0 - smoothstep(edges[i] - aa, edges[i], r));
			c = mix(c, ring_c[i] * energy * 0.7, band);
			alpha = max(alpha, band * (1.0 - thin * 0.5));
		}
	}
	ALBEDO = c * mix(0.4, 1.0, light_level);
	ALPHA = alpha * opacity;
}
