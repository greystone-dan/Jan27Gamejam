shader_type spatial;
// One black power cable. The mesh is a plain tube; the vertex shader lays it along the points.
// pts.xyz is the line, pts.w the distance from the plug, so the printed marks travel with the cable.
const int N = 176;
uniform vec4 pts[176];
uniform vec4 side[176];
uniform float radius = 0.0444;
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
	VERTEX = p + NORMAL * radius;
	along = mix(pts[i].w, pts[i + 1].w, t);
	turn = UV.x;
}

void fragment() {
	// Moulded grooves, and worn white print: a ring every half metre with dashes between.
	float groove = 0.5 + 0.5 * cos(along * 330.0);
	float ring = fract(along * 2.0);
	float print = step(ring, 0.045) + step(0.075, ring) * step(ring, 0.095);
	float dash = step(0.3, ring) * step(ring, 0.8) * step(0.45, fract(along * 24.0)) * step(abs(abs(turn - 0.5) - 0.25), 0.035);
	float scuff = fract(sin(dot(floor(vec2(along * 260.0, turn * 70.0)), vec2(12.99, 78.23))) * 43758.5);
	float ink = clamp(print + dash, 0.0, 1.0) * step(0.28, scuff);
	ALBEDO = mix(vec3(0.016, 0.016, 0.018) * (0.75 + 0.5 * groove), vec3(0.50, 0.48, 0.43), ink * 0.8);
	ROUGHNESS = mix(0.46, 0.34, groove) + ink * 0.25;
	SPECULAR = 0.55;
}
