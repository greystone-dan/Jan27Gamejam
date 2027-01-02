shader_type spatial;
// Damage on walls and cover, every mark drawn in one go: a bite out of concrete, a punched dent in metal,
// a splintered hole in wood, and the soot a blast throws up a wall. Our own code.
// Each mark carries: kind + seed, then how far up, left and right the wall goes on, in half widths.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley;
uniform vec3 stone : source_color = vec3(0.4, 0.385, 0.355);
varying flat vec4 mine;

void vertex() { mine = INSTANCE_CUSTOM; }

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1, 0)).x, f.x), mix(hash2(i + vec2(0, 1)).x, hash2(i + vec2(1, 1)).x, f.x), f.y);
}

// How deep the concrete is bitten here, 0 to 1. Flat broken faces, not a smooth bowl.
float bite(vec2 p, vec2 s) {
	float r = length(p) + (noise(p * 2.6 + s) - 0.5) * 0.42 + (noise(p * 7.0 + s) - 0.5) * 0.16;
	vec2 q = p * 4.5 + s;
	vec2 cell = floor(q);
	float near = 9.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = cell + vec2(float(x), float(y));
		float d = distance(q, c + hash2(c));
		if (d < near) { near = d; id = c; }
	}
	vec2 h = hash2(id + 1.7);
	float plane = dot(q - id - 0.5, h - 0.5) * 0.5 + h.x * 0.22;
	float bowl = smoothstep(0.6, 0.52, r) * 0.28 + smoothstep(0.55, 0.12, r) * 0.5;
	return clamp(bowl + plane * smoothstep(0.58, 0.4, r), 0.0, 1.0) + smoothstep(0.2, 0.08, r) * 0.5;
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0;
	if (p.y > mine.g || p.x < mine.b || p.x > mine.a) discard;
	float kind = floor(mine.r);
	vec2 s = vec2(fract(mine.r) * 71.0, fract(mine.r) * 133.0);
	float r = length(p);
	vec2 way = p / max(r, 0.001);
	float edge = smoothstep(1.0, 0.85, r);
	vec3 color = vec3(0.01);
	float alpha = 0.0;
	vec3 lean = vec3(0.0, 0.0, 1.0);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	if (kind < 0.5) {
		float e = 0.045;
		float h = bite(p, s);
		vec2 slope = vec2(bite(p + vec2(e, 0.0), s) - h, bite(p + vec2(0.0, e), s) - h) / e;
		lean = normalize(vec3(slope * 0.42, 1.0));
		float in_it = smoothstep(0.03, 0.12, h);
		// Fresh stone is paler than the old face, and darkest at the bottom of the hole.
		color = stone * (0.72 + 0.55 * noise(p * 16.0 + s)) * (1.15 - 0.95 * smoothstep(0.35, 1.25, h));
		float powder = smoothstep(0.95, 0.5, r + (noise(way * 5.0 + s) - 0.5) * 0.5) * smoothstep(0.35, 0.75, noise(p * 9.0 - s));
		float crack = 0.0;
		for (int k = 0; k < 4; k++) {
			vec2 w = hash2(vec2(float(k) * 3.1, s.x));
			float turn = (float(k) + w.x) * TAU / 4.0 + (noise(vec2(r * 6.0, float(k) * 9.0 + s.x)) - 0.5) * 0.8 * r;
			vec2 line = vec2(cos(turn), sin(turn));
			float end = 0.55 + 0.42 * w.y;
			float wide = 0.03 * (1.0 - r / end);
			if (r < end && dot(p, line) > 0.0) crack = max(crack, smoothstep(wide + 0.01, wide * 0.3, abs(p.x * line.y - p.y * line.x)));
		}
		color = mix(mix(stone * 1.1, vec3(0.012), crack), color, in_it);
		alpha = max(in_it, max(crack * 0.85, powder * 0.34));
	} else if (kind < 1.5) {
		// Metal: a hole with its lip pushed up bright, paint flaked off round it.
		float j = r + (noise(way * 4.0 + s) - 0.5) * 0.09;
		float lip = smoothstep(0.5, 0.36, j) * smoothstep(0.2, 0.28, j);
		float hole = smoothstep(0.27, 0.2, j);
		float bare = smoothstep(0.06, -0.02, j - 0.5 - 0.35 * (noise(way * 3.0 - s) - 0.35));
		lean = normalize(vec3(way * (smoothstep(0.28, 0.5, j) - 0.45) * 2.2 * step(j, 0.55), 1.0));
		color = mix(vec3(0.3, 0.29, 0.27), vec3(0.72, 0.7, 0.66), lip);
		color = mix(color, vec3(0.004), hole);
		METALLIC = 0.85 * (1.0 - hole);
		ROUGHNESS = 0.38;
		SPECULAR = 0.5;
		float burn = smoothstep(0.95, 0.4, r) * 0.35;
		alpha = max(max(bare * 0.9, hole), burn);
		color = mix(vec3(0.01), color, max(bare, hole));
	} else if (kind < 2.5) {
		// Wood: splinters lifted along the grain, pale inside, black at the bottom.
		vec2 g = vec2(p.x * 2.1, p.y);
		float grain = noise(vec2(p.x * 22.0 + s.x, p.y * 1.6 + s.y));
		float j = length(g) + (grain - 0.5) * 0.7;
		float torn = smoothstep(0.62, 0.5, j);
		float hole = smoothstep(0.3, 0.16, length(g) + (grain - 0.5) * 0.18);
		lean = normalize(vec3((grain - 0.5) * 2.4, -p.y * 0.5, 1.0));
		color = mix(vec3(0.5, 0.32, 0.15) * (0.55 + 0.8 * grain), vec3(0.01, 0.006, 0.003), hole);
		alpha = max(torn * 0.95, hole);
	} else {
		// Soot: licked up and outward from where the blast stood.
		float rays = noise(way * 3.0 + s) * 0.55 + noise(way * 12.0 - s + r * 1.5) * 0.45;
		float cloud = noise(p * 4.0 + s) * 0.6 + noise(p * 9.0 - s) * 0.4;
		float reach = 0.55 + 1.2 * pow(rays, 2.0);
		alpha = smoothstep(reach, reach * 0.2, length(vec2(p.x, p.y - max(p.y, 0.0) * 0.25)) + (cloud - 0.5) * 0.35) * (0.75 + 0.7 * cloud);
		alpha = min(alpha, 0.9);
		color = vec3(0.008);
	}
	ALBEDO = color;
	NORMAL = normalize(TANGENT * lean.x + BINORMAL * lean.y + NORMAL * lean.z);
	ALPHA = clamp(alpha * edge, 0.0, 1.0);
}
