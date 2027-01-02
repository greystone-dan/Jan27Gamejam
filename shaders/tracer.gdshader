shader_type spatial;
// A round in flight: a hot point with a tail that thins out behind it, so that only the point glows.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint = vec3(1.0, 0.62, 0.28);
uniform float bright = 1.0;
varying float along;
void vertex() {
	along = 0.5 - VERTEX.z;
	VERTEX.xy *= 0.25 + 0.75 * along;
}
void fragment() {
	// A round seen end on is smaller than a pixel, and there the value runs far outside 0 to 1.
	// Or is no number at all, which the glow would turn into a white ball.
	if (!(along > -9.0 && along < 9.0)) discard;
	float k = clamp(along, 0.0, 1.0);
	float point = smoothstep(0.86, 1.0, k);
	ALBEDO = (mix(tint, vec3(1.0, 0.93, 0.8), point) * (0.7 * k * k * k + 4.5 * point)) * bright;
	ALPHA = clamp(k * 1.4, 0.0, 1.0);
}
