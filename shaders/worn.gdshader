shader_type spatial;
// Dirty, scuffed, damp metal and stone. Takes a model's own textures if it has them, and
// lays grime, rust, scratches and dust over the top so nothing looks new.
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
// Clouds, fine grain, scratches, cracks.
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float metal = 1.0;
uniform float rough = 1.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 1.0;
// Orange parts of the trim sheet light up.
uniform float lit_trim = 0.0;
uniform float grime = 0.7;
uniform float rust = 0.4;
uniform float scuffs = 0.5;
uniform float cracks = 0.0;
uniform float grain_line = 0.0;
uniform float wet = 0.0;
uniform float bumps = 0.35;
uniform float scale = 1.0;
// 0 is broad, plain shapes; 1 is every scratch and grain.
uniform float detail = 0.3;
// Things that move carry their dirt with them.
uniform bool carried = false;
varying vec3 spot;
varying vec3 face;

void vertex() {
	spot = carried ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = carried ? NORMAL : normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec4 around(float s) {
	vec3 w = pow(abs(normalize(face)), vec3(6.0));
	w /= w.x + w.y + w.z;
	return texture(wear, spot.zy * s) * w.x + texture(wear, spot.xz * s) * w.y + texture(wear, spot.xy * s) * w.z;
}

void fragment() {
	vec4 big = around(0.071 * scale);
	vec4 mid = around(0.31 * scale);
	vec4 fine = mix(vec4(0.5, 0.5, 0.0, 0.0), around(0.97 * scale), detail);
	mid = mix(vec4(0.5, 0.5, 0.0, 0.0), mid, 0.35 + 0.65 * detail);
	float soft = (1.0 - detail) * 3.5;
	vec3 base = texture(albedo_tex, UV, soft).rgb;
	vec3 orm = texture(orm_tex, UV, soft * 0.6).rgb;
	vec3 color = base * tint;
	float shine = orm.b * metal;
	float r = clamp(orm.g * rough, 0.05, 1.0);

	float dirt = smoothstep(0.35, 0.95, big.r * 0.6 + mid.r * 0.5) * grime;
	dirt = clamp(dirt + (1.0 - orm.r) * grime * 1.3, 0.0, 1.0);
	color *= 0.62 + 0.45 * mid.r + 0.25 * fine.g;
	if (grain_line > 0.0) {
		float g = texture(wear, vec2(spot.x * 1.3 + spot.z * 1.3, spot.y * 0.09) * scale).g;
		color *= mix(1.0, 0.45 + g * 0.9, grain_line);
	}
	color = mix(color, vec3(0.018, 0.016, 0.014), dirt * 0.7);
	r = mix(r, 0.88, dirt * 0.7);
	shine *= 1.0 - dirt * 0.65;

	float rusty = smoothstep(0.66, 0.84, big.r * 0.55 + mid.r * 0.25 + fine.r * 0.25) * rust;
	color = mix(color, mix(vec3(0.16, 0.05, 0.018), vec3(0.3, 0.12, 0.045), fine.g), rusty);
	r = mix(r, 0.92, rusty);
	shine *= 1.0 - rusty * 0.85;

	float scuff = max(mid.b, fine.b * 0.7) * scuffs * (1.0 - dirt * 0.5);
	color = mix(color, color * 1.9 + 0.05, scuff * 0.6);
	r = mix(r, 0.35, scuff * 0.5);

	float crack = max(mid.a, fine.a * 0.5) * cracks;
	color *= 1.0 - crack * 0.85;

	float up = clamp(normalize(face).y, 0.0, 1.0);
	float pool = smoothstep(0.55, 0.82, big.r * 0.7 + mid.r * 0.2 + fine.r * 0.1) * wet * smoothstep(0.9, 0.99, up);
	color *= 1.0 - pool * 0.35;
	r = mix(r, 0.3, pool);

	NORMAL_MAP = mix(texture(normal_tex, UV, soft * 0.45).rgb, vec3(0.5, 0.5, 1.0), pool * 0.5);
	NORMAL_MAP_DEPTH = 1.25;
	// Dents and grit, pushed straight into the normal.
	float h = (mid.r * 1.2 + fine.r * 0.35 - crack * 0.5 - fine.b * 0.06) * bumps * (1.0 - pool) * (0.25 + 0.75 * detail);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float det = dot(dx, a);
	vec3 slope = sign(det) * (dFdx(h) * a + dFdy(h) * b);
	NORMAL = normalize(abs(det) * NORMAL - slope * 0.03);

	float amber = lit_trim * smoothstep(0.12, 0.3, base.r - base.b) * step(0.3, base.r) * step(base.r * 0.3, base.g);
	ALBEDO = color;
	METALLIC = shine;
	ROUGHNESS = r;
	SPECULAR = 0.5;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.5;
	EMISSION = glow * glow_power + texture(glow_tex, UV).rgb * lit_trim * 3.0 + vec3(1.0, 0.45, 0.08) * amber * 3.0;
}
