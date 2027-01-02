shader_type spatial;
// The coil's field: a curved pane that bends what is behind it, with lightning crawling over it and
// ripples where shots have gone in.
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
	// It only covers what is in front of him, and its edge is torn.
	float t = TIME;
	float tear = noise(p * 4.0 + vec3(0.0, t * 2.0, t)) * 0.22;
	float cap = smoothstep(0.12, 0.5, -p.z - tear + 0.1) * smoothstep(-0.95, -0.6, p.y);
	float rim = smoothstep(0.5, 0.16, -p.z - tear + 0.1) * cap * 4.0;
	// Lightning: thin lines where two drifting noises are level.
	float n = noise(p * 5.0 + vec3(t * 1.3, -t * 2.1, t * 0.7)) * 0.65 + noise(p * 11.0 - vec3(t * 2.7, t, 0.0)) * 0.35;
	float line = pow(clamp(1.0 - abs(n - 0.5) * 17.0, 0.0, 1.0), 3.0);
	float n2 = noise(p * 8.0 - vec3(t * 3.3, 0.0, t * 2.0));
	line += pow(clamp(1.0 - abs(n2 - 0.5) * 24.0, 0.0, 1.0), 4.0) * 0.6;
	// Most of it is dark at any moment: the current runs in patches.
	line *= smoothstep(0.42, 0.72, noise(p * 2.3 + vec3(t * 1.7, t, -t * 2.3))) * 1.6;
	float ripple = 0.0;
	float burn = 0.0;
	for (int i = 0; i < 6; i++) {
		float age = hits[i].w;
		if (age < 0.7) {
			float d = acos(clamp(dot(p, normalize(hits[i].xyz + vec3(1e-5))), -1.0, 1.0));
			float k = 1.0 - age / 0.7;
			ripple += exp(-pow((d - age * 2.6) * 9.0, 2.0)) * k;
			burn += exp(-d * d * 26.0) * max(0.0, 1.0 - age * 5.0) + exp(-d * d * 5.0) * line * k * 2.0;
		}
	}
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float a = cap * power;
	vec2 bend = NORMAL.xy * (0.012 * edge + 0.03 * ripple + 0.006 * line) * a;
	vec3 behind = vec3(texture(screen_tex, SCREEN_UV - bend * 1.25).r, texture(screen_tex, SCREEN_UV - bend).g, texture(screen_tex, SCREEN_UV - bend * 0.8).b);
	// It sputters as it runs out.
	float weak = mix(0.35 + 0.65 * step(0.45, hash(vec3(floor(t * 24.0)))), 1.0, smoothstep(0.15, 0.5, charge));
	float glow = line * 0.7 + edge * 0.1 + rim * 0.06 * (0.4 + line) + ripple * (0.25 + line * 1.5) + burn * 2.6 + sharp * (0.06 + edge * 0.35 + line * 1.2) + 0.006;
	vec3 color = mix(tint, vec3(1.0), clamp(line * 0.35 + burn * 0.5 + sharp * 0.3, 0.0, 0.85));
	// Fades where it cuts into the floor or a wall.
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float gap = -v.z / v.w + VERTEX.z;
	float there = a * smoothstep(0.0, 0.25, gap);
	// It only hides what it bends, so smoke still shows through the calm middle.
	float lens = clamp(edge * 0.7 + ripple * 0.9, 0.0, 0.85) * there;
	ALBEDO = behind * lens + color * glow * weak * 1.5 * there;
	ALPHA = lens;
}
