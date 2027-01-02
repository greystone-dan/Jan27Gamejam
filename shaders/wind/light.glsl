#[compute]
#version 450
// Lights the smoke: the room's lamps, dimmed by the smoke in the way, and the fire's own glow.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
#include "bricks.glslinc"
layout(set = 0, binding = 1) uniform sampler3D matter;
layout(set = 0, binding = 2) uniform sampler3D glow;
layout(set = 0, binding = 3) uniform sampler3D solid;
layout(set = 0, binding = 4, rgba16f) uniform restrict writeonly image3D lit_out;
float thick(vec3 p) {
	vec4 m = textureLod(matter, (p - origin.xyz) / (vec3(dims.xyz) * H), 0.0);
	return m.x + m.w * 0.6;
}
void main() {
	ivec3 c = brick() * 4 + ivec3(gl_LocalInvocationID);
	vec3 p = cell_at(c);
	// Smoke overhead: dark undersides, and the shadow it throws on the floor.
	float over = 0.0;
	for (int i = 1; i <= 6; i++) {
		over += thick(p + vec3(0.05, 1.0, 0.03) * H * (float(i) * 1.7 - 0.6)) * 1.7;
	}
	float open = exp(-over * H * look.x * 0.5);
	vec3 sum = ambient.rgb * (0.16 + 1.5 * open * open);
	// The lamps only matter in smoke and right beside it.
	vec3 e = vec3(0.5, -0.5, 0.0) * H;
	bool clean = thick(p + e.xxx) + thick(p + e.xyy) + thick(p + e.yxy) + thick(p + e.yyx) < 0.002;
	vec3 near = vec3(0.0);
	for (int i = 0; i < (clean ? 0 : dims.w); i++) {
		vec3 to = lamps[i].at.xyz - p;
		float far = length(to);
		float reach = lamps[i].at.w;
		if (far > reach) continue;
		to /= max(far, 0.01);
		float k = far / reach;
		float dim = (1.0 - k * k) * (1.0 - k * k) / (1.2 + far * far * 0.3);
		if (lamps[i].way.w > -1.5) {
			dim *= smoothstep(lamps[i].way.w, mix(lamps[i].way.w, 1.0, 0.35), dot(-to, lamps[i].way.xyz));
		}
		if (dim < 0.002) continue;
		if (lamps[i].color.w > 0.5) {
			float way = 0.0;
			float gap = min(far, 1.5) / 4.0;
			for (int j = 1; j <= 4; j++) way += thick(p + to * gap * (float(j) - 0.35));
			dim *= exp(-way * gap * look.x * 0.55);
		}
		near += lamps[i].color.rgb * dim;
	}
	// Several lamps at once, or one right beside it, must not burn it out to plain white.
	sum += near / (1.0 + 0.3 * max(near.r, max(near.g, near.b)));
	vec3 uvw = (vec3(c) + 0.5) / vec3(dims.xyz);
	sum += textureLod(glow, uvw, 0.0).rgb * ambient.w;
	imageStore(lit_out, c, vec4(min(sum, vec3(60.0)), open));
}
