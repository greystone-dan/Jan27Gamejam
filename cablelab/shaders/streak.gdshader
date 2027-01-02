shader_type spatial;
// Air torn by the club. The mesh is a plain grid; the points say where each corner is (xyz) and how bright (w).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 pts[32];
varying float lit;
void vertex() {
	vec4 p = pts[clamp(int(UV.x * 31.0 + 0.5), 0, 31)];
	VERTEX = p.xyz;
	lit = p.w;
}
void fragment() {
	// Dimmed by color, not by ALPHA, which the browser renderer can drop for added light.
	ALBEDO = vec3(1.0, 0.70, 0.36) * lit;
}
