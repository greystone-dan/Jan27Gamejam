shader_type spatial;
// What a blast leaves on the floor: soot thrown out in rays, concrete broken into tilted slabs, cracks
// running out, and a few seconds of heat in the middle. Our own code.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley;
uniform float seed = 0.0;
uniform float soot = 1.0;
uniform float broken = 1.0;
uniform float hot = 0.0;
uniform vec3 stone : source_color = vec3(0.3, 0.29, 0.27);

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
float cloud(vec2 p) { return noise(p) * 0.55 + noise(p * 2.13 + 4.7) * 0.3 + noise(p * 4.41 + 9.1) * 0.15; }

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	vec2 way = p / max(r, 0.001);
	vec2 s = vec2(seed * 37.0, seed * 91.0);
	// Soot: a ragged middle, and streaks of very different lengths.
	float fine = noise(way * 13.0 - s + r * 1.5);
	float rays = noise(way * 3.2 + s) * 0.55 + fine * 0.45;
	float blotch = cloud(p * 5.0 + s);
	float reach = 0.3 + 0.75 * pow(rays, 2.2) * 1.7;
	float black = smoothstep(reach, reach * 0.3, r + (blotch - 0.5) * 0.28) * (0.6 + 1.0 * blotch);
	// Slabs: the nearest two cell middles give the plate under here and the gap between plates. Small in the
	// middle, where it was hit hardest.
	vec2 q = p * (4.6 + 4.0 * smoothstep(0.36, 0.0, r)) + s + (vec2(noise(p * 9.0), noise(p * 9.0 + 5.0)) - 0.5) * 0.55;
	vec2 cell = floor(q);
	float d1 = 9.0, d2 = 9.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			float d = distance(q, c + hash2(c));
			if (d < d1) { d2 = d1; d1 = d; id = c; } else if (d < d2) { d2 = d; }
		}
	}
	vec2 h = hash2(id + 3.7);
	float inner = 0.3 + 0.24 * (noise(way * 2.3 + s * 2.0) - 0.5);
	float smashed = smoothstep(inner + 0.03, inner - 0.03, r + (h.x - 0.5) * 0.2) * step(0.01, broken);
	float crack = smoothstep(0.1, 0.03, d2 - d1) * smashed;
	// Long cracks run out from the middle, wander, and thin to nothing.
	for (int k = 0; k < 7; k++) {
		vec2 w = hash2(vec2(float(k) * 3.1, seed * 53.0));
		float turn = (float(k) + w.x * 0.9) * TAU / 7.0 + (noise(vec2(r * 7.0, float(k) * 9.0 + seed * 31.0)) - 0.5) * 0.9 * r + (noise(vec2(r * 29.0, float(k) * 5.0)) - 0.5) * 0.12;
		vec2 line = vec2(cos(turn), sin(turn));
		float off = abs(p.x * line.y - p.y * line.x);
		float end = 0.35 + 0.6 * w.y;
		float wide = 0.011 * (1.0 - r / end);
		if (r < end && dot(p, line) > 0.0) crack = max(crack, smoothstep(wide + 0.004, wide * 0.4, off));
	}
	crack *= broken;
	// Ground-up stone lies pale round the hole, over the soot.
	float powder = smoothstep(inner + 0.3, inner, r) * smoothstep(0.42, 0.7, cloud(p * 9.0 - s) + 0.18 * fine) * min(broken, 1.0) * (1.0 - smashed);
	vec3 rough_stone = stone * (0.5 + 0.75 * h.y) * (0.55 + 0.7 * cloud(p * 22.0));
	vec3 color = mix(vec3(0.012, 0.011, 0.01), rough_stone, smashed * (1.0 - 0.6 * clamp(black * soot, 0.0, 1.0)));
	color = mix(color, stone * 1.25, powder * 0.8);
	color = mix(color, vec3(0.005), clamp(crack, 0.0, 1.0));
	float alpha = max(clamp(black * soot, 0.0, 0.93), max(smashed * 0.95 * min(broken, 1.0), max(crack * 0.95, powder * 0.55)));
	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	// Each plate lies at its own slant, so it takes the light differently from its neighbours.
	vec2 tilt = (h - 0.5) * 1.3 * smashed - way * smashed * 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(tilt.x, 1.0, tilt.y, 0.0)).xyz);
	float ember = smoothstep(0.3, 0.0, r) * hot;
	EMISSION = vec3(1.0, 0.22, 0.03) * (ember * 0.07 + hot * step(0.988, hash2(floor(p * 110.0)).x) * smoothstep(0.75, 0.1, r) * 2.5) * hot;
	ALPHA = clamp(alpha * smoothstep(1.0, 0.86, r), 0.0, 1.0);
}
