#[compute]
#version 450
// The pressure front of a blast. It crosses the room in a few steps, throws whatever hangs in the air outward,
// scours dust off the floor and off anything it strikes, and leaves a wind behind it. Cover really shelters.
// This runs after the air has been evened out, as a front is the one thing that does squeeze the air.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
layout(set = 0, binding = 1, rgba16f) uniform restrict image3D vel;
layout(set = 0, binding = 2, rgba16f) uniform restrict image3D matter;
layout(set = 0, binding = 3) uniform sampler3D solid;
layout(set = 0, binding = 4) uniform sampler3D noise;
layout(set = 0, binding = 5, rgba16f) uniform restrict writeonly image3D busy;
layout(push_constant, std430) uniform Front {
	ivec4 low;    // first cell, and 1 on the first step
	vec4 at;      // where it went off, how far the front was a step ago
	vec4 how;     // how far it is now, its speed, dust it lifts, seed
	vec4 more;    // how deep the wind behind it is, how far it goes in all
};

bool full(vec3 p) {
	ivec3 c = ivec3(floor((p - origin.xyz) / H));
	return inside(c) && texelFetch(solid, c, 0).w > 0.5;
}

void main() {
	ivec3 c = low.xyz + ivec3(gl_GlobalInvocationID);
	if (!inside(c)) return;
	vec3 p = cell_at(c);
	vec3 off = p - at.xyz;
	float d = length(off);
	if (d > how.x + H || texelFetch(solid, c, 0).w > 0.5) return;
	vec3 out_ = off / max(d, H * 0.5);
	float weak = clamp(1.0 - d / more.y, 0.0, 1.0);
	// Strongest at the front, dying away behind it.
	float blow = how.y * (0.25 + 0.75 * weak) * exp(-max(how.x - d, 0.0) / more.x);
	bool fresh = d > at.w - H * 0.5;
	if (blow < 0.4 && !fresh) return;
	// Anything solid on the way takes the blow. A little still curls round the corner.
	float open = 1.0;
	int steps = int(clamp(d / H * 0.7, 2.0, 14.0));
	for (int i = 1; i < steps; i++) {
		if (full(at.xyz + off * (float(i) / float(steps)))) { open = 0.06; break; }
	}
	// It comes out in rays, not as a smooth ball.
	vec3 ray = out_ * 2.3 + how.w;
	float rays = texture(noise, ray * 0.55).r * 0.6 + texture(noise, ray * 1.3).g * 0.4;
	float streak = smoothstep(0.32, 0.72, rays);
	imageStore(busy, c / 4, vec4(1.0, 1.0, 0.0, 0.0));
	vec4 v = imageLoad(vel, c);
	float near_floor = smoothstep(1.1, 0.2, p.y);
	vec3 way = normalize(vec3(out_.x, out_.y * mix(1.0, 0.25, near_floor) + 0.05 * near_floor, out_.z));
	v.xyz += way * blow * open * (0.55 + 0.9 * streak);
	imageStore(vel, c, v);
	if (fresh && how.z > 0.0) {
		float lift = near_floor * smoothstep(0.62, 0.1, p.y) * (0.25 + 1.5 * streak);
		// Struck faces give up their dust too.
		vec3 q = p + out_ * H * 1.4;
		if (p.y > 0.3 && full(q)) lift = max(lift, 0.9 + 1.2 * streak);
		vec4 m = imageLoad(matter, c);
		m.w = min(m.w + lift * how.z * open * (0.15 + weak), 5.0);
		imageStore(matter, c, m);
	}
}
