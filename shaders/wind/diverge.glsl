#[compute]
#version 450
// How much each cell is being squeezed, less what it is meant to swell.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
layout(set = 0, binding = 1) uniform sampler3D vel;
layout(set = 0, binding = 2, r32f) uniform restrict image3D gas;
layout(set = 0, binding = 3, r32f) uniform restrict writeonly image3D div_out;
vec3 v(ivec3 c) {
	vec3 r = texelFetch(vel, clamp(c, ivec3(0), dims.xyz - 1), 0).xyz;
	if (c.y < 0) r.y = -r.y;
	return r;
}
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	float d = v(c + ivec3(1, 0, 0)).x - v(c - ivec3(1, 0, 0)).x
		+ v(c + ivec3(0, 1, 0)).y - v(c - ivec3(0, 1, 0)).y
		+ v(c + ivec3(0, 0, 1)).z - v(c - ivec3(0, 0, 1)).z;
	imageStore(div_out, c, vec4(d * 0.5 / H - imageLoad(gas, c).r));
	imageStore(gas, c, vec4(0.0));
}
