// P5: water of light. Clear, faintly gold water over a glowing gold-sand bed;
// you see all the way down and the bottom shines. The waves are the thin
// painted wave lines of the Taima mandalas, not an ocean: a stylised sine-band
// normal plus faint gold line glints. Alpha-blended so the web build draws it
// the same way (no screen texture needed); the bed below carries the light.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.98, 0.86, 0.58);
uniform vec3 line_col : source_color = vec3(1.0, 0.85, 0.5);
uniform float clarity = 0.18;
uniform float line_scale = 0.9;
uniform float line_strength = 0.35;
uniform float wave = 0.18;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float joyless = 0.0;
uniform vec3 dull : source_color = vec3(0.35, 0.42, 0.42);

varying vec3 wpos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float lines(vec2 p, float t) {
	// arcs of painted wave lines: bands bent by low noise, drifting slowly
	float warp = vnoise(p * 0.15) * 6.0 + vnoise(p * 0.5 + 3.0) * 1.2;
	float b = p.x * line_scale * 0.6 + p.y * line_scale * 0.25 + warp + t;
	return b;
}

void fragment() {
	float t = time_s * 0.15 * motion;
	vec2 p = wpos.xz;
	float b = lines(p, t);
	float s = sin(b * 6.2831);
	// normal: gentle slopes across each band
	vec2 grad = vec2(cos(b * 6.2831) * 0.6, cos(b * 6.2831) * 0.25) * wave;
	grad += (vec2(vnoise(p * 1.7 + t), vnoise(p * 1.7 - t + 5.0)) - 0.5) * wave * 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-grad.x, 1.0, -grad.y)), 0.0)).xyz);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
	float crest = smoothstep(0.92, 0.995, s) * (0.4 + 0.6 * vnoise(p * 0.8 + 11.0));
	vec3 c = mix(tint, dull, joyless * 0.8);
	ALBEDO = c * 0.2;
	ROUGHNESS = 0.03;
	METALLIC = 0.0;
	SPECULAR = 0.55;
	EMISSION = line_col * crest * line_strength * light_level * (1.0 - joyless);
	ALPHA = clamp(clarity + fres * 0.85 + crest * 0.3, 0.0, 0.97);
}
