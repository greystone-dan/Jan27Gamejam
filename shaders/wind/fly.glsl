#[compute]
#version 450
// Moves every spark: falling, slowing, carried by the same air as the smoke, and bouncing off what is solid.
layout(local_size_x = 64) in;
#include "grid.glslinc"
#include "bits.glslinc"
layout(set = 0, binding = 1, std430) restrict buffer Bits { Bit bits[]; };
layout(set = 0, binding = 2, std430) restrict writeonly buffer Shown { float shown[]; };
layout(set = 0, binding = 3) uniform sampler3D vel;
layout(set = 0, binding = 4) uniform sampler3D solid;
layout(push_constant, std430) uniform Turn { ivec4 turn; };  // how many, floats for each in the picture
void hide(uint o) { for (uint k = 0u; k < 12u; k++) shown[o + k] = 0.0; }
void main() {
	uint i = gl_GlobalInvocationID.x;
	if (i >= uint(turn.x)) return;
	uint o = i * uint(turn.y);
	Bit b = bits[i];
	if (b.at.w <= 0.0) { hide(o); return; }
	float dt = clock.w;
	seed = i * 1973u + uint(clock.z) * 9277u + 3u;
	rand();
	b.at.w -= dt;
	vec3 size = vec3(dims.xyz) * H;
	vec3 uvw = (b.at.xyz - origin.xyz) / size;
	bool in_ = all(greaterThan(uvw, vec3(0.0))) && all(lessThan(uvw, vec3(1.0)));
	vec3 wind = in_ ? textureLod(vel, uvw, 0.0).xyz : vec3(0.0);
	// The faster it goes, the harder the air holds it back: out like a shot, then it hangs and drops.
	float grip = 1.0 - exp(-dt * (b.kind.y + 0.07 * max(length(b.vel.xyz) - 6.0, 0.0)));
	b.vel.xyz = mix(b.vel.xyz, wind, grip);
	// Light things hardly fall.
	b.vel.y -= 9.8 * dt * clamp(1.6 - b.kind.y * 0.28, 0.02, 1.0);
	vec3 next = b.at.xyz + b.vel.xyz * dt;
	vec3 n = vec3(0.0);
	float pad = 0.012;
	if (next.y < pad) {
		n = vec3(0.0, 1.0, 0.0);
		next.y = pad;
	} else if (in_) {
		vec3 to = (next - origin.xyz) / size;
		if (textureLod(solid, to, 0.0).w > 0.5 && textureLod(solid, uvw, 0.0).w < 0.5) {
			vec3 e = H / size;
			n = -vec3(textureLod(solid, to + vec3(e.x, 0, 0), 0.0).w - textureLod(solid, to - vec3(e.x, 0, 0), 0.0).w,
				textureLod(solid, to + vec3(0, e.y, 0), 0.0).w - textureLod(solid, to - vec3(0, e.y, 0), 0.0).w,
				textureLod(solid, to + vec3(0, 0, e.z), 0.0).w - textureLod(solid, to - vec3(0, 0, e.z), 0.0).w);
			n = length(n) > 0.01 ? normalize(n) : -normalize(b.vel.xyz);
			next = b.at.xyz;
		}
	}
	float into = -dot(b.vel.xyz, n);
	if (into > 0.0 && dot(n, n) > 0.0) {
		b.vel.xyz += n * into * (1.0 + b.kind.z * (0.5 + 0.7 * rand()));
		b.vel.xyz *= 0.72;
		if (into > 1.2) {
			b.vel.xyz += ball() * into * (b.color.w > 0.5 ? 0.32 : 0.1);
			b.color.w = 0.0;
			b.kind.w *= 0.85;
		}
	}
	// Some hot ones burst in the air into three, as steel does. All of a three share a number, so they go together.
	uint three = (i / 3u) * 747796405u + 2891336453u;
	float luck = float((three >> 9) & 1023u) / 1023.0;
	if (luck < 0.3 && b.color.w > 0.5 && b.kind.x > 1.3 && b.at.w < b.vel.w * (0.45 + luck)) {
		b.color.w = 0.0;
		b.vel.xyz = b.vel.xyz * 0.75 + ball() * (2.0 + 0.16 * length(b.vel.xyz));
		b.at.w *= 0.4 + 0.6 * rand();
		b.kind.w *= 0.8;
	}
	b.at.xyz = next;
	bits[i] = b;
	// Three in the same place would be three times as bright: until they split, only one shows.
	float left = b.at.w / max(b.vel.w, 0.001);
	if (b.at.w <= 0.0 || b.color.w > 1.5) { hide(o); return; }
	shown[o] = 1.0; shown[o + 1u] = 0.0; shown[o + 2u] = 0.0; shown[o + 3u] = b.at.x;
	shown[o + 4u] = 0.0; shown[o + 5u] = 1.0; shown[o + 6u] = 0.0; shown[o + 7u] = b.at.y;
	shown[o + 8u] = 0.0; shown[o + 9u] = 0.0; shown[o + 10u] = 1.0; shown[o + 11u] = b.at.z;
	shown[o + 12u] = b.color.r; shown[o + 13u] = b.color.g; shown[o + 14u] = b.color.b; shown[o + 15u] = b.kind.w;
	shown[o + 16u] = b.vel.x; shown[o + 17u] = b.vel.y; shown[o + 18u] = b.vel.z;
	shown[o + 19u] = b.kind.x * sqrt(left);
}
