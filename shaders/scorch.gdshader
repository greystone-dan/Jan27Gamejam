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
	// Soot: dense in the middle, then rays of it.
	float rays = noise(way * 6.0 + s) * 0.6 + noise(way * 15.0 - s + r) * 0.4;
	float blotch = cloud(p * 5.0 + s);
	float reach = 0.42 + 0.58 * rays * rays * 1.6;
	float black = smoothstep(reach, reach * 0.25, r) * (0.55 + 0.7 * blotch);
	black += smoothstep(0.42, 0.1, r) * 0.35;
	// Slabs: the nearest two cell middles give the plate under here and the gap between plates.
	vec2 q = p * 5.2 + s + (vec2(noise(p * 9.0), noise(p * 9.0 + 5.0)) - 0.5) * 0.5;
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
	float gap = d2 - d1;
	float inner = 0.34 + 0.16 * (noise(way * 3.0 + s * 2.0) - 0.5);
	float smashed = smoothstep(inner + 0.05, inner - 0.05, r + (h.x - 0.5) * 0.16) * step(0.01, broken);
	// Cracks run on past the slabs and thin out.
	float far = smoothstep(0.95, 0.2, r + (noise(way * 4.0 - s) - 0.5) * 0.7);
	float width = mix(0.015, 0.1, smashed) * far;
	float crack = smoothstep(width, width * 0.35, gap) * step(0.004, width) * step(0.45, noise(id * 0.7 + s) + smashed + 0.15) * broken;
	vec3 color = mix(vec3(0.012, 0.011, 0.01), stone * (0.55 + 0.6 * h.y) * (0.6 + 0.6 * cloud(p * 22.0)), smashed * (1.0 - 0.75 * clamp(black * soot * (0.5 + 0.8 * blotch), 0.0, 1.0)));
	color = mix(color, vec3(0.006), clamp(crack, 0.0, 1.0));
	float alpha = max(clamp(black * soot, 0.0, 0.93), max(smashed * 0.92 * min(broken, 1.0), crack * 0.95));
	ALBEDO = color;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	// Each plate lies at its own slant, so it takes the light differently from its neighbours.
	vec2 tilt = (h - 0.5) * 0.9 * smashed + way * smashed * 0.22 * smoothstep(0.0, inner, r);
	NORMAL = normalize((VIEW_MATRIX * vec4(tilt.x, 1.0, tilt.y, 0.0)).xyz);
	float ember = smoothstep(0.3, 0.0, r) * hot;
	EMISSION = vec3(1.0, 0.22, 0.03) * (ember * (0.05 + 0.4 * crack) + hot * step(0.988, hash2(floor(p * 110.0)).x) * smoothstep(0.75, 0.1, r) * 2.5) * hot;
	ALPHA = clamp(alpha * smoothstep(1.0, 0.86, r), 0.0, 1.0);
}
