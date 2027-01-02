shader_type spatial;
// A ring of air pushed out by a shot, or by a loop snapping shut. The mesh is a flat ring: UV.x goes round
// it, UV.y is 0 at its inner edge and 1 at the outer one.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float age = 0.0;      // 0 to 1
uniform float big = 0.4;
uniform vec3 tint : source_color = vec3(1.0, 0.75, 0.45);
uniform float power = 1.0;
varying float across;
void vertex() {
	float r = big * (0.15 + 0.85 * (1.0 - pow(1.0 - age, 3.0)));
	float w = big * 0.30 * (1.0 - age);
	float a = UV.x * TAU;
	VERTEX = vec3(cos(a), sin(a), 0.0) * (r - w * (1.0 - UV.y));
	across = UV.y;
}
void fragment() {
	// Sharp at the front, soft behind it.
	float l = pow(across, 3.0) * smoothstep(1.0, 0.93, across);
	ALBEDO = tint * power * l * pow(1.0 - age, 1.5);
}
