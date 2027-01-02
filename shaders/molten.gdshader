// Slag at the bottom of a pit: dark crust slowly sliding about, with the heat showing through the cracks.
shader_type spatial;
render_mode unshaded;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = at * 0.9;
	p += vec2(noise(p * 0.7 + TIME * 0.05), noise(p * 0.7 - TIME * 0.04)) * 1.4;
	float n = noise(p) * 0.65 + noise(p * 2.7 + TIME * 0.08) * 0.35;
	float crack = pow(clamp(1.0 - abs(n - 0.5) * 7.0, 0.0, 1.0), 2.0);
	ALBEDO = vec3(0.035, 0.012, 0.006) + vec3(1.0, 0.24, 0.02) * crack * 1.3 + vec3(1.0, 0.65, 0.2) * pow(crack, 5.0) * 0.8;
}
