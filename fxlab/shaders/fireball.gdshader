shader_type spatial;
// A blast marched through as a volume: white heat inside, rolling into black smoke.
render_mode unshaded, fog_disabled, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture;
uniform sampler3D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float age = 0.0;    // 0 to 1
uniform float seed = 0.0;
uniform float size = 2.0;   // radius of the proxy box half side

varying vec3 local;
varying flat vec3 centre;

void vertex() {
	local = VERTEX;
	centre = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 surf = centre + local;
	vec3 rd = normalize(surf - cam);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float solid = length(view.xyz / view.w);
	vec3 oc = cam - centre;
	float grow = 1.0 - pow(1.0 - clamp(age * 2.6, 0.0, 1.0), 3.0);
	float radius = size * (0.18 + 0.72 * grow + 0.1 * age);
	float b = dot(oc, rd);
	float c = dot(oc, oc) - radius * radius * 1.35;
	float h = b * b - c;
	if (h < 0.0) {
		discard;
	}
	h = sqrt(h);
	float t0 = max(-b - h, 0.0);
	float t1 = min(-b + h, solid);
	if (t1 <= t0) {
		discard;
	}
	const int STEPS = 36;
	float dt = (t1 - t0) / float(STEPS);
	float jitter = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.0058))));
	vec3 acc = vec3(0.0);
	float alpha = 0.0;
	vec3 lift = vec3(0.0, size * 0.35 * age * age, 0.0);
	for (int i = 0; i < STEPS; i++) {
		vec3 p = cam + rd * (t0 + dt * (float(i) + jitter)) - centre - lift;
		float r = length(p) / radius;
		// The billows swell out from the middle as they go.
		vec3 q = p / (size * (0.8 + age * 0.9)) + seed;
		float n = texture(noise_tex, q * 0.55 - vec3(0.0, age * 0.18, 0.0)).r;
		float n2 = texture(noise_tex, q * 1.6 + vec3(age * 0.25)).r;
		float billow = n * 0.72 + n2 * 0.28;
		float dens = smoothstep(0.0, 0.28, billow * 1.75 - r - age * age * 0.55);
		dens *= smoothstep(-0.05, 0.12, p.y + centre.y + lift.y);
		if (dens <= 0.001) {
			continue;
		}
		float soot = smoothstep(0.46, 0.62, texture(noise_tex, q * 1.05 + vec3(0.37, -age * 0.3, 0.11)).r);
		float heat = clamp((billow - 0.46) * 3.6 + (0.5 - r) * 0.8, 0.0, 1.0) * clamp(1.15 - age * 2.1, 0.0, 1.0) * (1.0 - soot * 0.85);
		vec3 fire = vec3(smoothstep(0.0, 0.35, heat), smoothstep(0.2, 0.75, heat) * 0.62, smoothstep(0.6, 1.0, heat) * 0.55) * (heat * heat * 14.0);
		// Smoke is lit by asking whether there is less of it on the way to the light.
		vec3 lq = q + vec3(-0.07, 0.09, 0.04);
		float toward = texture(noise_tex, lq * 0.55 - vec3(0.0, age * 0.18, 0.0)).r * 0.72 + texture(noise_tex, lq * 1.6 + vec3(age * 0.25)).r * 0.28;
		float rim = clamp((billow - toward) * 7.0, 0.0, 1.0);
		vec3 smoke = vec3(0.004, 0.0035, 0.0035) + vec3(0.07, 0.05, 0.035) * rim + vec3(0.3, 0.11, 0.035) * clamp(1.0 - age * 2.8, 0.0, 1.0) * n2 * n2;
		float a = clamp(dens * dt * (6.0 / size) * 2.2 * (heat > 0.05 ? 1.0 : 1.0 - smoothstep(0.15, 0.8, age) * 0.75), 0.0, 1.0);
		acc += (1.0 - alpha) * (smoke * a + fire * a);
		alpha += (1.0 - alpha) * a;
		if (alpha > 0.97) {
			break;
		}
	}
	float out_fade = smoothstep(0.85, 0.3, age);
	ALBEDO = acc * out_fade;
	ALPHA = alpha * out_fade;
}
