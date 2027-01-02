#[compute]
#version 450
// Everything rides along with the air, which also carries itself.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
#include "bricks.glslinc"
layout(set = 0, binding = 1) uniform sampler3D vel;
layout(set = 0, binding = 2) uniform sampler3D matter;
layout(set = 0, binding = 3) uniform sampler3D aux;
layout(set = 0, binding = 4) uniform sampler3D solid;
layout(set = 0, binding = 5, rgba16f) uniform restrict writeonly image3D vel_out;
layout(set = 0, binding = 6, rgba16f) uniform restrict writeonly image3D matter_out;
layout(set = 0, binding = 7, rgba16f) uniform restrict writeonly image3D aux_out;

void main() {
	ivec3 c = brick() * 4 + ivec3(gl_LocalInvocationID);
	vec3 size = vec3(dims.xyz);
	vec3 here = vec3(c) + 0.5;
	vec4 wall = texelFetch(solid, c, 0);
	if (wall.w > 0.5) {
		imageStore(vel_out, c, vec4(wall.xyz, 0.0));
		imageStore(matter_out, c, vec4(0.0));
		imageStore(aux_out, c, vec4(0.0));
		return;
	}
	vec3 from = here + shift.xyz;
	vec3 v = texture(vel, from / size).xyz;
	vec3 mid = from - 0.5 * DT * v / H;
	v = texture(vel, mid / size).xyz;
	vec3 step_ = DT * v / H;
	vec3 back = from - step_;
	vec3 uvw = back / size;
	float in_ = all(greaterThan(back, vec3(0.0, -8.0, 0.0))) && all(lessThan(back, size)) ? 1.0 : 0.0;
	imageStore(vel_out, c, vec4(texture(vel, uvw).xyz * mix(0.9, 1.0, in_), 0.0));
	imageStore(matter_out, c, texture(matter, uvw) * in_);
	// How far this bit of air has come, in metres, so the fine detail drawn on it moves with it.
	// It slowly lets go, or the detail would be stretched to nothing.
	// Evened out a little with the air beside it, or a tight curl would wring the detail into stripes.
	vec4 x = texture(aux, uvw) * in_;
	vec3 e = vec3(1.0, -1.0, 0.0);
	vec3 near = (texture(aux, (back + e.xxx) / size).xyz + texture(aux, (back + e.xyy) / size).xyz
		+ texture(aux, (back + e.yxy) / size).xyz + texture(aux, (back + e.yyx) / size).xyz) * 0.25;
	x.xyz = mix(x.xyz, near, 0.3 * in_);
	x.xyz = (x.xyz - step_ * H) * exp(-DT * 0.55);
	x.w *= exp(-DT * fade.z);
	imageStore(aux_out, c, x);
}
