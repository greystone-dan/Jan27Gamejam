shader_type sky;
// What bare metal reflects: a dark hall with a cold glow on one side, a red one on the other,
// and a few strip lights. Never seen directly.
void sky() {
	vec3 d = EYEDIR;
	vec3 c = vec3(0.012, 0.018, 0.02);
	c += vec3(0.05, 0.24, 0.26) * pow(max(dot(d, normalize(vec3(0.0, 0.5, -1.0))), 0.0), 4.0);
	c += vec3(0.22, 0.03, 0.01) * pow(max(dot(d, normalize(vec3(-1.0, 0.25, 0.2))), 0.0), 5.0);
	float strip = smoothstep(0.04, 0.02, abs(d.x + 0.25)) + smoothstep(0.03, 0.015, abs(d.x - 0.4));
	c += vec3(0.5, 0.6, 0.6) * strip * smoothstep(0.55, 0.8, d.y);
	COLOR = c;
}
