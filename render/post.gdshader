shader_type canvas_item;
// Final pass over the low-res world image (drawn nearest-neighbour upscaled).
// Palette quantisation with ordered dither, then the realm's effect chain.
// Realm effects are added as functions here, switched by uniforms that the
// realm profile sets (see render/pipeline.gd). The safety limiter runs last
// in its own pass (render/safety.gdshader).

uniform sampler2D palette : filter_nearest;   // 1 x N strip; empty = no quantise
uniform int palette_size = 0;
uniform float dither = 0.0;                    // 0..1 ordered dither strength
uniform vec2 src_size = vec2(320.0, 180.0);    // internal resolution
uniform float fisheye = 0.0;                   // cow/animal lens, 0..1
uniform float saturation = 1.0;
uniform vec4 grade : source_color = vec4(1.0);  // multiply
uniform float vignette = 0.0;
uniform float motion_scale = 1.0;              // reduced motion scales effects

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[i.y * 4 + i.x]) + 0.5) / 16.0 - 0.5;
}

vec3 nearest_palette(vec3 c) {
	vec3 best = c;
	float bd = 1e9;
	for (int i = 0; i < 64; i++) {
		if (i >= palette_size) break;
		vec3 p = texture(palette, vec2((float(i) + 0.5) / float(palette_size), 0.5)).rgb;
		vec3 d = c - p;
		float dd = dot(d * vec3(0.3, 0.59, 0.11), d);
		if (dd < bd) { bd = dd; best = p; }
	}
	return best;
}

void fragment() {
	vec2 uv = UV;
	if (fisheye > 0.0) {
		vec2 cc = uv * 2.0 - 1.0;
		float r2 = dot(cc, cc);
		cc *= 1.0 + fisheye * motion_scale * 0.35 * r2;
		uv = cc * 0.5 + 0.5;
	}
	vec3 c = texture(TEXTURE, uv).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation) * grade.rgb;
	if (vignette > 0.0) {
		vec2 v = uv * 2.0 - 1.0;
		c *= 1.0 - vignette * dot(v, v) * 0.5;
	}
	if (palette_size > 0) {
		vec2 px = floor(uv * src_size);
		c = nearest_palette(c + dither * bayer4(px) * 0.25);
	}
	COLOR = vec4(c, 1.0);
}
