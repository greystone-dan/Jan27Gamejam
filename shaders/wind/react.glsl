#[compute]
#version 450
// Sharpens what was carried, burns fuel, cools, lifts hot air and keeps the curls alive.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
#include "bricks.glslinc"
layout(set = 0, binding = 1) uniform sampler3D vel;
layout(set = 0, binding = 2) uniform sampler3D curl;
layout(set = 0, binding = 3) uniform sampler3D carried;
layout(set = 0, binding = 4) uniform sampler3D before;
layout(set = 0, binding = 5) uniform sampler3D solid;
layout(set = 0, binding = 6, rgba16f) uniform restrict writeonly image3D vel_out;
layout(set = 0, binding = 7, rgba16f) uniform restrict writeonly image3D matter_out;
layout(set = 0, binding = 8, r32f) uniform restrict image3D gas;

float spin(ivec3 c) { return texelFetch(curl, clamp(c, ivec3(0), dims.xyz - 1), 0).w; }

void main() {
	ivec3 c = brick() * 4 + ivec3(gl_LocalInvocationID);
	vec4 wall = texelFetch(solid, c, 0);
	if (wall.w > 0.5) {
		imageStore(vel_out, c, vec4(wall.xyz, 0.0));
		imageStore(matter_out, c, vec4(0.0));
		imageStore(gas, c, vec4(0.0));
		return;
	}
	vec3 size = vec3(dims.xyz);
	vec3 here = vec3(c) + 0.5;
	vec3 v = texelFetch(vel, c, 0).xyz;
	vec4 m = texelFetch(carried, c, 0);

	// Carrying blurs a little each time. Carry it back again, see what was lost, and put half of that back.
	vec3 step_ = DT * v / H;
	vec3 from = here + shift.xyz;
	vec4 was = texture(before, from / size);
	if (dot(m + was, vec4(1.0)) > 0.002) {
	vec4 there = texture(carried, (here + step_) / size);
	vec3 b = from - step_ - 0.5;
	ivec3 k = ivec3(floor(b));
	vec4 lo = vec4(1e5), hi = vec4(-1e5);
	for (int i = 0; i < 8; i++) {
		vec4 s = texelFetch(before, clamp(k + ivec3(i & 1, (i >> 1) & 1, i >> 2), ivec3(0), dims.xyz - 1), 0);
		lo = min(lo, s);
		hi = max(hi, s);
	}
	m = clamp(m + 0.5 * (was - there), lo, max(hi, lo));
	}

	// smoke, heat, fuel, dust
	float lit = smoothstep(0.12, 0.35, m.y);
	float used = m.z * (1.0 - exp(-burn.x * DT)) * lit;
	m.z = max(m.z - used, 0.0) * exp(-DT * 0.35);
	m.y += used * burn.y;
	m.x += used * burn.z;
	// Hot things cool fast; what is no longer glowing soon goes cold too, so nothing hangs about dull red.
	m.y /= 1.0 + DT * (0.55 + heat.w * m.y * m.y + (2.0 + 1.5 * heat.w) * smoothstep(0.95, 0.35, m.y));
	// Thick smoke is pulled apart quicker than thin, so a blast blackens the view for a moment and no longer.
	// As it cools it turns from soot to a pale haze.
	float pale = m.x * (1.0 - exp(-DT * 0.9 * smoothstep(0.5, 0.1, m.y)));
	m.x = max((m.x - pale) * exp(-DT * fade.x) / (1.0 + DT * fade.x * 0.7 * m.x) - DT * 0.2, 0.0);
	m.w = max((m.w + pale * 0.7) * exp(-DT * fade.y) / (1.0 + DT * fade.y * 0.7 * m.w) - DT * 0.2, 0.0);
	// It thins out near the top and the sides, so the edge of the simulated box never shows.
	vec3 rim = min(here, size - here) / vec3(5.0, 1.0, 5.0);
	float top = (size.y - here.y) / 7.0;
	float keep = clamp(min(min(rim.x, rim.z), top), 0.0, 1.0);
	m *= mix(exp(-DT * 9.0), 1.0, keep);
	imageStore(matter_out, c, max(m, vec4(0.0)));

	float swell = imageLoad(gas, c).r + used / max(DT, 1e-4) * burn.w;
	imageStore(gas, c, vec4(swell));

	v.y += DT * (heat.x * m.y - heat.y * (m.x + m.w * 0.6));
	vec4 w = texelFetch(curl, c, 0);
	vec3 n = vec3(spin(c + ivec3(1, 0, 0)) - spin(c - ivec3(1, 0, 0)),
		spin(c + ivec3(0, 1, 0)) - spin(c - ivec3(0, 1, 0)),
		spin(c + ivec3(0, 0, 1)) - spin(c - ivec3(0, 0, 1)));
	n /= length(n) + 1e-4;
	// Only where there is something to see.
	v += DT * heat.z * H * cross(n, w.xyz) * clamp(m.x + m.y + m.w, 0.25, 1.0);
	// The room is never quite still: slow gusts pull old smoke apart.
	vec3 q = cell_at(c) * 1.6 + vec3(0.0, clock.y * 0.5, 0.0);
	v += DT * (sin(q.yzx + 1.4 * sin(q.zxy * 1.9 + clock.y * 0.3)) * 3.0 + vec3(0.5, 0.6, -0.3)) * clamp(m.x + m.w, 0.0, 1.0);
	// Clean air comes to rest sooner than it would, so there is less of it to work out.
	v *= exp(-DT * (fade.w + 1.6 * smoothstep(0.02, 0.0, m.x + m.y + m.w)));
	float fast = length(v);
	v *= min(1.0, 45.0 / max(fast, 0.001));
	imageStore(vel_out, c, vec4(v, 0.0));
}
