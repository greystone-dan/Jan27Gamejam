shader_type spatial;
// A ball of fire: bright and whole at first, then torn open from the edges.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform float age = 0.0;
uniform float seed = 0.0;
varying vec3 at;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	at = VERTEX * 2.0;
	VERTEX *= 0.82 + 0.36 * noise(at * 2.2 + seed + age);
}
void fragment() {
	float n = noise(at * 2.6 + seed - vec3(0, age * 1.5, 0)) * 0.6 + noise(at * 6.0 + seed) * 0.4;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float body = smoothstep(age * 1.05 - 0.1, age * 1.05 + 0.18, n) * smoothstep(0.08, 0.8, face);
	float heat = clamp(n * 1.3 + face * 0.5 - age * 1.1, 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.1 + heat * 0.72, heat * heat * 0.55) * (0.5 + 2.2 * heat) * (1.0 - age * age);
	ALPHA = body;
}
