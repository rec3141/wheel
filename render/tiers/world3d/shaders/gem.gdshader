// P2(a): the mass gem. Opaque (works with SDFGI, SSR and DOF, no sorting):
// fresnel and a strong specular; a faked faceted interior sampled along the
// refracted view ray, per channel with offset IORs (dispersion fringes);
// emission at grazing angles. `metal` = 1 makes gold or silver instead.
// MultiMesh: COLOR tints each instance, INSTANCE_CUSTOM.x is a phase for the
// wind sway (sway_amp metres at the tip, scaled by UV.y / height).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 base : source_color = vec3(0.3, 0.85, 0.6);
uniform vec3 deep : source_color = vec3(0.02, 0.2, 0.12);
uniform float metal = 0.0;
uniform float roughness = 0.06;
uniform float ior = 1.6;
uniform float dispersion = 0.06;
uniform float fire = 1.0;
uniform float glow = 0.35;
uniform float rim_glow = 1.2;
uniform float sway_amp = 0.0;
uniform float sway_hz = 0.25;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float body_light = 1.0;
uniform float joyless = 0.0;
uniform float wilt = 0.0;
uniform vec3 wilt_col : source_color = vec3(0.35, 0.22, 0.12);

varying vec3 obj_pos;
varying vec3 inst_tint;

float tri(float x) { return abs(fract(x) - 0.5) * 2.0; }

float facets(vec3 d) {
	// a crystal interior: sharp intersecting planes
	float a = tri(dot(d, vec3(0.81, 0.33, 0.48)) * 2.7);
	float b = tri(dot(d, vec3(-0.27, 0.91, 0.31)) * 3.3);
	float c = tri(dot(d, vec3(0.42, -0.36, 0.83)) * 2.1);
	float m = min(a, min(b, c));
	return pow(1.0 - m, 6.0) + 0.25 * pow(max(a * b, 0.0), 3.0);
}

void vertex() {
	obj_pos = VERTEX;
	inst_tint = COLOR.rgb;
	if (sway_amp > 0.0) {
		float ph = INSTANCE_CUSTOM.x * 6.2831;
		vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float s = sin(time_s * sway_hz * 6.2831 * motion + ph + wp.x * 0.3) * sway_amp * motion;
		VERTEX += vec3(s, 0.0, s * 0.6) * clamp(VERTEX.z + 0.5, 0.0, 1.5);
	}
}

void fragment() {
	vec3 tint = base * inst_tint;
	vec3 n = NORMAL;
	vec3 v = VIEW;
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	vec3 col;
	if (metal > 0.5) {
		ALBEDO = mix(tint, wilt_col, wilt * 0.8);
		METALLIC = 1.0;
		ROUGHNESS = roughness + wilt * 0.4;
		col = tint * (glow * 0.4 + fres * rim_glow * 0.5);
	} else {
		// refracted view ray into the stone, per channel
		vec3 r0 = refract(-v, n, 1.0 / (ior - dispersion));
		vec3 r1 = refract(-v, n, 1.0 / ior);
		vec3 r2 = refract(-v, n, 1.0 / (ior + dispersion));
		vec3 inner = vec3(facets(r0 + obj_pos * 0.4), facets(r1 + obj_pos * 0.4), facets(r2 + obj_pos * 0.4));
		vec3 body = mix(deep, tint, 0.55 + 0.45 * inner);
		ALBEDO = mix(body * 0.55, wilt_col, wilt);
		METALLIC = 0.0;
		ROUGHNESS = roughness + wilt * 0.5;
		SPECULAR = 0.9;
		col = tint * (inner * fire * 0.9 + glow) + tint * fres * rim_glow;
	}
	EMISSION = col * light_level * body_light * (1.0 - wilt) * (1.0 - 0.6 * joyless);
}
