shader_type spatial;
// Fake light shaft: a see-through cone that fades at its edges and toward the floor.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.3, 0.6, 0.9, 0.1);

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * pow(facing, 2.0) * (1.0 - UV.y * 1.3);
}
