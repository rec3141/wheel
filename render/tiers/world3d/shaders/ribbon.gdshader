// Silk scarves, streamers and cloud tails: long ribbons that keep moving with
// no wind (bodies of light, P16; instrument ribbons, P24; cloud tails, P19).
// UV.y runs along the ribbon (0 = root): the flutter grows toward the tail.
// `stripes` > 0 draws the parallel stripes of a cloud tail.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 col : source_color = vec3(1.0, 0.6, 0.6);
uniform vec3 col2 : source_color = vec3(1.0, 0.95, 0.85);
uniform float stripes = 0.0;
uniform float flutter = 0.25;
uniform float flutter_hz = 0.5;
uniform float wavelength = 2.0;
uniform float self_light = 0.5;
uniform float body_light = 1.0;
uniform float light_level = 1.0;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float phase = 0.0;
uniform float unlit = 0.0;

void vertex() {
	float k = UV.y;
	float w = sin(k * 6.2831 * wavelength - time_s * flutter_hz * 6.2831 * motion + phase);
	float w2 = cos(k * 6.2831 * wavelength * 0.7 - time_s * flutter_hz * 4.0 * motion + phase * 1.7);
	VERTEX += NORMAL * w * flutter * k * motion + vec3(0.0, w2 * flutter * 0.4 * k * motion, 0.0);
}

void fragment() {
	vec3 c = col;
	if (stripes > 0.0) {
		float s = fract(UV.x * stripes);
		c = mix(col, col2, step(0.5, s));
		c *= mix(0.7, 1.0, smoothstep(0.0, 0.1, s) * smoothstep(1.0, 0.9, s));
	} else {
		c = mix(col, col2, smoothstep(0.85, 1.0, UV.x) + smoothstep(0.15, 0.0, UV.x));
	}
	ALBEDO = c;
	ROUGHNESS = 0.35;
	SPECULAR = 0.6;
	float ndv = abs(dot(NORMAL, VIEW));
	EMISSION = c * (self_light + (1.0 - ndv) * 0.4) * body_light * mix(0.6, 1.0, light_level) + c * unlit;
}
