#[compute]
#version 450
// The light the fire itself gives off, gathered on a coarser grid and spread, so smoke round a flame is lit by it.
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
#include "grid.glslinc"
#include "colors.glslinc"
layout(set = 0, binding = 1) uniform sampler3D from;
layout(set = 0, binding = 2) uniform sampler3D aux;
layout(set = 0, binding = 3, rgba16f) uniform restrict writeonly image3D glow_out;
layout(push_constant, std430) uniform Turn { ivec4 turn; };   // 0 gathers, 1 and up spread this many cells
void main() {
	ivec3 c = ivec3(gl_GlobalInvocationID);
	ivec3 half_dims = dims.xyz / 2;
	if (any(greaterThanEqual(c, half_dims))) return;
	if (turn.x == 0) {
		vec3 sum = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			ivec3 k = c * 2 + ivec3(i & 1, (i >> 1) & 1, i >> 2);
			vec4 m = texelFetch(from, k, 0);
			float x = texelFetch(aux, k, 0).w;
			sum += fire(m.y) * (0.35 + 0.65 * clamp(m.x + m.z, 0.0, 1.0)) * look.z + ion.rgb * x / (1.0 + x) * look.w * 0.5;
		}
		imageStore(glow_out, c, vec4(sum / 8.0, 1.0));
		return;
	}
	vec4 sum = vec4(0.0);
	for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		ivec3 k = c + ivec3(x, y, z) * turn.x;
		float w = exp(-0.55 * float(x * x + y * y + z * z));
		if (all(greaterThanEqual(k, ivec3(0))) && all(lessThan(k, half_dims))) {
			sum += vec4(texelFetch(from, k, 0).rgb, 1.0) * w;
		} else {
			sum.a += w;
		}
	}
	// Each spread keeps some of the sharper light, which makes a bright middle with long soft edges.
	vec3 mine = texelFetch(from, c, 0).rgb;
	imageStore(glow_out, c, vec4(mix(sum.rgb / sum.a, mine, 0.25), 1.0));
}
