shader_type spatial;
// The pressure front: bends what is behind it as it races out.
render_mode unshaded, fog_disabled, depth_draw_never, cull_back, shadows_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float age = 0.0;
uniform float strong = 1.0;

void fragment() {
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	float rim = smoothstep(0.35, 0.75, edge) * smoothstep(1.0, 0.8, edge);
	float push = rim * (1.0 - age) * 0.04 * strong;
	vec2 dir = NORMAL.xy;
	float r = texture(screen_tex, SCREEN_UV - dir * push * 1.15).r;
	float g = texture(screen_tex, SCREEN_UV - dir * push).g;
	float b = texture(screen_tex, SCREEN_UV - dir * push * 0.85).b;
	ALBEDO = vec3(r, g, b);
	ALPHA = clamp(rim * 1.5 * (1.0 - age), 0.0, 1.0);
}
