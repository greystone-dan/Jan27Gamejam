shader_type spatial;
// The inside of a furnace mouth: crawling heat, hottest low down.
render_mode unshaded;
uniform float heat = 1.0;
// A pool seen from above, and not a mouth seen from the front.
uniform bool flat_pool = false;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (flat_pool ? at.xz : at.xy) * 3.2;
	float n = noise(p + vec2(0.0, -TIME * 1.4)) * 0.6 + noise(p * 2.6 + vec2(TIME * 0.3, -TIME * 2.6)) * 0.4;
	float low = flat_pool ? 0.75 : clamp(0.75 - at.y * 0.9, 0.0, 1.0);
	float h = clamp(n * 0.9 + low * 0.7 - 0.35, 0.0, 1.0) * heat;
	ALBEDO = mix(vec3(0.09, 0.008, 0.0), vec3(1.3, 0.28, 0.02), smoothstep(0.15, 0.65, h)) + vec3(1.2, 0.8, 0.25) * smoothstep(0.65, 1.0, h);
}
