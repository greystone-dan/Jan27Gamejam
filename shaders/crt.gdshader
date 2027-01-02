shader_type spatial;
render_mode unshaded;
// An old phosphor tube: rows of made-up text, a blinking cursor, scan lines and dark corners.
uniform vec3 glow : source_color = vec3(0.35, 1.0, 0.45);
uniform float power = 1.5;
uniform float seed = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	float row = floor(uv.y * 11.0);
	float col = floor(uv.x * 30.0);
	vec2 in_cell = fract(uv * vec2(30.0, 11.0));
	float words = step(0.3, hash(vec2(floor(col / 3.0), row + seed)));
	float line_end = 6.0 + hash(vec2(row, seed)) * 22.0;
	float letter = step(0.45, hash(floor(in_cell * vec2(3.0, 5.0)) + vec2(col, row) * 7.0 + seed));
	float ink = letter * words * step(col, line_end) * step(1.0, col) * step(1.0, row) * step(row, 9.0);
	ink *= step(0.12, in_cell.x) * step(in_cell.x, 0.88) * step(0.2, in_cell.y) * step(in_cell.y, 0.85);
	float cursor = step(abs(col - 2.0), 0.5) * step(abs(row - 10.0), 0.5) * step(0.5, fract(TIME * 1.3));
	float scan = 0.75 + 0.25 * sin(uv.y * 520.0);
	float edge = smoothstep(0.75, 0.25, distance(uv, vec2(0.5)));
	ALBEDO = glow * (0.07 + max(ink, cursor) * 0.9) * scan * (0.35 + 0.65 * edge) * power;
}
