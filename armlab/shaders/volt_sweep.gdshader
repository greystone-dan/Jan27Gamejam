shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The sheet of light a swing leaves in the air. UV.x is how far out along the club, UV.y how old it is (0 to 1).
uniform vec3 young : source_color = vec3(0.2, 0.8, 1.0);
uniform vec3 old : source_color = vec3(0.5, 0.2, 1.0);
uniform float bright = 1.0;
uniform float streaks = 0.6;
float rnd(float n) { return fract(sin(n * 91.17) * 43758.5453); }
void fragment() {
	// With MSAA, UV runs a hair past the edge. A negative in pow() is a NaN, which the glow smears over the screen.
	float x = clamp(UV.x, 0.0, 1.0);
	float u = x * 26.0;
	float line = mix(rnd(floor(u)), rnd(floor(u) + 1.0), smoothstep(0.0, 1.0, fract(u)));
	float fade = pow(1.0 - clamp(UV.y, 0.0, 1.0), 2.2);
	float out_ = smoothstep(0.02, 0.5, x) * 0.45 + pow(x, 6.0) * 1.1;
	float rim = smoothstep(1.0, 0.985, UV.x);
	ALBEDO = mix(young, old, smoothstep(0.0, 0.7, UV.y)) * fade * out_ * rim * mix(1.0, line * line * 2.4, streaks) * COLOR.a * bright;
}
