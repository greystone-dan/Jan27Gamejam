#[compute]
#version 450
// Made once: a block of noise that repeats. r: round billows, g: finer billows, b: thin threads for electricity, a: plain.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
layout(set = 0, binding = 0, rgba8) uniform restrict writeonly image3D noise_out;

vec3 hash3(ivec3 p, int period) {
	p = ((p % period) + period) % period;
	uvec3 q = uvec3(p) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint n = (q.x ^ q.y ^ q.z) * 1597334673u;
	return vec3(uvec3(n, n * 16807u, n * 48271u) & 0x7fffffffu) / float(0x7fffffff);
}
float worley(vec3 p, int period) {
	ivec3 i = ivec3(floor(p));
	vec3 f = fract(p);
	float best = 1.0;
	for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		ivec3 o = ivec3(x, y, z);
		vec3 d = vec3(o) + hash3(i + o, period) - f;
		best = min(best, dot(d, d));
	}
	return 1.0 - sqrt(best);
}
float value(vec3 p, int period) {
	ivec3 i = ivec3(floor(p));
	vec3 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float r = 0.0;
	for (int k = 0; k < 8; k++) {
		ivec3 o = ivec3(k & 1, (k >> 1) & 1, k >> 2);
		vec3 w = mix(1.0 - f, f, vec3(o));
		vec3 g = hash3(i + o, period) * 2.0 - 1.0;
		r += dot(g, p - floor(p) - vec3(o)) * w.x * w.y * w.z;
	}
	return r;
}
void main() {
	vec3 p = (vec3(gl_GlobalInvocationID) + 0.5) / vec3(imageSize(noise_out));
	float plain = value(p * 4.0, 4) * 0.55 + value(p * 8.0, 8) * 0.3 + value(p * 16.0, 16) * 0.15;
	float w1 = worley(p * 4.0, 4) * 0.55 + worley(p * 8.0, 8) * 0.3 + worley(p * 16.0, 16) * 0.15;
	float w2 = worley(p * 10.0, 10) * 0.6 + worley(p * 20.0, 20) * 0.4;
	float line = 1.0 - abs(value(p * 5.0 + 3.0, 5) * 0.7 + value(p * 11.0, 11) * 0.3) * 3.2;
	float fluffy = clamp(w1 * 0.75 + plain * 0.45 + 0.1, 0.0, 1.0);
	imageStore(noise_out, ivec3(gl_GlobalInvocationID), vec4(fluffy, w2, clamp(line, 0.0, 1.0), plain * 0.9 + 0.5));
}
