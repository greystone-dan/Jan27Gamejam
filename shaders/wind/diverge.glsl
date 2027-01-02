#[compute]
#version 450
// How much each cell is being squeezed, less what it is meant to swell.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
#include "bricks.glslinc"
layout(set = 0, binding = 1) uniform sampler3D vel;
layout(set = 0, binding = 2, r32f) uniform restrict image3D gas;
layout(set = 0, binding = 3, rgba16f) uniform restrict writeonly image3D div_out;   // that, and a bit for each neighbour that is solid
layout(set = 0, binding = 4) uniform sampler3D solid;
int wall(ivec3 c, int bit) { return c.y < 0 || (inside(c) && texelFetch(solid, c, 0).w > 0.5) ? bit : 0; }
vec3 v(ivec3 c) {
	vec3 r = texelFetch(vel, clamp(c, ivec3(0), dims.xyz - 1), 0).xyz;
	if (c.y < 0) r.y = -r.y;
	return r;
}
void main() {
	ivec3 c = brick() * 4 + ivec3(gl_LocalInvocationID);
	float d = v(c + ivec3(1, 0, 0)).x - v(c - ivec3(1, 0, 0)).x
		+ v(c + ivec3(0, 1, 0)).y - v(c - ivec3(0, 1, 0)).y
		+ v(c + ivec3(0, 0, 1)).z - v(c - ivec3(0, 0, 1)).z;
	int walls = wall(c + ivec3(1, 0, 0), 1) + wall(c - ivec3(1, 0, 0), 2) + wall(c + ivec3(0, 1, 0), 4)
		+ wall(c - ivec3(0, 1, 0), 8) + wall(c + ivec3(0, 0, 1), 16) + wall(c - ivec3(0, 0, 1), 32);
	imageStore(div_out, c, vec4((d * 0.5 / H - imageLoad(gas, c).r) * H * H, float(walls), 0.0, 0.0));
	imageStore(gas, c, vec4(0.0));
}
