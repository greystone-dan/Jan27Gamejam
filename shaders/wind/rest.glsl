#[compute]
#version 450
// Empties the bricks nothing is left in, so that no old air is found there later.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
layout(set = 0, binding = 0, std430) restrict readonly buffer Rest { uvec4 groups; uint list[]; };
layout(set = 0, binding = 1, rgba16f) uniform restrict writeonly image3D all_[9];
layout(set = 0, binding = 2, r32f) uniform restrict writeonly image3D thin[2];
layout(set = 0, binding = 3, rgba16f) uniform restrict writeonly image3D lit;

void main() {
	uint b = list[gl_WorkGroupID.x];
	ivec3 c = ivec3(b & 255u, (b >> 8) & 255u, (b >> 16) & 255u) * 4 + ivec3(gl_LocalInvocationID);
	imageStore(all_[0], c, vec4(0.0));
	imageStore(all_[1], c, vec4(0.0));
	imageStore(all_[2], c, vec4(0.0));
	imageStore(all_[3], c, vec4(0.0));
	imageStore(all_[4], c, vec4(0.0));
	imageStore(all_[5], c, vec4(0.0));
	imageStore(all_[6], c, vec4(0.0));
	imageStore(all_[7], c, vec4(0.0));
	imageStore(all_[8], c, vec4(0.0));
	imageStore(thin[0], c, vec4(0.0));
	imageStore(thin[1], c, vec4(0.0));
	// No smoke above, so no shadow.
	imageStore(lit, c, vec4(0.0, 0.0, 0.0, 1.0));
}
