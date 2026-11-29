// P19: thangka cloud lobes. Every lobe is a sphere instance and carries its
// own gradient: white crown, a pale blue-grey band at its inner lower edge,
// a thin pink or gold rim; never a cast shadow. Painted, so unshaded: the
// light is in the paint. COLOR.a = how much the lobe sits in the glow below
// (warms its underside). INSTANCE_CUSTOM.x = phase for a slow breath.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

uniform vec3 top : source_color = vec3(0.99, 0.97, 0.94);
uniform vec3 shade : source_color = vec3(0.72, 0.77, 0.88);
uniform vec3 under : source_color = vec3(1.0, 0.80, 0.70);
uniform vec3 rim : source_color = vec3(1.0, 0.72, 0.62);
uniform float energy = 1.15;
uniform float rim_power = 3.0;
uniform float rim_strength = 0.55;
uniform float breathe = 0.03;
uniform float time_s = 0.0;
uniform float motion = 1.0;
uniform float light_level = 1.0;
uniform float joyless = 0.0;
uniform vec3 dull : source_color = vec3(0.55, 0.58, 0.60);

varying vec3 onorm;
varying float warm;

void vertex() {
	onorm = NORMAL;
	warm = COLOR.a;
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	VERTEX *= 1.0 + breathe * sin(time_s * 0.35 * motion + ph) * motion;
}

void fragment() {
	float y = onorm.y;
	// white above, the painted inner band just below the equator, warm glow under
	float band = smoothstep(0.15, -0.25, y) * (1.0 - smoothstep(-0.55, -0.95, y) * 0.35);
	vec3 c = mix(top, shade, band * 0.85);
	c = mix(c, under, smoothstep(-0.45, -1.0, y) * warm);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float r = pow(1.0 - ndv, rim_power);
	c = mix(c, rim * 1.25, r * rim_strength * (0.4 + 0.6 * smoothstep(-0.2, 0.5, y)));
	c = mix(c, dull * (0.5 + 0.5 * smoothstep(-0.5, 0.5, y)), joyless * 0.7);
	ALBEDO = c * energy * mix(0.55, 1.0, light_level);
}
