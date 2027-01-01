shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Motion blur, only where the club passes: each spot of the swept sheet is smeared along the way it moves.
// CUSTOM0.xyz is how far that part of the club goes while the shutter is open.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount = 1.0;
uniform float shutter = 0.2;      // as an age, like UV.y
varying vec4 here;
varying vec4 there;
void vertex() {
	here = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	there = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX - CUSTOM0.xyz, 1.0));
}
void fragment() {
	vec2 way = (here.xy / here.w - there.xy / there.w) * 0.5;
	way *= min(1.0, 0.22 / max(length(way), 0.0001));
	vec3 sum = vec3(0.0);
	float all = 0.0;
	float shake = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	for (int i = -8; i <= 8; i++) {
		float at = (float(i) + shake * 0.8) / 8.0;
		float w = 1.0 - 0.6 * abs(at);
		sum += textureLod(screen, SCREEN_UV + way * at * 0.6, 0.0).rgb * w;
		all += w;
	}
	ALBEDO = sum / all;
	ALPHA = clamp(amount, 0.0, 1.0) * COLOR.a * smoothstep(0.0, 0.15, UV.x) * smoothstep(shutter * 1.6, shutter * 0.8, UV.y);
}
