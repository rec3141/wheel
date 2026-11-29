shader_type canvas_item;
// The realm post chain: one pass over the low-res world image, drawn into the
// post SubViewport at the world's resolution and then upscaled nearest by the
// safety pass (render/safety.gdshader). Every effect is switched and scaled by
// uniforms that render/pipeline.gd sets from the realm profile ("post" list +
// "post_params"). `motion_scale` (reduced motion) scales the moving and
// flashing part of every effect to ~30%; the information an effect carries
// (the bat's outlines, the dog's palette) is never removed, so rules hold.
//
// Order: lens -> source (world colour, or the bat's echo decode) -> sharpen
// -> bloom -> dichromat, saturation, grade -> vignette -> sterile HUD
// -> melt feedback -> palette + dither -> rebirth cross-fade -> flash.

uniform sampler2D src : filter_nearest, repeat_disable;  // the world image (set by Pipeline)
uniform sampler2D palette : filter_nearest;   // N x 1 strip; empty = no quantise
uniform int palette_size = 0;
uniform float dither = 0.0;                    // 0..1 ordered dither strength
uniform vec2 src_size = vec2(320.0, 180.0);    // internal resolution
uniform float fisheye = 0.0;                   // cow/animal lens, 0..1
uniform float saturation = 1.0;
uniform vec4 grade : source_color = vec4(1.0);  // multiply
uniform float vignette = 0.0;
uniform float motion_scale = 1.0;              // reduced motion scales effects
uniform float time_s = 0.0;

// Bat echolocation. The world was rendered depth-encoded (world.gdshader
// mode 1): R,G = 16-bit 0.5/distance, B = surface class / 8.
uniform float fx_echo = 0.0;
uniform float click_age[4];                    // seconds since each click; < 0 = none
uniform float echo_speed = 12.0;               // ring speed, m/s
uniform float echo_fade = 2.0;                 // outline fade, s
uniform float echo_range = 22.0;               // m
uniform float echo_fill = 0.06;                // faint surface fill behind the ring
uniform float echo_front = 0.8;                // brightness of the ring's wavefront
uniform float echo_edge = 0.05;                // relative laplacian threshold
uniform vec4 echo_color : source_color = vec4(0.62, 0.8, 1.0, 1.0);
uniform vec4 echo_mark_color : source_color = vec4(1.0, 0.72, 0.3, 1.0);

// Dog: dichromat (deuteranope) simulation, 0..1.
uniform float fx_dichromat = 0.0;
// Moth: bloom on lights.
uniform float fx_bloom = 0.0;
uniform float bloom_threshold = 0.6;
uniform float bloom_radius = 10.0;             // in source pixels
// Asura: unsharp mask and the sterile HUD overlay.
uniform float fx_sharpen = 0.0;
uniform float fx_sterile = 0.0;
uniform vec4 sterile_color : source_color = vec4(0.7, 0.95, 1.0, 1.0);
// God realm melt: the previous output of this pass, warped and blended in.
uniform float melt = 0.0;                      // 0..1 feedback strength
uniform float melt_warp = 1.0;
uniform sampler2D prev_frame : filter_linear, repeat_disable;
// Rebirth: the previous realm's last frame, cross-faded out (1 = all old).
uniform float xfade = 0.0;
uniform sampler2D xfade_tex : filter_linear;
// Screen flash (god-realm ending etc.); the safety pass limits it.
uniform vec4 flash : source_color = vec4(0.0);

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

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// --- bat ---------------------------------------------------------------
vec2 echo_sample(sampler2D t, vec2 uv) {
	vec3 e = texture(t, uv).rgb;
	return vec2(e.r + e.g / 255.0, floor(e.b * 8.0 + 0.5));   // (q, class)
}

vec3 echo_image(sampler2D t, vec2 uv, vec2 px) {
	vec2 c = echo_sample(t, uv);
	if (c.x <= 0.0) {
		return vec3(0.0);
	}
	vec2 n0 = echo_sample(t, uv + vec2(px.x, 0.0));
	vec2 n1 = echo_sample(t, uv - vec2(px.x, 0.0));
	vec2 n2 = echo_sample(t, uv + vec2(0.0, px.y));
	vec2 n3 = echo_sample(t, uv - vec2(0.0, px.y));
	// 1/distance is affine across a plane, so its laplacian is ~0 on faces
	// and spikes at creases and depth steps.
	float lap = abs(4.0 * c.x - n0.x - n1.x - n2.x - n3.x) / c.x;
	float edge = smoothstep(echo_edge, echo_edge * 2.5, lap);
	bool cls_edge = n0.y != c.y || n1.y != c.y || n2.y != c.y || n3.y != c.y;
	if (cls_edge) edge = 1.0;
	float mark = (c.y > 6.5 || n0.y > 6.5 || n1.y > 6.5 || n2.y > 6.5 || n3.y > 6.5) ? 1.0 : 0.0;
	float d = 0.5 / c.x;
	float best = 0.0;
	float front = 0.0;
	if (d < echo_range) {
		for (int i = 0; i < 4; i++) {
			float a = click_age[i];
			if (a < 0.0) continue;
			float ta = a - d / echo_speed;            // seconds since the ring reached here
			if (ta < 0.0 || ta > echo_fade) continue;
			float vis = 1.0 - ta / echo_fade;
			best = max(best, vis * vis);
			front = max(front, exp(-ta * ta * 60.0));
		}
	}
	float range_fade = 1.0 - smoothstep(echo_range * 0.7, echo_range, d);
	float lit = best * range_fade;
	vec3 col = mix(echo_color.rgb, echo_mark_color.rgb, mark);
	vec3 o = col * edge * lit;
	o += echo_color.rgb * echo_fill * lit;
	o += col * front * range_fade * echo_front * motion_scale * (0.25 + 0.75 * edge);
	return o;
}

// --- moth ----------------------------------------------------------------
vec3 bloom_at(sampler2D t, vec2 uv, vec2 px) {
	vec3 acc = vec3(0.0);
	float wsum = 0.0;
	// golden-angle spiral, 24 taps
	for (int i = 0; i < 24; i++) {
		float fi = float(i) + 0.5;
		float r = sqrt(fi / 24.0) * bloom_radius;
		float a = fi * 2.39996;
		vec2 o = vec2(cos(a), sin(a)) * r * px;
		vec3 s = texture(t, uv + o).rgb;
		float w = 1.0 - r / (bloom_radius + 1.0);
		acc += max(s - vec3(bloom_threshold), vec3(0.0)) * w;
		wsum += w;
	}
	return acc / max(wsum, 1e-3) * 2.5;
}

// --- asura ----------------------------------------------------------------
float sterile_overlay(vec2 uv) {
	vec2 p = uv * src_size;
	float lw = max(1.5, src_size.y / 300.0);      // line width, resolution independent
	float o = 0.0;
	// corner brackets
	vec2 m = min(p, src_size - p);
	float arm = src_size.y * 0.08;
	float inset = src_size.y * 0.05;
	vec2 q = m - vec2(inset);
	if (q.x >= 0.0 && q.y >= 0.0 && ((q.x < lw && q.y < arm) || (q.y < lw && q.x < arm))) o = 1.0;
	// centre range box
	vec2 c = abs(p - src_size * 0.5);
	vec2 bx = src_size * vec2(0.07, 0.09);
	if ((abs(c.x - bx.x) < lw * 0.5 && c.y < bx.y && c.y > bx.y * 0.45) || (abs(c.y - bx.y) < lw * 0.5 && c.x < bx.x && c.x > bx.x * 0.45)) o = 1.0;
	// heading ticks along the top
	float tick_gap = src_size.x / 40.0;
	if (p.y > inset && p.y < inset + arm * 0.4 && mod(p.x, tick_gap) < lw && abs(p.x - src_size.x * 0.5) < src_size.x * 0.3) o = max(o, 0.7);
	// scanlines
	o = max(o, (mod(p.y, lw * 3.0) < lw ? 0.15 : 0.0));
	return o;
}

void fragment() {
	vec2 uv = UV;
	vec2 px = 1.0 / src_size;
	if (fisheye > 0.0) {
		vec2 cc = uv * 2.0 - 1.0;
		float r2 = dot(cc, cc);
		cc *= 1.0 + fisheye * motion_scale * 0.35 * r2;
		uv = cc * 0.5 + 0.5;
	}
	vec3 c;
	if (fx_echo > 0.5) {
		c = echo_image(src, uv, px);
	} else {
		c = texture(src, uv).rgb;
		if (fx_sharpen > 0.0) {
			vec3 n = texture(src, uv + vec2(px.x, 0.0)).rgb + texture(src, uv - vec2(px.x, 0.0)).rgb
				+ texture(src, uv + vec2(0.0, px.y)).rgb + texture(src, uv - vec2(0.0, px.y)).rgb;
			c = clamp(c + fx_sharpen * (4.0 * c - n) * 0.5, 0.0, 1.0);
		}
		if (fx_bloom > 0.0) {
			// the halo breathes a little; reduced motion keeps a steady, softer glow
			float breathe = 1.0 + 0.15 * sin(time_s * 2.3) * motion_scale;
			c += bloom_at(src, uv, px) * fx_bloom * mix(0.5, 1.0, motion_scale) * breathe;
		}
	}
	if (fx_dichromat > 0.0) {
		// Machado et al. 2009, deuteranopia severity 1.0: the world in blue and yellow.
		mat3 deut = mat3(vec3(0.367322, 0.280085, -0.011820), vec3(0.860646, 0.672501, 0.042940), vec3(-0.227968, 0.047413, 0.968881));
		c = mix(c, clamp(deut * c, 0.0, 1.0), fx_dichromat);
	}
	float l = luma(c);
	c = mix(vec3(l), c, saturation) * grade.rgb;
	if (vignette > 0.0) {
		vec2 v = uv * 2.0 - 1.0;
		c *= 1.0 - vignette * dot(v, v) * 0.5;
	}
	if (fx_sterile > 0.0) {
		c = mix(c, sterile_color.rgb, sterile_overlay(UV) * fx_sterile * 0.7);
	}
	if (melt > 0.0) {
		float k = clamp(melt * motion_scale, 0.0, 0.97);
		vec2 w = vec2(sin(UV.y * 9.0 + time_s * 0.7) + 0.5 * sin(UV.y * 23.0 - time_s * 1.3),
			-1.0 + 0.3 * sin(UV.x * 7.0 + time_s * 0.5));
		vec2 puv = UV + w * px * melt_warp * (0.4 + melt);
		vec3 prev = texture(prev_frame, puv).rgb;
		c = mix(c, prev, k);
	}
	if (palette_size > 0) {
		vec2 pp = floor(UV * src_size);
		c = nearest_palette(c + dither * bayer4(pp) * 0.25);
	} else if (dither > 0.0) {
		vec2 pp = floor(UV * src_size);
		c = floor(c * 15.0 + 0.5 + dither * bayer4(pp)) / 15.0;
	}
	if (xfade > 0.0) {
		c = mix(c, texture(xfade_tex, UV).rgb, xfade);
	}
	if (flash.a > 0.0) {
		c = mix(c, flash.rgb, flash.a);
	}
	COLOR = vec4(c, 1.0);
}
