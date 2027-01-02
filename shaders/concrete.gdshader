shader_type spatial;
// Old poured concrete, laid on in world space so any two pieces join up. Our own textures,
// baked by tools/concrete/bake.py. Everything the Style sliders change is a uniform here.
// mask: R broad tone, G pores and stones, B cracks, A water runs.
uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.4, 0.39, 0.37);
uniform float warm = 0.0;      // -1 blue grey .. 1 sandy
uniform float grime = 0.8;
uniform float wet = 0.5;
uniform float cracks = 0.8;
uniform float streaks = 0.8;
uniform float bumps = 1.0;
uniform float forms = 1.0;     // seams and tie holes where the boards stood
uniform float shade = 1.0;     // this piece lighter or darker than the rest
// What sets one level apart from the next.
uniform vec3 cast_colour = vec3(1.0);
uniform float dust_over = 0.0;
uniform float burn = 0.0;
uniform float rust_over = 0.0;
// The browser's renderer draws the same stains far harder (they read as spills), so they are eased there.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float STAIN = 0.5;
#else
const float STAIN = 1.0;
#endif
varying vec3 spot;
varying vec3 face;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float line_at(float x, float every, float wide) {
	float d = abs(fract(x / every + 0.5) - 0.5) * every;
	return 1.0 - smoothstep(wide * 0.5, wide, d);
}

void fragment() {
	vec3 n = normalize(face);
	vec3 w = pow(abs(n), vec3(8.0));
	w /= w.x + w.y + w.z;
	const float s = 0.27;
	vec2 ux = spot.zy * vec2(s, -s);
	vec2 uy = spot.xz * s;
	vec2 uz = spot.xy * vec2(s, -s);
	vec4 m = texture(mask, ux) * w.x + texture(mask, uy) * w.y + texture(mask, uz) * w.z;
	// A second, much bigger look at the same picture breaks up the repeat.
	vec4 big = texture(mask, ux * 0.23 + 0.31) * w.x + texture(mask, uy * 0.23 + 0.31) * w.y + texture(mask, uz * 0.23 + 0.31) * w.z;

	float up = smoothstep(0.7, 0.95, n.y);
	float side = 1.0 - smoothstep(0.35, 0.7, abs(n.y));

	vec3 color = tint * shade * mix(vec3(0.9, 0.99, 1.08), vec3(1.08, 1.0, 0.87), warm * 0.5 + 0.5);
	color *= mix(1.0, mix(0.68, 1.3, m.r) * mix(0.8, 1.18, big.r), mix(0.5, 1.0, STAIN));
	color *= 0.6 + m.g * 0.8;
	float r = 0.9 - (m.g - 0.5) * 0.25;

	// Cracks only here and there, not a net over everything.
	float crack = m.b * smoothstep(0.38, 0.62, big.g * 0.4 + big.r * 0.6) * cracks;
	color *= 1.0 - clamp(crack, 0.0, 1.0) * 0.8;

	// Seams between pours, and the holes the formwork ties left.
	float seam = 0.0;
	float hole = 0.0;
	float rust_run = 0.0;
	if (forms > 0.0) {
		float along = abs(n.x) > abs(n.z) ? spot.z : spot.x;
		seam = max(line_at(along, 2.0, 0.018), line_at(spot.y + 0.05, 1.25, 0.018)) * side;
		vec2 cell = vec2(fract(along / 1.0 + 0.5) - 0.5, (fract(spot.y / 1.25 + 0.5) - 0.5) * 1.25);
		hole = (1.0 - smoothstep(0.035, 0.055, length(cell))) * side * step(0.3, spot.y);
		// Some of the ties have bled rust.
		float pick = fract(sin(floor(along + 0.5) * 91.7 + floor(spot.y / 1.25 + 0.5) * 17.3) * 4375.5);
		rust_run = (1.0 - smoothstep(0.015, 0.07, abs(cell.x + (m.r - 0.5) * 0.04))) * smoothstep(0.0, -0.06, cell.y) * smoothstep(-0.55, -0.06, cell.y) * step(0.72, pick) * side;
		color *= 1.0 - seam * 0.4 * forms;
		color *= 1.0 - hole * 0.75 * forms;
		color = mix(color, vec3(0.12, 0.052, 0.018) * (0.6 + m.g), rust_run * 0.8 * forms);
	}

	// Water runs down the walls from above.
	float run = (texture(mask, vec2(spot.z * 0.31, -spot.y * 0.13)).a * w.x + texture(mask, vec2(spot.x * 0.31, -spot.y * 0.13)).a * w.z) * side;
	run *= streaks;
	color *= 1.0 - clamp(run, 0.0, 1.0) * 0.6;
	r = mix(r, 0.6, clamp(run * wet, 0.0, 1.0));

	// Muck where wall meets floor, and blotches trodden into the floor.
	float foot = (1.0 - smoothstep(0.0, 0.35 + m.r * 0.5, spot.y)) * side * step(-0.05, spot.y);
	float blot = smoothstep(0.5, 0.88, big.r * 0.55 + m.r * 0.45) * up;
	float dirt = clamp((foot * 0.9 + blot * 0.6) * grime, 0.0, 1.0) * STAIN;
	color = mix(color, color * vec3(0.3, 0.27, 0.22), dirt);
	// Dust settles on the tops of things standing off the floor.
	float dust = up * smoothstep(0.15, 0.4, spot.y) * (0.4 + m.r * 0.6);
	color = mix(color, color * 1.25 + 0.015, dust * 0.6);

	color *= cast_colour;
	// Drifts of pale dust, black scorch, or rust bleeding over everything.
	float patchy = big.r * 0.6 + m.r * 0.4;
	float drift = up * smoothstep(0.45, 0.72, patchy) * dust_over;
	color = mix(color, vec3(0.36, 0.3, 0.21) * (0.7 + m.g * 0.6), drift * 0.75);
	r = mix(r, 1.0, drift);
	float scorch = smoothstep(0.5, 0.7, texture(mask, uy * 0.37 + 0.7).r * 0.75 + m.r * 0.25) * burn;
	color = mix(color, vec3(0.012, 0.01, 0.009), scorch * 0.9 * STAIN);
	float rusted = smoothstep(0.54, 0.9, texture(mask, uy * 0.3 + 0.15).r * 0.6 * w.y + big.g * (0.4 + 0.6 * (1.0 - w.y)) + m.r * 0.15) * rust_over;
	color = mix(color, vec3(0.19, 0.105, 0.035) * (0.6 + m.g * 0.8), rusted * 0.7 * STAIN);

	// Standing water on the floor.
	float pool = up * (1.0 - smoothstep(0.05, 0.2, abs(spot.y))) * smoothstep(0.6, 0.68, big.a * 0.25 + 0.75 * (texture(mask, spot.xz * 0.047 + 0.6).r)) * clamp(wet, 0.0, 1.5);
	pool = clamp(pool, 0.0, 1.0);
	float damp = clamp(pool * 3.0, 0.0, 1.0);
	color *= 1.0 - damp * 0.45 * STAIN;
	r = mix(r, 0.12, pool);

	// Relief, worked out in the world and handed back to the camera.
	float deep = bumps * (1.0 - pool);
	vec2 tx = (texture(relief, ux).xy * 2.0 - 1.0) * deep;
	vec2 ty = (texture(relief, uy).xy * 2.0 - 1.0) * deep;
	vec2 tz = (texture(relief, uz).xy * 2.0 - 1.0) * deep;
	vec3 bent = n;
	bent += vec3(0.0, tx.y, tx.x) * w.x;
	bent += vec3(ty.x, 0.0, -ty.y) * w.y;
	bent += vec3(tz.x, tz.y, 0.0) * w.z;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bent), 0.0)).xyz);

	ALBEDO = color;
	ROUGHNESS = clamp(r, 0.08, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.35 + pool * 0.25;
	AO = 1.0 - clamp(crack * 0.5 + hole * 0.6 + seam * 0.25 + foot * 0.35, 0.0, 0.8);
	AO_LIGHT_AFFECT = 0.4;
}
