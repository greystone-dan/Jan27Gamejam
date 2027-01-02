#[compute]
#version 450
// Finds the pressure that stops the air piling up. Every other cell at a time, so each pass uses the
// newest neighbours and half as many passes are needed.
layout(local_size_x = 8, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
layout(set = 0, binding = 1, r32f) uniform restrict image3D press;
layout(set = 0, binding = 2, r32f) uniform restrict readonly image3D diverge;
layout(set = 0, binding = 3) uniform sampler3D solid;
layout(push_constant, std430) uniform Turn { ivec4 odd; };
float p(ivec3 c, float mine) {
	if (c.y < 0) return mine;
	if (!inside(c)) return 0.0;
	return texelFetch(solid, c, 0).w > 0.5 ? mine : imageLoad(press, c).r;
}
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	c.x = c.x * 2 + ((c.y + c.z + odd.x) & 1);
	if (!inside(c)) return;
	float mine = imageLoad(press, c).r;
	float sum = p(c + ivec3(1, 0, 0), mine) + p(c - ivec3(1, 0, 0), mine) + p(c + ivec3(0, 1, 0), mine)
		+ p(c - ivec3(0, 1, 0), mine) + p(c + ivec3(0, 0, 1), mine) + p(c - ivec3(0, 0, 1), mine);
	float next = (sum - imageLoad(diverge, c).r * H * H) / 6.0;
	imageStore(press, c, vec4(mix(mine, next, 1.5)));
}
