shader_type spatial;
// Lays the small smoke picture over the full-size screen, keeping edges sharp where something solid is in
// front, and darkens the ground under thick smoke.
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D picture : filter_nearest, repeat_disable;
uniform sampler2D picture_depth : filter_nearest, repeat_disable;
uniform sampler3D lit : filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform mat4 to_air;
uniform vec3 corner;
uniform vec3 span;
uniform float shade = 0.6;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	v.xyz /= v.w;
	float far = min(-v.z, 1000.0);
	vec2 size = vec2(textureSize(picture, 0));
	vec2 at = SCREEN_UV * size - 0.5;
	ivec2 base = ivec2(floor(at));
	vec2 f = at - vec2(base);
	vec4 sum = vec4(0.0);
	float all_ = 0.0001;
	// Most of the screen has no smoke on it. A quick look at half the neighbours finds that out.
	ivec2 end = ivec2(size) - 1;
	vec4 any = texelFetch(picture, clamp(base, ivec2(0), end), 0) + texelFetch(picture, clamp(base + 1, ivec2(0), end), 0)
		+ texelFetch(picture, clamp(base + ivec2(-1, 2), ivec2(0), end), 0) + texelFetch(picture, clamp(base + ivec2(2, -1), ivec2(0), end), 0)
		+ texelFetch(picture, clamp(base + ivec2(1, 0), ivec2(0), end), 0) + texelFetch(picture, clamp(base + ivec2(0, 1), ivec2(0), end), 0);
	bool empty = any.r + any.g + any.b + any.a < 0.002;
	// A wide soft pick from the neighbours at the same distance. It also smooths away the dither.
	for (int y = -1; y <= 2 && !empty; y++) {
		for (int x = -1; x <= 2; x++) {
			ivec2 p = clamp(base + ivec2(x, y), ivec2(0), end);
			float there = texelFetch(picture_depth, p, 0).r;
			vec2 d = vec2(float(x), float(y)) - f;
			float w = exp(-dot(d, d) * 0.55) * (0.002 + exp(-abs(there - far) * 2.5 / (0.3 + far * 0.03)));
			sum += texelFetch(picture, p, 0) * w;
			all_ += w;
		}
	}
	sum /= all_;
	float open = 1.0;
	if (z > 0.00005) {
		vec3 world = (to_air * INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
		vec3 uvw = (world - corner) / span;
		if (all(greaterThan(uvw, vec3(0.0, -0.02, 0.0))) && all(lessThan(uvw, vec3(1.0)))) {
			open = mix(1.0, texture(lit, uvw).a, shade);
		}
	}
	ALBEDO = sum.rgb;
	ALPHA = 1.0 - (1.0 - clamp(sum.a, 0.0, 1.0)) * open;
}
