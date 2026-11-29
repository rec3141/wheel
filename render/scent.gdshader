shader_type spatial;
// Dog scent ribbons: additive strips laid along creatures' recent paths
// (render/world_view.gd builds them from entity.state.trail). Vertex colour
// alpha carries the trail's age fade; UV.x is metres along the path, UV.y
// across the strip. Drawn as drifting particle blobs, occluded by walls.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform float time_s = 0.0;
uniform float motion_scale = 1.0;
uniform float strength = 1.0;

void vertex() {
	float t = time_s * motion_scale;
	VERTEX.y += 0.12 * sin(UV.x * 1.7 + t * 1.5) * (0.4 + motion_scale * 0.6);
}

void fragment() {
	float t = time_s * motion_scale;
	// motes: one per third of a metre, jittered across the strip, drifting along
	float u = UV.x * 3.0 - t * 0.8;
	float cell = floor(u);
	float h = fract(sin(cell * 12.9898) * 43758.5453);
	float cy = 0.5 + (h - 0.5) * 0.55;
	vec2 d = vec2(fract(u) - 0.5, (UV.y - cy) * 1.8);
	float mote = smoothstep(0.32, 0.08, length(d));
	float thread = smoothstep(0.12, 0.0, abs(UV.y - 0.5)) * 0.3;
	float a = COLOR.a * strength * (mote + thread);
	ALBEDO = COLOR.rgb * a;
}
