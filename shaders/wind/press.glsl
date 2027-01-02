#[compute]
#version 450
// Finds the pressure that stops the air piling up. Every other cell at a time, so each pass uses the
// newest neighbours and half as many passes are needed.
layout(local_size_x = 2, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
#include "bricks.glslinc"
layout(set = 0, binding = 1, r32f) uniform restrict image3D press;
layout(set = 0, binding = 2, rgba16f) uniform restrict readonly image3D diverge;
layout(push_constant, std430) uniform Turn { ivec4 odd; };
float p(ivec3 c, bool wall, float mine) {
	if (wall) return mine;
	return inside(c) ? imageLoad(press, c).r : 0.0;
}
void main() {
	ivec3 c = brick() * 4 + ivec3(gl_LocalInvocationID) * ivec3(2, 1, 1);
	c.x += (c.y + c.z + odd.x) & 1;
	float mine = imageLoad(press, c).r;
	vec4 d = imageLoad(diverge, c);
	int w = int(d.y + 0.5);
	float sum = p(c + ivec3(1, 0, 0), (w & 1) != 0, mine) + p(c - ivec3(1, 0, 0), (w & 2) != 0, mine)
		+ p(c + ivec3(0, 1, 0), (w & 4) != 0, mine) + p(c - ivec3(0, 1, 0), (w & 8) != 0, mine)
		+ p(c + ivec3(0, 0, 1), (w & 16) != 0, mine) + p(c - ivec3(0, 0, 1), (w & 32) != 0, mine);
	imageStore(press, c, vec4(mix(mine, (sum - d.x) / 6.0, 1.5)));
}
