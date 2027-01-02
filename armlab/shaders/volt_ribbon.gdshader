shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A strip of neon that always faces the camera: a white-hot line with a soft glow either side.
// UV.x runs across it, UV.y says how white the middle is. COLOR.a is how bright.
uniform float halo = 1.0;
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float edge = 1.0 - smoothstep(0.55, 1.0, x);
	float hot = exp(-x * x * 150.0);
	float near = exp(-x * x * 22.0);
	float soft = exp(-x * x * 5.0) * 0.32 * halo;
	ALBEDO = (COLOR.rgb * (near * 0.8 + soft) + mix(COLOR.rgb, vec3(1.0), UV.y) * hot * 1.1) * COLOR.a * edge;
}
