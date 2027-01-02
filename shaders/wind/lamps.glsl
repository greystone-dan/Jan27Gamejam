#[compute]
#version 450
// Adds up the fire in each of twelve parts of the grid, so the game can put a real light there.
layout(local_size_x = 1, local_size_y = 1, local_size_z = 1) in;
#include "grid.glslinc"
layout(set = 0, binding = 1) uniform sampler3D glow;
layout(set = 0, binding = 2, std430) restrict writeonly buffer Out { vec4 parts[]; };  // colour and amount, then place
void main() {
	ivec3 g = ivec3(gl_GlobalInvocationID);
	ivec3 size = dims.xyz / 2;
	ivec3 part = ivec3(size.x / 4, size.y, size.z / 3);
	vec3 sum = vec3(0.0);
	vec3 at = vec3(0.0);
	float all_ = 0.0;
	for (int z = 0; z < part.z; z += 2) for (int y = 0; y < part.y; y++) for (int x = 0; x < part.x; x += 2) {
		ivec3 c = g * ivec3(part.x, 0, part.z) + ivec3(x + ((y + z / 2) & 1), y, z + (y & 1));
		vec3 e = texelFetch(glow, min(c, size - 1), 0).rgb;
		float w = dot(e, vec3(0.5, 0.35, 0.15));
		sum += e;
		at += (vec3(c) + 0.5) * w;
		all_ += w;
	}
	int i = g.z * 4 + g.x;
	parts[i * 2] = vec4(sum * 4.0 * pow(H * 2.0, 3.0), all_);
	parts[i * 2 + 1] = vec4(all_ > 0.0001 ? origin.xyz + at / all_ * H * 2.0 : vec3(0.0), 0.0);
}
