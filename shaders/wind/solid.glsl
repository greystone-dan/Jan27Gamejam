#[compute]
#version 450
// Marks the cells filled by cover, walls and robots, and how fast each is moving, so they shove the air.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
struct Shape {
	vec4 at;    // middle, turn about the upright
	vec4 half_size;  // half its size; w 1 for an upright cylinder
	vec4 vel;
};
layout(set = 0, binding = 1, std430) restrict readonly buffer Shapes { Shape shapes[]; };
layout(set = 0, binding = 2, rgba16f) uniform restrict writeonly image3D solid_out;

shared int near[96];
shared int many;

void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	vec3 p = cell_at(c);
	vec4 r = vec4(0.0);
	// The first cell of each brick finds out which shapes come near it at all. Mostly none do.
	if (gl_LocalInvocationIndex == 0u) {
		vec3 mid = p + 1.5 * H;
		many = 0;
		int count = int(shift.w);
		for (int i = 0; i < count; i++) {
			vec3 h = shapes[i].half_size.xyz;
			float wide = shapes[i].half_size.w > 0.5 ? h.x : length(h.xz);
			vec3 gap = abs(mid - shapes[i].at.xyz) - vec3(wide, h.y, wide);
			if (all(lessThan(gap, vec3(2.6 * H)))) near[many++] = i;
		}
	}
	barrier();
	for (int j = 0; j < many; j++) {
		int i = near[j];
		vec3 d = p - shapes[i].at.xyz;
		vec3 h = shapes[i].half_size.xyz;
		bool hit;
		if (shapes[i].half_size.w > 0.5) {
			hit = dot(d.xz, d.xz) < h.x * h.x && abs(d.y) < h.y;
		} else {
			float s = sin(shapes[i].at.w), k = cos(shapes[i].at.w);
			d.xz = vec2(k * d.x - s * d.z, s * d.x + k * d.z);
			hit = all(lessThan(abs(d), max(h, vec3(H * 0.5))));
		}
		if (hit) {
			r = vec4(shapes[i].vel.xyz, 1.0);
			break;
		}
	}
	imageStore(solid_out, c, r);
}
