#[compute]
#version 450
// Looks through the smoke from the camera, on a smaller picture than the screen.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
#include "grid.glslinc"
#include "colors.glslinc"
#include "bricks.glslinc"
layout(set = 0, binding = 1) uniform sampler3D matter;
layout(set = 0, binding = 2) uniform sampler3D aux;
layout(set = 0, binding = 3) uniform sampler3D lit;
layout(set = 0, binding = 4) uniform sampler3D noise;
layout(set = 0, binding = 5) uniform sampler3D vel;
layout(set = 0, binding = 6) uniform sampler2D depth;
layout(set = 0, binding = 7, rgba16f) uniform restrict writeonly image2D picture;
layout(set = 0, binding = 8, rg16f) uniform restrict writeonly image2D picture_depth;
layout(set = 0, binding = 10) uniform sampler3D busy;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(px, ivec2(screen.xy)))) return;
	vec2 uv = (vec2(px) + 0.5) / screen.xy;
	// The nearest of the four full-size pixels under this one would lose thin gaps; take one of them in turn.
	float z = texelFetch(depth, min(ivec2(uv * screen.zw), ivec2(screen.zw) - 1), 0).r;
	vec4 solid_at = from_clip * vec4(uv * 2.0 - 1.0, z, 1.0);
	vec4 far_at = from_clip * vec4(uv * 2.0 - 1.0, 0.0001, 1.0);
	vec3 end = (z > 0.00005 ? solid_at.xyz / solid_at.w : far_at.xyz / far_at.w);
	vec3 ray = end - eye.xyz;
	float stop = length(ray);
	ray /= stop;
	float seen = dot(end - eye.xyz, ahead.xyz);

	vec3 size = vec3(dims.xyz) * H;
	vec3 inv = 1.0 / (ray + vec3(equal(ray, vec3(0.0))) * 1e-6);
	vec3 a = (origin.xyz - eye.xyz) * inv;
	vec3 b = (origin.xyz + size - eye.xyz) * inv;
	vec3 lo = min(a, b), hi = max(a, b);
	float t0 = max(max(lo.x, lo.y), max(lo.z, 0.0));
	float t1 = min(min(hi.x, hi.y), min(hi.z, stop));
	vec4 sum = vec4(0.0);
	vec4 volt = vec4(0.0);      // where along the ray the charge is, and how much
	float deep = 0.0;
	if (t1 > t0) {
		// Measured to the far side of the box, not to what stands in the smoke: otherwise the rays either side of a
		// hidden edge step differently and the edge shows through.
		float gap = clamp((min(min(hi.x, hi.y), hi.z) - t0) / 30.0, H * 0.75, H * 2.2);
		// A room full of smoke is soft all over, and can be looked through in longer steps.
		gap *= 1.0 + 0.45 * smoothstep(0.3, 0.65, eye.w);
		float start = fract(52.9829189 * fract(dot(vec2(px) + 5.588238 * mod(clock.z, 8.0), vec2(0.06711056, 0.00583715))));
		float t = t0 + gap * start;
		// Straight to the first bricks with something to see in them, and past the empty ones between.
		float wide = H * 4.0;
		a = (origin.xyz + vec3(seen_low.xyz) * wide - eye.xyz) * inv;
		b = (origin.xyz + vec3(seen_high.xyz + 1) * wide - eye.xyz) * inv;
		lo = min(a, b), hi = max(a, b);
		t += gap * max(0.0, ceil((max(max(lo.x, lo.y), lo.z) - t) / gap));
		t1 = seen_high.x < seen_low.x ? t0 : min(t1, min(min(hi.x, hi.y), hi.z));
		ivec3 last = dims.xyz / 4 - 1;
		// Smoke between the camera and the player thins out, and the more the nearer it is to that line, so a fight
		// inside a cloud can still be followed. A wisp, such as gun smoke, is left alone.
		vec3 to_hero = hero.xyz - eye.xyz;
		float hero_far = length(to_hero);
		to_hero /= max(hero_far, 0.01);
		float beside = length(cross(ray, to_hero)), along_ = dot(ray, to_hero);
		vec4 was = vec4(0.0);       // how far the last bit had come, and where it was
		for (int i = 0; i < 72 && t < t1; i++) {
			vec3 p = eye.xyz + ray * t;
			ivec3 k = clamp(ivec3((p - origin.xyz) / wide), ivec3(0), last);
			if (texelFetch(busy, k, 0).y < 0.5) {
				vec3 edge = (origin.xyz + (vec3(k) + step(0.0, ray)) * wide - eye.xyz) * inv;
				t += gap * max(1.0, ceil((min(min(edge.x, edge.y), edge.z) - t) / gap));
				continue;
			}
			vec3 uvw = (p - origin.xyz) / size;
			// Between two steps of the air, slide it along the way it was going.
			if (ahead.w > 0.0) uvw -= textureLod(vel, uvw, 0.0).xyz * ahead.w / size;
			vec4 m = textureLod(matter, uvw, 0.0);
			float raw = m.x + m.w;
			if (raw + m.y * 0.5 < 0.012) {
				vec4 far_x = textureLod(aux, uvw, 0.0);
				if (far_x.w < 0.02) { t += gap * 1.5; continue; }
			}
			vec4 x = textureLod(aux, uvw, 0.0);
			// The fine shapes are fixed to the air, not to the room, so they roll with it.
			vec3 q = p + x.xyz;
			vec4 n1 = textureLod(noise, q * 0.42, 0.0);
			vec4 n2 = textureLod(noise, q * 1.35 + 0.37, 0.0);
			// Where the air has been wrung out, neighbours come from far apart and the detail would turn to stripes.
			float wrung = was.w > 0.0 ? length(x.xyz - was.xyz) / max(t - was.w, H) : 0.0;
			was = vec4(x.xyz, t);
			n2 = mix(n2, vec4(0.5), smoothstep(0.5, 1.8, wrung));
			n1 = mix(n1, vec4(0.5), 0.85 * smoothstep(1.4, 4.0, wrung));
			// The simulated cells are coarse and their blobs too smooth. Look a little to one side, by the
			// same noise, and every edge breaks up into curls.
			vec3 bent = uvw + (vec3(n1.r, n2.r, n1.a) - 0.5) * look.y * vec3(1.1, 0.8, 1.1) / size;
			m = mix(m, textureLod(matter, bent, 0.0), 0.85);
			raw = m.x + m.w;
			float bumps = n1.r * 0.62 + n2.g * 0.38;
			float wear = look.y * (1.0 - bumps);
			float body = max(raw - wear * (0.25 + 0.75 * smoothstep(1.6, 0.1, raw)), 0.0);
			body *= 0.3 + 1.4 * bumps;
			body *= 1.0 - hero.w * smoothstep(3.1, 0.7, beside * t) * smoothstep(0.9, -0.6, along_ * t - hero_far) * smoothstep(0.08, 0.4, sum.a);
			vec4 glow_ = textureLod(lit, uvw, 0.0);
			// Each lump is lit from above and shaded below, which the coarse grid alone is too soft to show.
			float above = textureLod(noise, (q + vec3(0.05, 0.13, 0.04)) * 0.42, 0.0).r;
			float relief = clamp(1.0 + (n1.r - above) * 5.0, 0.3, 1.9);
			// Soot is nearly black where it is thick and grey where light gets through it. Dust is pale.
			vec3 skin = mix(mix(vec3(0.15, 0.145, 0.14), vec3(0.075, 0.07, 0.068), smoothstep(0.15, 1.3, raw)), vec3(0.21, 0.2, 0.185), m.w / max(raw, 0.001));
			vec3 color = skin * glow_.rgb * relief;
			float cover = 1.0 - exp(-body * look.x * gap);
			// Fire. The lumps cool and go dark first, while the cracks between them still glow.
			float young = smoothstep(0.75, 1.7, m.y);
			float hot = m.y * mix(1.45 - 1.15 * bumps, 1.0, young * 0.45) + (0.5 - n2.r) * 0.55 * smoothstep(0.1, 0.5, m.y);
			vec3 flame = fire(hot) * look.z * smoothstep(0.26, 0.62, hot);
			// Electricity: only a faint haze here. The bright threads are drawn once, at the end.
			float charged = x.w / (1.0 + 0.55 * x.w);
			volt += vec4(x.xyz, 1.0) * charged * gap * (1.0 - sum.a);
			vec3 bolt = vec3(ion.g * 0.5, ion.r * 0.45, ion.b) * charged * look.w * 0.07;
			vec3 add = color * cover + (flame + bolt) * gap * mix(1.0, 0.4, cover);
			float through = 1.0 - sum.a;
			sum.rgb += add * through;
			float block = clamp(cover + smoothstep(0.35, 1.2, hot) * gap * 1.1, 0.0, 1.0);
			deep += t * block * through;
			sum.a += block * through;
			if (sum.a > 0.97) break;
			t += gap;
		}
	}
	// Lightning crawling through the charged air. Adding threads up along the ray blurs them into cloud, so
	// they are looked up once, at the middle of the charge: sharper, and one look instead of sixty.
	if (volt.w > 0.01) {
		// Looked up on one flat sheet at chest height, pushed about by the air, so that a line stays a line.
		vec3 q = eye.xyz + ray * ((0.9 - eye.y) / min(ray.y, -0.05)) + volt.xyz / volt.w * 0.15;
		float beat = floor(clock.y * 24.0);
		vec3 jump = vec3(0.37, 0.71, 0.13) * beat * 0.06;
		vec4 w = textureLod(noise, q * 0.55, 0.0);
		vec3 kink = (w.rga - 0.5) * 0.05;
		// A line runs wherever a smooth field crosses zero. Worked out here, as the stored lines are too coarse.
		float big = abs(textureLod(noise, q * 0.30 + kink + jump, 0.0).a - textureLod(noise, q * 0.27 - kink - jump + 0.5, 0.0).a);
		float small_ = abs(textureLod(noise, q * 0.5 + kink - jump * 1.7, 0.0).a - 0.5);
		float power = 1.0 - exp(-volt.w * 1.6);
		// Only here and there, a few at a time, and never the same ones for long.
		float where = smoothstep(0.5, 0.64, textureLod(noise, q * 0.19 + jump * 2.3, 0.0).r);
		float core = (smoothstep(0.011, 0.002, big) + 0.35 * smoothstep(0.010, 0.002, small_) * smoothstep(0.25, 0.8, power)) * where;
		float halo = (0.16 * exp(-big * 30.0) + 0.07 * exp(-small_ * 36.0)) * (0.35 + 0.65 * where);
		vec3 violet = vec3(ion.g * 0.62, ion.r * 0.5, ion.b);
		sum.rgb += (mix(ion.rgb, vec3(1.0), 0.55) * core * 2.6 + violet * halo) * power * smoothstep(0.02, 0.35, volt.w) * look.w;
	}
	float mid = sum.a > 0.001 ? deep / sum.a * dot(ray, ahead.xyz) : 1000.0;
	imageStore(picture, px, sum);
	imageStore(picture_depth, px, vec4(min(seen, 1000.0), min(mid, 1000.0), 0.0, 0.0));
}
