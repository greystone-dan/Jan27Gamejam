#[compute]
#version 450
// Looks through each brick of 64 cells for anything worth working out, and how far it could get in one step.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
layout(set = 0, binding = 1) uniform sampler3D vel;
layout(set = 0, binding = 2) uniform sampler3D matter;
layout(set = 0, binding = 3) uniform sampler3D aux;
layout(set = 0, binding = 4, r32f) uniform restrict readonly image3D gas;
layout(set = 0, binding = 5, rgba16f) uniform restrict writeonly image3D stir_out;  // 0 nothing, 1 itself, 2 also the
// neighbours on the sides in the second number (a bit for each), 3 two bricks every way

void main() {
	ivec3 b = ivec3(gl_GlobalInvocationID);
	if (any(greaterThanEqual(b, dims.xyz / 4))) return;
	float fast = 0.0;
	float wind = 0.0;
	float swell = 0.0;
	ivec3 low = ivec3(9), high = ivec3(-9);
	for (int i = 0; i < 64; i++) {
		ivec3 k = ivec3(i & 3, (i >> 2) & 3, i >> 4);
		ivec3 c = b * 4 + k;
		vec4 m = texelFetch(matter, c, 0);
		vec3 v = texelFetch(vel, c, 0).xyz;
		float speed = dot(v, v);
		wind = max(wind, speed);
		if (m.x + m.w + m.y * 0.5 > 0.01 || m.z > 0.02 || texelFetch(aux, c, 0).w > 0.015) {
			low = min(low, k);
			high = max(high, k);
			fast = max(fast, speed);
		}
		swell = max(swell, abs(imageLoad(gas, c).r));
	}
	float reach = 0.0;
	int sides = 0;
	if (high.x >= 0) {
		// How many cells it may drift in a step, and so which of its neighbours it can touch.
		int far = 1 + int(ceil(sqrt(fast) * DT / H));
		for (int a = 0; a < 3; a++) {
			if (low[a] < far) sides |= 1 << (a * 2);
			if (high[a] > 3 - far) sides |= 2 << (a * 2);
		}
		reach = far > 4 ? 3.0 : 2.0;
	} else if (wind > 9.0) {
		// Only wind, which matters while it is strong enough to throw sparks about.
		reach = 1.0;
	}
	if (swell > 0.0) reach = 3.0;
	imageStore(stir_out, b, vec4(reach, float(sides), 0.0, 0.0));
}
