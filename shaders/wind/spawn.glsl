#[compute]
#version 450
// Throws a handful of sparks.
layout(local_size_x = 64) in;
#include "bits.glslinc"
layout(set = 0, binding = 0, std430) restrict buffer Bits { Bit bits[]; };
layout(push_constant, std430) uniform Throw {
	ivec4 range;   // first, how many, how many there are in all, seed
	vec4 at;       // place, radius
	vec4 way;      // direction, speed
	vec4 more;     // spread, seconds, heat, wind
	vec4 tint;     // colour, size
	vec4 vel;      // speed added to all, bounce
};
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= uint(range.y)) return;
	// Sparks leave in threes that look like one until they land and burst apart.
	seed = (i / 3u) * 9781u + uint(range.w) * 6271u + 77u;
	rand();
	vec3 d = way.xyz + ball() * more.x * sqrt(rand());
	d /= max(length(d), 0.001);
	float fast = way.w * (0.3 + 0.95 * pow(rand(), 1.5));
	float life = more.y * (0.35 + 1.1 * rand() * rand() + 0.35 * rand());
	Bit b;
	b.at = vec4(at.xyz + ball() * at.w * rand(), life);
	b.vel = vec4(d * fast + vel.xyz, life);
	// Mostly fine dust-like ones, a few fat ones that draw the eye.
	float fat = rand();
	b.kind = vec4(more.z * (0.75 + 0.5 * rand()), more.w, vel.w, tint.w * (0.5 + 0.45 * rand() + 1.3 * fat * fat * fat * fat * fat));
	b.color = vec4(tint.rgb, i % 3u == 0u ? 1.0 : 2.0);
	bits[(uint(range.x) + i) % uint(range.z)] = b;
}
