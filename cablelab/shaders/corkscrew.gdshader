shader_type spatial;
// The air a shot screws through: a ribbon wound round the line it took, opening out and fading behind it.
// The mesh is a strip: UV.y runs along it, UV.x is 0 and 1 at its edges, UV2.x says which of the strands.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 from;
uniform vec3 way = vec3(0.0, 0.0, 1.0);
uniform vec3 side = vec3(1.0, 0.0, 0.0);
uniform float far = 1.0;      // how far the tip has got, metres
uniform float speed = 30.0;   // metres a second
uniform float age = 0.0;      // seconds since it left
uniform float life = 0.34;
uniform vec3 tint : source_color = vec3(1.0, 0.75, 0.45);
uniform float power = 1.0;
varying float lit;
varying float edge;
void vertex() {
	float s = UV.y * far;
	float old = clamp((age - s / speed) / life, 0.0, 1.0);
	float wide = 0.045 + 0.13 * (1.0 - pow(1.0 - old, 2.0));
	float a = s * 11.0 - old * 1.2 + UV2.x * PI;
	vec3 up = cross(way, side);
	vec3 out_ = cos(a) * side + sin(a) * up;
	VERTEX = from + way * (s + (UV.x - 0.5) * 0.05 * (1.0 - 0.6 * old)) + out_ * wide;
	lit = power * pow(1.0 - old, 1.8) * smoothstep(0.0, 0.25, s) * smoothstep(0.0, 0.05, far - s + 0.02);
	edge = UV.x;
}
void fragment() {
	// Dimmed by color, not by ALPHA, which the browser renderer can drop for added light.
	ALBEDO = tint * lit * (1.0 - pow(abs(edge * 2.0 - 1.0), 2.0));
}
