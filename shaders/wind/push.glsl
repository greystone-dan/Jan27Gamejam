#[compute]
#version 450
// The pressure turns the air aside.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
#include "bricks.glslinc"
layout(set = 0, binding = 1) uniform sampler3D vel;
layout(set = 0, binding = 2) uniform sampler3D press;
layout(set = 0, binding = 3) uniform sampler3D solid;
layout(set = 0, binding = 4, rgba16f) uniform restrict writeonly image3D vel_out;
float p(ivec3 c, float mine) {
	if (c.y < 0) return mine;
	if (!inside(c)) return 0.0;
	return texelFetch(solid, c, 0).w > 0.5 ? mine : texelFetch(press, c, 0).r;
}
void main() {
	ivec3 c = brick() * 4 + ivec3(gl_LocalInvocationID);
	vec4 wall = texelFetch(solid, c, 0);
	if (wall.w > 0.5) {
		imageStore(vel_out, c, vec4(wall.xyz, 0.0));
		return;
	}
	float mine = texelFetch(press, c, 0).r;
	vec3 g = vec3(p(c + ivec3(1, 0, 0), mine) - p(c - ivec3(1, 0, 0), mine),
		p(c + ivec3(0, 1, 0), mine) - p(c - ivec3(0, 1, 0), mine),
		p(c + ivec3(0, 0, 1), mine) - p(c - ivec3(0, 0, 1), mine)) * 0.5 / H;
	vec3 v = texelFetch(vel, c, 0).xyz - g;
	// Nothing blows through the floor or a wall.
	if (c.y == 0) v.y = max(v.y, 0.0);
	for (int a = 0; a < 3; a++) {
		ivec3 e = ivec3(a == 0, a == 1, a == 2);
		vec4 up = inside(c + e) ? texelFetch(solid, c + e, 0) : vec4(0.0);
		vec4 down = inside(c - e) ? texelFetch(solid, c - e, 0) : vec4(0.0);
		if (up.w > 0.5) v[a] = min(v[a], up[a]);
		if (down.w > 0.5) v[a] = max(v[a], down[a]);
	}
	imageStore(vel_out, c, vec4(v, 0.0));
}
