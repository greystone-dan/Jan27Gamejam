shader_type spatial;
// Old factory paint on steel: chipped to primer and rust, streaked, grimy at the foot, dusty on
// top. Chamfered edges wear first. With "stripes" on it is hazard banding, worn the same way.
// Parameter names match worn.gdshader, so the plain and bare shaders can stand in for it.
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable; // clouds, grain, scratches, cracks
uniform vec3 tint : source_color = vec3(0.3);
uniform float metal = 0.2;
uniform float rough = 0.6;
uniform float detail = 0.3;
uniform float chips = 0.5;
uniform float grime = 0.7;
uniform float rust = 0.5;
uniform float scuff = 1.0;   // scratches and settled dust
uniform float stripes = 0.0; // 1 for yellow and black banding
varying vec3 spot;
varying vec3 face;
varying vec3 own_face;
varying vec3 own_spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	own_face = NORMAL;
	own_spot = VERTEX;
}

vec4 around(float s, vec3 w) {
	return texture(wear, spot.zy * s) * w.x + texture(wear, spot.xz * s) * w.y + texture(wear, spot.xy * s) * w.z;
}

void fragment() {
	vec3 n = normalize(face);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec4 big = around(0.13, w);
	vec4 mid = around(0.8, w);
	vec4 fine = around(2.7, w);
	// A face that points along none of the model's own axes is a bevel: that is where paint goes first.
	vec3 o = abs(normalize(own_face));
	float edge = smoothstep(0.04, 0.25, 1.0 - max(o.x, max(o.y, o.z)));
	float side = 1.0 - smoothstep(0.35, 0.7, abs(n.y));
	float up = smoothstep(0.7, 0.95, n.y);
	float foot = (1.0 - smoothstep(0.02, 0.4 + big.r * 0.4, spot.y)) * step(-0.1, spot.y);

	vec3 color = tint;
	if (stripes > 0.5) {
		float band = step(0.5, fract((own_spot.x + own_spot.y + own_spot.z) * 2.6));
		color = mix(vec3(0.02, 0.018, 0.015), tint, band);
	}
	// Sun and damp have taken the paint unevenly.
	color *= mix(0.72, 1.22, big.r) * mix(0.88, 1.1, mid.r);
	color = mix(color, vec3(dot(color, vec3(0.3, 0.6, 0.1))), smoothstep(0.4, 0.75, big.r) * 0.35);
	float r = rough + (mid.g - 0.5) * 0.2;
	float m = metal;

	float need = 0.96 - chips * 0.24 - edge * 0.38 - foot * 0.16;
	float peel = mid.r * 0.52 + fine.r * 0.48;
	float bare = smoothstep(need, need + 0.025, peel);
	float rim = smoothstep(need - 0.05, need - 0.01, peel) * (1.0 - bare);
	color = mix(color, color * 0.45, rim);
	vec3 under = mix(vec3(0.075, 0.03, 0.014), vec3(0.23, 0.1, 0.035), fine.g);
	under = mix(under, vec3(0.2, 0.19, 0.175), edge * 0.7);
	color = mix(color, under, bare);
	r = mix(r, 0.75 - edge * 0.35, bare);
	m = mix(m, 0.25 + edge * 0.55, bare);

	float scratch = max(mid.b, fine.b * 0.7) * (0.35 + 0.65 * detail);
	color = mix(color, color * 1.8 + 0.035, scratch * 0.55 * scuff);

	// Rust runs down the upright faces.
	vec2 streak_uv = vec2((abs(n.x) > abs(n.z) ? spot.z : spot.x) * 1.7, spot.y * 0.16);
	float streak = smoothstep(0.6, 0.85, texture(wear, streak_uv).r) * smoothstep(0.35, 0.65, mid.r) * side * rust;
	color = mix(color, vec3(0.11, 0.05, 0.02), streak * 0.6);
	r = mix(r, 0.85, streak);

	float dirt = clamp(foot * 0.85 + smoothstep(0.55, 0.85, big.r * 0.5 + mid.r * 0.5) * 0.6, 0.0, 1.0) * grime;
	color = mix(color, vec3(0.028, 0.022, 0.016), dirt * 0.75);
	r = mix(r, 0.9, dirt * 0.7);
	m *= 1.0 - dirt * 0.6;
	float dust = up * (0.3 + big.r * 0.7) * smoothstep(0.1, 0.4, spot.y);
	color = mix(color, color * 0.8 + vec3(0.085, 0.075, 0.055), dust * 0.45 * scuff);
	r = mix(r, 0.9, dust * 0.5);

	// Dents and the lip of the peeled paint.
	float h = mid.r * 0.8 * detail - bare * 0.35 - mid.a * 0.15;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 a = cross(dy, NORMAL);
	vec3 b = cross(NORMAL, dx);
	float det = dot(dx, a);
	NORMAL = normalize(abs(det) * NORMAL - sign(det) * (dFdx(h) * a + dFdy(h) * b) * 0.012);

	ALBEDO = color;
	METALLIC = m;
	ROUGHNESS = clamp(r, 0.2, 1.0);
	SPECULAR = 0.5;
}
