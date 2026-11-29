// White marble-pearl with an inner glow (Airavata, P28): ivory albedo, soft
// specular, a warm translucent glow strongest where the form thins at its
// silhouette (fresnel), a faint nacre shimmer. Gold caparison where mesh
// COLOR.g = 1, red cloth where COLOR.r = 1 (and g = 0).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 ivory : source_color = vec3(0.98, 0.95, 0.90);
uniform vec3 glow : source_color = vec3(1.0, 0.78, 0.62);
uniform vec3 rim_col : source_color = vec3(1.0, 0.72, 0.55);
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.30);
uniform vec3 cloth : source_color = vec3(0.78, 0.10, 0.08);
uniform float inner = 0.28;
uniform float rim = 1.1;
uniform float light_level = 1.0;
uniform float body_light = 1.0;
uniform float joyless = 0.0;
uniform float time_s = 0.0;

varying vec3 vc;
varying vec3 opos;

void vertex() {
	vc = COLOR.rgb;
	opos = VERTEX;
}

void fragment() {
	float is_gold = vc.g * (1.0 - step(0.99, vc.r) * step(0.99, vc.b));
	float is_cloth = step(0.5, vc.r) * (1.0 - step(0.5, vc.g));
	float is_inner = step(0.5, vc.b) * (1.0 - step(0.5, vc.r));
	float is_eye = step(0.2, vc.r) * step(vc.r, 0.4);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fr = pow(1.0 - ndv, 2.5);
	float nacre = 0.5 + 0.5 * sin(dot(opos, vec3(3.1, 2.3, 1.7)) * 4.0 + time_s * 0.2);
	vec3 c = ivory * (0.96 + 0.04 * nacre);
	c = mix(c, cloth, is_cloth);
	c = mix(c, gold, is_gold);
	c = mix(c, vec3(0.95, 0.62, 0.62), is_inner);
	c = mix(c, vec3(0.06, 0.04, 0.05), is_eye);
	// soft painted shading: the undersides of each form a little warmer and darker
	float under = smoothstep(0.2, -0.8, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	c *= mix(1.0, 0.78, under * (1.0 - is_gold));
	ALBEDO = c;
	METALLIC = is_gold;
	ROUGHNESS = mix(0.38, 0.3, is_gold);
	SPECULAR = 0.5;
	vec3 em = mix(glow * inner, c * 0.25, max(is_gold, is_cloth)) + rim_col * fr * rim * (1.0 - is_cloth * 0.6);
	em = mix(em, vec3(0.3, 0.3, 0.32) * 0.3, joyless * 0.8);
	EMISSION = em * light_level * body_light;
}
