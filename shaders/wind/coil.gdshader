shader_type spatial;
// The coil's field is a magnet's: filings of light stream out from its middle along the lines of force, part
// round every shot that goes in, and the curved air bends what is behind it. Our own code.
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 tint : source_color = vec3(0.2, 0.7, 1.0);
uniform float power = 0.0;
uniform float charge = 1.0;
uniform float sharp = 0.0;       // 1 as it snaps on: shots go straight back
uniform vec4 hits[6];            // where in the field, and how long ago
varying vec3 at;

float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float r = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 o = vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2));
		vec3 w = mix(1.0 - f, f, o);
		r += hash(i + o) * w.x * w.y * w.z;
	}
	return r;
}

void vertex() {
	at = normalize(VERTEX);
}

void fragment() {
	vec3 p = normalize(at);
	float t = TIME;
	// It only covers what is in front of him, and its edge is torn.
	float drift = noise(p * 3.5 + vec3(0.0, t * 1.6, t));
	float cap = smoothstep(0.12, 0.5, -p.z - drift * 0.22 + 0.1) * smoothstep(-0.95, -0.6, p.y);
	float ripple = 0.0;
	float burn = 0.0;
	float stir = 0.0;
	vec3 q = p + vec3(drift - 0.5, noise(p.yzx * 3.5 - vec3(t, 0.0, t * 1.3)) - 0.5, 0.0) * 0.16;
	for (int i = 0; i < 6; i++) {
		float age = hits[i].w;
		if (age < 0.7) {
			vec3 h = normalize(hits[i].xyz + vec3(1e-5));
			float d = acos(clamp(dot(p, h), -1.0, 1.0));
			float k = 1.0 - age / 0.7;
			float ring = (d - age * 2.6) * 9.0;
			ripple += exp(-ring * ring) * k;
			burn += exp(-d * d * 90.0) * max(0.0, 1.0 - age * 6.0);
			stir += exp(-d * d * 5.0) * k * k;
			q += (p - h) / max(d, 0.1) * exp(-d * d * 8.0) * 0.4 * k * k;
		}
	}
	q = normalize(q);
	// r is how far out from the middle, a goes round it. Each line carries short comets running outward.
	float r = acos(clamp(-q.z, -1.0, 1.0));
	float round_ = max(sin(r), 0.04);
	float pixel = length(fwidth(p));
	float filings = 0.0;
	for (int j = 0; j < 3; j++) {
		float many = j == 0 ? 30.0 : (j == 1 ? 58.0 : 96.0);
		float a = (atan(q.y, q.x) / TAU + 0.5) * many;
		float id = mod(floor(a), many);
		float h = hash(vec3(id, float(j) * 7.0, 3.0));
		float h2 = hash(vec3(id, float(j) * 7.0, 11.0));
		float off = abs(fract(a) - 0.3 - 0.4 * h) * TAU / many * round_;
		float wide = max(j == 0 ? 0.008 : 0.0045, pixel * 0.65);
		float run = fract(r * (1.1 + h2 * 1.3) - t * (0.7 + h * 1.1) + h * 17.0);
		float comet = smoothstep(0.35 + 0.4 * h2, 0.97, run) * smoothstep(1.0, 0.985, run);
		filings += smoothstep(wide, wide * 0.25, off) * comet * (j == 0 ? 1.0 : 0.6);
	}
	filings *= smoothstep(0.1, 0.35, r);
	// As it snaps on, a ring of it races out from the middle.
	float race = (r - (1.0 - sharp) * 2.2) * 5.0;
	float sweep = exp(-race * race) * smoothstep(0.0, 0.1, sharp);
	float edge = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	float a = cap * power;
	vec2 bend = NORMAL.xy * (0.028 * edge + 0.035 * ripple + 0.02 * sweep) * a;
	vec3 behind = vec3(texture(screen_tex, SCREEN_UV - bend * 1.3).r, texture(screen_tex, SCREEN_UV - bend).g, texture(screen_tex, SCREEN_UV - bend * 0.75).b);
	// It sputters as it runs out.
	float weak = mix(0.35 + 0.65 * step(0.45, hash(vec3(floor(t * 24.0)))), 1.0, smoothstep(0.15, 0.5, charge));
	float glow = filings * (0.75 + 2.2 * stir + 2.5 * sweep) + edge * 0.05 + ripple * 0.14 + sweep * 0.12 + burn * 1.1 + 0.004;
	vec3 color = mix(tint, vec3(1.0), clamp(filings * 0.45 + burn * 0.6, 0.0, 0.85));
	// Fades where it cuts into the floor or a wall.
	float z = texture(depth_tex, SCREEN_UV).r;
	// The browser's renderer counts depth from -1 to 1.
	if (OUTPUT_IS_SRGB) z = z * 2.0 - 1.0;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float gap = -v.z / v.w + VERTEX.z;
	float there = a * smoothstep(0.0, 0.25, gap);
	// It only hides what it bends, so smoke still shows through the calm middle.
	float lens = clamp(edge * 0.9 + ripple * 0.9 + sweep * 0.6, 0.0, 0.9) * there;
	vec3 light = behind * lens + color * glow * weak * 1.25 * there;
	// A single bad pixel at its rim would bloom into a white ball the size of his head.
	float sum = light.r + light.g + light.b + lens;
	if (!(sum >= 0.0 && sum < 200.0)) discard;
	ALBEDO = light;
	ALPHA = lens;
}
