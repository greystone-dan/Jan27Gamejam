shader_type spatial;
// Thin broken pieces: glass shards and wood splinters. Each is thrown once by scripts/shards.gd, and the graphics
// card works out how it flies, turns, bounces once and lies still. Packed into the transform: x = its speed,
// y = (when it was thrown, how long it lasts, its length), z = (its width, chance, which way it lies).
render_mode cull_disabled, shadows_disabled, skip_vertex_transform, depth_draw_opaque;
uniform float now;
const float G = 17.0;
const float FLOOR = 0.015;
varying flat vec4 skin;      // colour, and 1 for glass

float chance(float s) { return fract(sin(s * 91.345) * 47453.545); }
mat3 turned(vec3 k, float a) {
	float c = cos(a), s = sin(a);
	vec3 t = k * (1.0 - c);
	return mat3(vec3(t.x * k.x + c, t.x * k.y + s * k.z, t.x * k.z - s * k.y),
		vec3(t.y * k.x - s * k.z, t.y * k.y + c, t.y * k.z + s * k.x),
		vec3(t.z * k.x + s * k.y, t.z * k.y - s * k.x, t.z * k.z + c));
}

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 when = MODEL_MATRIX[1].xyz;
	vec3 kind = MODEL_MATRIX[2].xyz;
	vec3 p = MODEL_MATRIX[3].xyz;
	float t = now - when.x;
	float left = when.y - t;
	skin = COLOR;
	if (t < 0.0 || left <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 100.0);
	} else {
		p.y = max(p.y, FLOOR + 0.01);
		// Falls, bounces once, and slides to a stop where it comes down again.
		float hit = (v.y + sqrt(v.y * v.y + 2.0 * G * (p.y - FLOOR))) / G;
		float up = (G * hit - v.y) * mix(0.12, 0.34, chance(kind.y));
		float rest = hit + 2.0 * up / G;
		float fly = min(t, hit), hop = clamp(t - hit, 0.0, rest - hit);
		vec3 at = p + vec3(v.x, 0.0, v.z) * (fly + hop * 0.4);
		at.y = t < hit ? p.y + v.y * fly - 0.5 * G * fly * fly : FLOOR + up * hop - 0.5 * G * hop * hop;
		// No two are cut the same: each corner is pulled in by its own chance.
		float corner = UV.x + UV.y * 2.0;
		vec2 cut = (UV - 0.5) * mix(vec2(0.25), vec2(1.0), vec2(chance(kind.y + corner + 1.0), chance(kind.y + corner + 7.0)));
		vec3 shape = vec3(cut.x * kind.x, cut.y * when.z, 0.0);
		vec3 axis = normalize(vec3(chance(kind.y + 2.0), chance(kind.y + 3.0), chance(kind.y + 4.0)) - 0.5);
		mat3 pose;
		if (t < rest) {
			pose = turned(axis, kind.z + (8.0 + 22.0 * chance(kind.y + 5.0)) * (fly + hop * 0.6));
		} else {
			// Flat on the floor, or very nearly.
			pose = turned(normalize(vec3(chance(kind.y + 6.0) - 0.5, 0.0, 1.0)), (chance(kind.y + 8.0) - 0.5) * 0.3)
				* turned(vec3(0.0, 1.0, 0.0), kind.z) * turned(vec3(1.0, 0.0, 0.0), 1.5708);
		}
		// It sinks away at the very end rather than blinking out.
		shape *= smoothstep(0.0, 0.6, left);
		mat3 view = mat3(VIEW_MATRIX);
		VERTEX = (VIEW_MATRIX * vec4(at + pose * shape, 1.0)).xyz;
		NORMAL = normalize(view * (pose * vec3(0.0, 0.0, 1.0)));
		if (NORMAL.z < 0.0) NORMAL = -NORMAL;
	}
}

void fragment() {
	float glass = skin.a;
	ALBEDO = skin.rgb;
	ROUGHNESS = mix(0.85, 0.34, glass);
	SPECULAR = mix(0.3, 0.45, glass);
	// Glass flashes as it turns, whatever lamps there are.
	vec3 n = normalize(NORMAL);
	float flash = pow(max(dot(n, normalize(vec3(-0.25, 0.45, 0.85))), 0.0), 70.0);
	// The browser lights them with only a few lamps, so there they need more of their own.
	float own = OUTPUT_IS_SRGB ? 1.0 : 0.0;
	EMISSION = vec3(0.45, 0.85, 1.0) * glass * (0.02 + 0.17 * own + (1.6 - 0.9 * own) * flash) + skin.rgb * (1.0 - glass) * 0.12 * own;
}
