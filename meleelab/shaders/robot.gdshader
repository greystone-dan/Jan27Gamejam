shader_type spatial;
// The player robot: one mesh, with each surface's metal picked from a small palette by UV.x.
// UV.y darkens the inside and worn edges of plates. UV2 carries the grime.
uniform vec4 colors[16] : source_color;
uniform vec2 metal_rough[16];
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform float grime = 0.75;
uniform float rust = 0.5;
uniform float dents = 0.003;
uniform float power = 1.0;
// A faint grey light along his outline, so he reads in the dark.
uniform float edge = 0.9;
uniform vec3 hurt : source_color = vec3(0.0);

void fragment() {
	int slot = int(UV.x * 16.0);
	vec3 base = colors[slot].rgb;
	float big = texture(wear, UV2).r;
	float fine = texture(wear, UV2 * 4.7).r;
	float scratch = smoothstep(0.62, 0.7, texture(wear, UV2 * vec2(1.6, 11.0)).r);
	float dirt = smoothstep(0.42, 0.72, big * 0.7 + fine * 0.35) * grime;
	float rusty = smoothstep(0.58, 0.7, big * 0.6 + fine * 0.45) * rust;
	// Joints and eyes stay clean because they move.
	float clean = (slot == 3 || slot == 5 || slot == 6) ? 0.15 : 1.0;
	dirt *= clean;
	rusty *= (slot == 2 || slot == 7 || slot == 11) ? 0.1 : clean;
	// Painted panels: chipped through to bare steel, more along their edges.
	bool painted = slot == 4 || slot == 8 || slot == 9 || slot == 10;
	float chip = painted ? smoothstep(0.6, 0.66, big * 0.45 + fine * 0.55 + (1.0 - UV.y) * 0.22) : 0.0;
	float metal = mix(metal_rough[slot].x, 0.9, chip);
	float rough = mix(metal_rough[slot].y + (fine - 0.5) * 0.35, 0.42, chip);
	vec3 color = base * UV.y * (0.72 + 0.5 * fine);
	color = mix(color, vec3(0.24, 0.23, 0.215), chip);
	color = mix(color, color * 1.5 + 0.02, scratch * 0.5 * clean);
	color = mix(color, vec3(0.02, 0.018, 0.015), dirt * 0.7);
	color = mix(color, mix(vec3(0.13, 0.045, 0.018), vec3(0.26, 0.11, 0.045), fine), rusty);
	// Hammered and dented: the wear map tips the surface a little.
	float here = big * 0.6 + fine * 0.4 - chip * 0.15;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * (dFdx(here) * r1 + dFdy(here) * r2);
	NORMAL = normalize(abs(det) * NORMAL - slope * dents * clean);
	ALBEDO = slot == 6 ? vec3(0.0) : color;
	METALLIC = metal * (1.0 - dirt * 0.5) * (1.0 - rusty * 0.8);
	ROUGHNESS = mix(mix(rough, 0.85, dirt * 0.6), 0.9, rusty);
	EMISSION = (slot == 6 ? colors[6].rgb * 1.1 * power : vec3(0.0)) + hurt
		+ edge * (vec3(0.34, 0.35, 0.35) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2) + ALBEDO * 0.3);
}
