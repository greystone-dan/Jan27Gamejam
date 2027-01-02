shader_type spatial;
// Old painted steel for the factory's pipes, ducts and walkways. Laid on in world space so any
// two pieces match. Paint chips to bare steel, rust creeps round the chips and runs down, dust
// lies on top and muck gathers at floor level. Uses the concrete kit's own baked mask.
// mask: R broad tone, G pores (0.5 is plain), B cracks, A water runs.
uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint : source_color = vec3(0.2, 0.27, 0.22);
uniform float metal = 0.15;
uniform float rough = 0.55;
uniform float chips = 0.5;   // how much paint is gone
uniform float rust = 0.6;
uniform float grime = 0.6;
uniform float streaks = 0.7;
uniform float shade = 1.0;
varying vec3 spot;
varying vec3 face;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(face);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec2 ux = spot.zy * vec2(1.0, -1.0);
	vec2 uy = spot.xz;
	vec2 uz = spot.xy * vec2(1.0, -1.0);
	vec4 big = texture(mask, ux * 0.13 + 0.37) * w.x + texture(mask, uy * 0.13 + 0.11) * w.y + texture(mask, uz * 0.13 + 0.71) * w.z;
	vec4 mid = texture(mask, ux * 0.55) * w.x + texture(mask, uy * 0.55) * w.y + texture(mask, uz * 0.55) * w.z;
	vec4 fine = texture(mask, ux * 1.9 + 0.5) * w.x + texture(mask, uy * 1.9 + 0.5) * w.y + texture(mask, uz * 1.9 + 0.5) * w.z;

	float side = 1.0 - smoothstep(0.35, 0.8, abs(n.y));
	float up = smoothstep(0.6, 0.95, n.y);

	vec3 color = paint * shade * mix(0.72, 1.22, big.r) * (0.8 + fine.g * 0.4);
	float r = rough + (mid.r - 0.5) * 0.25;
	float shine = metal;

	// Where the paint has gone, and the rust that creeps out round each bare patch.
	float wear = mid.r * 0.55 + big.r * 0.3 + (fine.g - 0.5) * 0.5;
	float edge = 1.0 - chips * 0.55;
	float bare = smoothstep(edge, edge + 0.025, wear);
	float halo = smoothstep(edge - 0.11, edge, wear) * (1.0 - bare);
	color = mix(color, color * 0.45 + vec3(0.07, 0.028, 0.008), halo * rust);
	vec3 steel = vec3(0.14, 0.135, 0.13) * (0.6 + fine.g * 0.8);
	vec3 scale_ = mix(vec3(0.14, 0.048, 0.016), vec3(0.3, 0.13, 0.045), fine.g) * (0.6 + mid.r * 0.7);
	float orange = smoothstep(0.35, 0.65, big.g * 0.6 + mid.r * 0.4) * rust;
	color = mix(color, mix(steel, scale_, clamp(orange * 1.5, 0.0, 1.0)), bare);
	shine = mix(shine, mix(0.75, 0.2, orange), bare);
	r = mix(r, mix(0.4, 0.85, orange), bare);

	// Big blooms of rust, here and there.
	float bloom = smoothstep(0.62, 0.8, big.r * 0.5 + big.g * 0.3 + mid.r * 0.3) * rust;
	color = mix(color, scale_, bloom * 0.8);
	shine *= 1.0 - bloom * 0.8;
	r = mix(r, 0.9, bloom);

	// Rusty water runs down the upright faces.
	float run = (texture(mask, vec2(spot.z * 0.83, -spot.y * 0.22)).a * w.x + texture(mask, vec2(spot.x * 0.83, -spot.y * 0.22)).a * w.z) * side * streaks;
	color = mix(color, vec3(0.12, 0.045, 0.014) * (0.6 + fine.g), clamp(run, 0.0, 1.0) * rust * 0.75);

	// Scratches catch the light.
	float scratch = smoothstep(0.25, 0.8, fine.b) * (1.0 - bloom);
	color = mix(color, color * 1.8 + 0.05, scratch * 0.35);

	float foot = (1.0 - smoothstep(0.0, 0.3 + mid.r * 0.4, spot.y)) * side * step(-0.05, spot.y);
	float dirt = clamp(foot * 0.9 + smoothstep(0.45, 0.85, big.r * 0.5 + mid.r * 0.5) * 0.6, 0.0, 1.0) * grime;
	color = mix(color, color * vec3(0.3, 0.26, 0.21), dirt);
	r = mix(r, 0.85, dirt * 0.6);
	float dust = up * smoothstep(0.05, 0.3, spot.y) * smoothstep(0.25, 0.75, mid.r) * grime;
	color = mix(color, vec3(0.2, 0.17, 0.125) * (0.7 + fine.g * 0.6), dust * 0.55);
	r = mix(r, 0.95, dust);
	shine *= 1.0 - dust * 0.7;

	vec2 tx = texture(relief, ux * 0.8).xy * 2.0 - 1.0;
	vec2 ty = texture(relief, uy * 0.8).xy * 2.0 - 1.0;
	vec2 tz = texture(relief, uz * 0.8).xy * 2.0 - 1.0;
	float deep = 0.12 + bare * 0.3 + bloom * 0.4;
	vec3 bent = n + (vec3(0.0, tx.y, tx.x) * w.x + vec3(ty.x, 0.0, -ty.y) * w.y + vec3(tz.x, tz.y, 0.0) * w.z) * deep;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bent), 0.0)).xyz);

	ALBEDO = color;
	METALLIC = shine;
	ROUGHNESS = clamp(r, 0.15, 1.0);
	SPECULAR = 0.5;
	AO = 1.0 - foot * 0.35;
	AO_LIGHT_AFFECT = 0.4;
}
