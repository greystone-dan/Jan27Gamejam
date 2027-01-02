#[compute]
#version 450
// Lists the bricks to work out this step, and those that were worked out last time and can now be emptied.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
layout(set = 0, binding = 1) uniform sampler3D stir;
layout(set = 0, binding = 2, rgba16f) uniform restrict image3D busy;  // 1 if worked out, 1 if there is something to see
layout(set = 0, binding = 3, std430) restrict buffer Bricks { uvec4 groups; ivec4 seen_low; ivec4 seen_high; uint list[]; };
layout(set = 0, binding = 4, std430) restrict buffer Rest { uvec4 rest_groups; uint rest[]; };
layout(push_constant, std430) uniform Turn { ivec4 all_; };  // 1 for all of them

void main() {
	ivec3 b = ivec3(gl_GlobalInvocationID);
	ivec3 many = dims.xyz / 4;
	if (any(greaterThanEqual(b, many))) return;
	bool on = all_.x == 1 || texelFetch(stir, b, 0).x > 0.5;
	bool seen = all_.x == 1;
	for (int z = -2; z <= 2 && !seen; z++) for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
		ivec3 o = ivec3(x, y, z);
		ivec3 k = b + o;
		if (any(lessThan(k, ivec3(0))) || any(greaterThanEqual(k, many))) continue;
		vec4 s = texelFetch(stir, k, 0);
		if (s.x < 1.5) continue;
		if (s.x < 2.5) {
			if (any(greaterThan(abs(o), ivec3(1)))) continue;
			// It lies on my high side: does it come near its own low side? And the other way about.
			int sides = int(s.y + 0.5);
			bool meets = true;
			for (int a = 0; a < 3; a++) {
				if (o[a] == 1 && (sides & (1 << (a * 2))) == 0) meets = false;
				if (o[a] == -1 && (sides & (2 << (a * 2))) == 0) meets = false;
			}
			if (!meets) continue;
		}
		seen = true;
	}
	on = on || seen;
	// The shadow of smoke overhead falls on the bricks below it.
	for (int y = 1; y <= 3 && !on; y++) {
		ivec3 k = b + ivec3(0, y, 0);
		if (k.y < many.y && texelFetch(stir, k, 0).x > 1.5) on = true;
	}
	bool was = imageLoad(busy, b).x > 0.5;
	imageStore(busy, b, vec4(on ? 1.0 : 0.0, seen ? 1.0 : 0.0, 0.0, 0.0));
	uint name = uint(b.x) | uint(b.y) << 8 | uint(b.z) << 16;
	if (on) {
		list[atomicAdd(groups.x, 1u)] = name;
	} else if (was) {
		rest[atomicAdd(rest_groups.x, 1u)] = name;
	}
	if (seen) {
		atomicMin(seen_low.x, b.x); atomicMin(seen_low.y, b.y); atomicMin(seen_low.z, b.z);
		atomicMax(seen_high.x, b.x); atomicMax(seen_high.y, b.y); atomicMax(seen_high.z, b.z);
	}
}
