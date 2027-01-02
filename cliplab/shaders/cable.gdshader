shader_type spatial;
// The one cable. The mesh is a plain tube; the vertex shader lays it along the points.
// pts.xyz is the line, pts.w the distance from the fist, so the stripes travel with the cable.
const int N = 220;
uniform vec4 pts[220];
uniform vec4 side[220];
uniform float radius = 0.0444;
// Current through the cable (volt.gd): how much, its color, and how far the pulses have run.
uniform float volt = 0.0;
uniform vec3 volt_color = vec3(0.2, 0.8, 1.0);
uniform float volt_run = 0.0;
uniform float volt_loop = 0.0;   // how far the loop itself turns to neon, 0 to 1
uniform float volt_out = 0.0;    // how long the loop is, in the same metres as `along`
varying float along;
varying float turn;

vec3 curve(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
	return b + 0.5 * t * (c - a + t * (2.0 * a - 5.0 * b + 4.0 * c - d + t * (3.0 * (b - c) + d - a)));
}

void vertex() {
	float at = UV.y * float(N - 1);
	int i = clamp(int(at), 0, N - 2);
	float t = at - float(i);
	vec3 a = pts[max(i - 1, 0)].xyz;
	vec3 b = pts[i].xyz;
	vec3 c = pts[i + 1].xyz;
	vec3 d = pts[min(i + 2, N - 1)].xyz;
	vec3 p = curve(a, b, c, d, t);
	vec3 way = normalize(mix(c - a, d - b, t) + vec3(0.0, 1e-6, 0.0));
	vec3 n = normalize(mix(side[i].xyz, side[i + 1].xyz, t));
	n = normalize(n - way * dot(n, way));
	vec3 o = cross(way, n);
	float ang = UV.x * TAU;
	NORMAL = n * cos(ang) + o * sin(ang);
	// side.w hides the jump from the hollow axle to where the cable comes off the reel.
	VERTEX = p + NORMAL * radius * (1.0 - mix(side[i].w, side[i + 1].w, t));
	along = mix(pts[i].w, pts[i + 1].w, t);
	turn = UV.x;
}

void fragment() {
	// Yellow and black caution stripes, wound round the cable and fixed to it.
	float s = fract(along * 7.0 + turn);
	float w = fwidth(along) * 7.0 + 0.01;
	float yellow = smoothstep(0.0, w, s) * smoothstep(0.5 + w, 0.5, s);
	float scuff = 0.9 + 0.1 * sin(along * 61.0 + sin(turn * 25.0) * 2.0) * sin(along * 23.0);
	ALBEDO = mix(vec3(0.014, 0.014, 0.016), vec3(0.60, 0.37, 0.012) * scuff, yellow);
	ROUGHNESS = 0.58;
	SPECULAR = 0.38;
	if (volt_loop > 0.0) {
		// In the loop the yellow stripes turn into neon tubes.
		float in_loop = smoothstep(0.0, 0.1, along) * smoothstep(volt_out, volt_out - 0.1, along) * volt_loop;
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		ALBEDO = mix(ALBEDO, ALBEDO * 0.12, clamp(in_loop, 0.0, 1.0));
		EMISSION = mix(volt_color, vec3(1.0), 0.3 * pow(facing, 5.0)) * yellow * in_loop * (0.35 + 0.7 * facing);
	}
	if (volt > 0.0) {
		// The black stripes carry it: a thin bright seam down each one, and pulses running through.
		float q = fract((along - volt_run) * 0.55);
		float pulse = pow(q, 6.0);
		float seam = exp(-pow((s - 0.75) * 9.0, 2.0));
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		EMISSION += volt_color * volt * (seam * (0.25 + 2.2 * pulse) + rim * (0.12 + 0.8 * pulse));
	}
}
