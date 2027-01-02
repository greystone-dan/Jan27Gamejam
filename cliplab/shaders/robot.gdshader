shader_type spatial;
// The player robot: one mesh, with each surface's metal picked from a small palette by UV.x.
// The model carries two baked values in its vertex colours: red is soft shadow (0 deep in a gap,
// 1 open), green is 0 on worn edges, and blue 0 says that UV2 and UV.y hold its place on the body. A model
// without them still works: there UV2 lays the grime on.
uniform vec4 colors[16] : source_color;
uniform vec2 metal_rough[16];
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform float grime = 0.75;
uniform float rust = 0.5;
uniform float dents = 0.0016;
uniform float power = 1.0;
// A faint grey light along his outline, so he reads in the dark.
uniform float edge = 0.9;
uniform vec3 hurt : source_color = vec3(0.0);

// Grime laid on flat from the side each face looks to, by where the surface sits on the body itself.
// One read a layer instead of three: his plates are flat, so the joins between sides fall on their folds.
vec3 laid(vec2 p, vec2 dx, vec2 dy, vec2 k) {
	return textureGrad(wear, p * k, dx * k, dy * k).rgb;
}

void fragment() {
	int slot = int(UV.x * 16.0);
	vec3 base = colors[slot].rgb;
	float open = COLOR.r;
	float worn = 1.0 - COLOR.g;
	float gap = 1.0 - smoothstep(0.15, 0.75, open);
	float big;
	float fine;
	float streak;
	float speck = 0.0;
	vec3 place = vec3(0.0);
	if (COLOR.b < 0.5) {
		vec3 at = vec3(UV2, UV.y);
		vec3 ax = dFdx(at);
		vec3 ay = dFdy(at);
		vec3 w = abs(cross(ax, ay));
		vec2 p = at.xy;
		vec2 dx = ax.xy;
		vec2 dy = ay.xy;
		vec2 run = vec2(7.0, 0.84);
		if (w.x >= w.y && w.x >= w.z) {
			p = at.zy;
			dx = ax.zy;
			dy = ay.zy;
		} else if (w.y >= w.z) {
			p = at.xz;
			dx = ax.xz;
			dy = ay.xz;
			run = vec2(7.0);
		}
		place = at;
		big = laid(p, dx, dy, vec2(1.6)).r;
		fine = laid(p + 0.37, dx, dy, vec2(6.0)).r;
		streak = laid(p, dx, dy, run).r;
		// Only the painted plates have the small flecks.
		if (slot >= 12 || slot == 8) {
			speck = laid(p + 0.71, dx, dy, vec2(19.0)).r;
		}
	} else {
		big = texture(wear, UV2 * 1.1).r;
		fine = texture(wear, UV2 * 5.3 + 0.37).r;
		streak = texture(wear, UV2 * vec2(7.0, 0.7)).r;
	}
	bool painted = slot == 4 || slot == 8 || slot == 9 || slot == 10 || slot >= 12;
	// Joints and eyes stay clean because they move.
	float clean = (slot == 3 || slot == 5 || slot == 6) ? 0.15 : 1.0;
	float soft = (slot == 2 || slot == 7 || slot == 11) ? 0.1 : clean;

	// Paint rubs through to bare steel along the edges and in a few patches.
	float patches = big * 0.55 + fine * 0.45;
	float chip = painted ? clamp(smoothstep(0.34, 0.5, patches) * worn + smoothstep(0.63, 0.66, patches), 0.0, 1.0) : 0.0;
	float halo = painted ? smoothstep(0.56, 0.66, patches) * (1.0 - chip) : 0.0;
	float shine = painted ? 0.0 : worn * smoothstep(0.3, 0.55, fine) * soft;
	float metal = mix(metal_rough[slot].x, 0.85, max(chip, shine));
	float rough = mix(metal_rough[slot].y + (fine - 0.5) * 0.22, 0.4, max(chip, shine));
	vec3 color = base * (0.86 + 0.28 * big);
	color = mix(color, vec3(0.30, 0.29, 0.27), chip);
	color = mix(color, color * 1.7 + 0.03, shine * 0.8);

	// The pale and painted plates are marked like pen on paper: sharp dark flecks in loose clusters, and
	// short slanted strokes where a shadow starts.
	float ink = 0.0;
	if (slot >= 12 || slot == 8) {
		chip = 0.0;
		halo *= 0.35;
		color = base * (0.84 + 0.3 * big);
		metal = metal_rough[slot].x;
		rough = metal_rough[slot].y;
		// Flecks gather where the big cloud is thick, and leave the rest of the plate calm.
		float here_ink = smoothstep(0.52, 0.66, big);
		ink = smoothstep(0.0, 0.03, patches - 0.755 + worn * 0.15) * 0.9;
		ink = max(ink, smoothstep(0.0, 0.04, speck - 0.865 + here_ink * 0.20 + worn * 0.06) * 0.85);
		float line = (place.x + place.y * 0.8 + place.z) * 95.0;
		float wide = fwidth(line);
		float stroke = smoothstep(0.17, 0.17 - max(wide, 0.06), abs(fract(line) - 0.5)) * (1.0 - smoothstep(0.35, 0.8, wide));
		ink = max(ink, stroke * smoothstep(0.78, 0.40, open + (fine - 0.5) * 0.6) * 0.5);
	}

	// Rust starts round the chips and in the gaps; dirt runs down from them.
	float rusty = clamp(halo * 0.8 + gap * smoothstep(0.45, 0.62, patches) * 0.8, 0.0, 1.0) * rust * soft * 1.6;
	float dirt = clamp(gap * 0.85 + smoothstep(0.52, 0.74, streak) * 0.35 + smoothstep(0.55, 0.75, big) * 0.25, 0.0, 1.0) * grime * soft * (1.0 - chip * 0.6);
	color = mix(color, mix(vec3(0.10, 0.04, 0.018), vec3(0.20, 0.085, 0.035), fine), clamp(rusty, 0.0, 0.85));
	color = mix(color, vec3(0.022, 0.020, 0.017), dirt * 0.75);
	color = mix(color, vec3(0.016, 0.015, 0.014), ink);
	color *= mix(0.35, 1.0, smoothstep(0.0, 0.7, open));

	// Lightly hammered: the wear map tips the surface a little.
	float here = big * 0.75 + fine * 0.25 - chip * 0.12;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * (dFdx(here) * r1 + dFdy(here) * r2);
	NORMAL = normalize(abs(det) * NORMAL - slope * dents * soft);
	ALBEDO = slot == 6 ? vec3(0.0) : color;
	METALLIC = metal * (1.0 - dirt * 0.5) * (1.0 - clamp(rusty, 0.0, 1.0) * 0.8);
	ROUGHNESS = clamp(mix(mix(rough, 0.85, dirt * 0.6), 0.9, clamp(rusty, 0.0, 1.0)), 0.12, 1.0);
	AO = open;
	AO_LIGHT_AFFECT = 0.45;
	EMISSION = (slot == 6 ? colors[6].rgb * 1.1 * power : vec3(0.0)) + hurt
		+ edge * open * (vec3(0.34, 0.35, 0.35) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2) + ALBEDO * 0.3);
}
