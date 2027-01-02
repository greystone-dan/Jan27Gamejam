shader_type spatial;
// A plain floor with a faint grid, so you can judge distance.
render_mode specular_disabled;
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 g = abs(fract(at / 2.0) - 0.5);
	float line = step(0.488, max(g.x, g.y));
	ALBEDO = mix(vec3(0.15, 0.17, 0.19), vec3(0.24, 0.28, 0.3), line);
}
