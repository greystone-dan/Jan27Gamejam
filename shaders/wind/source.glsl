#[compute]
#version 450
// Puts something into the air along a line: heat, fuel, smoke, dust, ions, a shove, a swirl or a sudden swelling.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
layout(set = 0, binding = 1, rgba16f) uniform restrict image3D vel;
layout(set = 0, binding = 2, rgba16f) uniform restrict image3D matter;
layout(set = 0, binding = 3, rgba16f) uniform restrict image3D aux;
layout(set = 0, binding = 4, r32f) uniform restrict image3D gas;
layout(set = 0, binding = 5) uniform sampler3D noise;
layout(set = 0, binding = 6, rgba16f) uniform restrict writeonly image3D busy;
layout(push_constant, std430) uniform Source {
	ivec4 low;    // first cell, how ragged (percent)
	vec4 a;       // one end, radius
	vec4 b;       // other end, how strongly it sets the speed (0 to 1)
	vec4 vel_in;  // speed it is given, outward speed
	vec4 add;     // smoke, heat, fuel, dust
	vec4 more;    // ions, swelling, swirl, seed
};

void main() {
	ivec3 c = low.xyz + ivec3(gl_GlobalInvocationID);
	if (!inside(c)) return;
	vec3 p = cell_at(c);
	vec3 run = b.xyz - a.xyz;
	float len2 = dot(run, run);
	float t = len2 > 0.0001 ? clamp(dot(p - a.xyz, run) / len2, 0.0, 1.0) : 0.5;
	vec3 off = p - (a.xyz + run * t);
	float d = length(off) / a.w;
	float rag = (texture(noise, p * 0.9 + more.w).r - 0.5) * float(low.w) * 0.02;
	float w = 1.0 - smoothstep(0.35, 1.0, d + rag);
	if (w <= 0.0) return;
	imageStore(busy, c / 4, vec4(1.0, 1.0, 0.0, 0.0));
	vec4 v = imageLoad(vel, c);
	vec3 outward = off / max(length(off), H * 0.3);
	v.xyz = mix(v.xyz, vel_in.xyz, w * b.w) + outward * vel_in.w * w;
	if (more.z != 0.0) {
		vec3 axis = len2 > 0.0001 ? normalize(run) : vec3(0.0, 1.0, 0.0);
		v.xyz += cross(axis, off / a.w) * more.z * w;
	}
	imageStore(vel, c, v);
	// Uneven fuel swells unevenly, and that is what gives a blast its lumps and fingers.
	float lumps = mix(1.0, smoothstep(0.22, 0.8, texture(noise, p * 1.15 + more.w * 1.7).g) * 1.9, clamp(float(low.w) * 0.01, 0.0, 1.0));
	vec4 m = imageLoad(matter, c);
	imageStore(matter, c, clamp(m + add * w * lumps, vec4(0.0), vec4(6.0, 4.0, 5.0, 6.0)));
	vec4 x = imageLoad(aux, c);
	imageStore(aux, c, vec4(x.xyz, clamp(x.w + more.x * w, 0.0, 4.0)));
	if (more.y != 0.0) {
		imageStore(gas, c, vec4(imageLoad(gas, c).r + more.y * w));
	}
}
