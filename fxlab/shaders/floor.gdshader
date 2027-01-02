shader_type spatial;
// Wet, poured concrete in slabs. The puddles mirror the fire.
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float n = noise(p * 1.3) * 0.6 + noise(p * 7.0) * 0.25 + noise(p * 31.0) * 0.15;
	float wet = smoothstep(0.52, 0.74, noise(p * 0.55 + 3.1) * 0.7 + noise(p * 2.7) * 0.22 + noise(p * 11.0) * 0.08);
	// Grit, pitting and hairline cracks.
	float grit = noise(p * 90.0);
	float crack = 1.0 - smoothstep(0.0, 0.012, abs(noise(p * 1.9 + noise(p * 6.0) * 0.35) - 0.5));
	vec2 g = abs(fract(p / 2.0) - 0.5) * 2.0;
	float seam = smoothstep(0.985, 0.995, max(g.x, g.y));
	vec3 col = vec3(0.05, 0.047, 0.044) * (0.55 + n * 0.9);
	col *= 1.0 - seam * 0.6;
	col *= (0.75 + grit * 0.5) * (1.0 - crack * 0.5 * smoothstep(0.4, 0.7, noise(p * 0.8)));
	col *= 1.0 - wet * 0.55;
	ALBEDO = col;
	// Uneven concrete catches the light; water lies flat.
	vec2 slope = vec2(noise((p + vec2(0.02, 0.0)) * 24.0) - noise((p - vec2(0.02, 0.0)) * 24.0), noise((p + vec2(0.0, 0.02)) * 24.0) - noise((p - vec2(0.0, 0.02)) * 24.0));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(-slope.x, 0.0, -slope.y, 0.0)).xyz * 0.6 * (1.0 - wet));
	ROUGHNESS = mix(0.72 + (n - 0.5) * 0.3, 0.06, wet);
	METALLIC = 0.0;
	SPECULAR = 0.5;
}
