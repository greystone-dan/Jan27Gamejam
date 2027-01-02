#[compute]
#version 450
// How fast the air is spinning in each cell.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
#include "bricks.glslinc"
layout(set = 0, binding = 1) uniform sampler3D vel;
layout(set = 0, binding = 2, rgba16f) uniform restrict writeonly image3D curl_out;
vec3 v(ivec3 c) { return texelFetch(vel, clamp(c, ivec3(0), dims.xyz - 1), 0).xyz; }
void main() {
	ivec3 c = brick() * 4 + ivec3(gl_LocalInvocationID);
	vec3 dx = v(c + ivec3(1, 0, 0)) - v(c - ivec3(1, 0, 0));
	vec3 dy = v(c + ivec3(0, 1, 0)) - v(c - ivec3(0, 1, 0));
	vec3 dz = v(c + ivec3(0, 0, 1)) - v(c - ivec3(0, 0, 1));
	vec3 w = vec3(dy.z - dz.y, dz.x - dx.z, dx.y - dy.x) * 0.5 / H;
	imageStore(curl_out, c, vec4(w, length(w)));
}
