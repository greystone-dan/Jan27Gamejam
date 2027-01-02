shader_type spatial;
// Worn metal deck plates, drawn from math so there is no texture file.
varying vec3 world;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = world.xz / 2.0;
	vec2 cell = fract(p);
	float edge = min(min(cell.x, 1.0 - cell.x), min(cell.y, 1.0 - cell.y));
	float seam = smoothstep(0.012, 0.03, edge);
	float grime = noise(world.xz * 0.7) * 0.6 + noise(world.xz * 3.1) * 0.4;
	float plate = hash(floor(p));
	vec3 base = mix(vec3(0.17, 0.19, 0.21), vec3(0.27, 0.27, 0.28), plate);
	base *= 0.6 + grime * 0.75;
	vec2 rivet = abs(cell - 0.5) - 0.4;
	float dot_ = 1.0 - smoothstep(0.018, 0.03, length(rivet));
	ALBEDO = base * mix(0.35, 1.0, seam) + dot_ * 0.12;
	// Wet patches that catch the lamps.
	float wet = smoothstep(0.52, 0.68, noise(world.xz * 0.28 + 7.0));
	ALBEDO *= mix(0.85, 0.35, wet);
	ROUGHNESS = mix(0.4 + grime * 0.35, 0.08, wet);
	METALLIC = mix(0.15, 0.5, wet);
}
