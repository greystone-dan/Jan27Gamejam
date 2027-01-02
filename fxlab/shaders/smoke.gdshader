shader_type spatial;
// Soft smoke and dust: a facing card cut by moving noise, fading where it meets the floor.
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture;
varying float age;
varying float rnd;
varying vec4 tint;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	age = INSTANCE_CUSTOM.x;
	float size = INSTANCE_CUSTOM.y;
	rnd = INSTANCE_CUSTOM.z;
	tint = COLOR;
	float a = rnd * 6.28 + age * (rnd - 0.5) * 2.0;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * size;
	vec3 view = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(q, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(view, 1.0);
	VERTEX = view;
}

void fragment() {
	vec2 p = UV - 0.5;
	float n = noise(p * 5.0 + rnd * 40.0 + age) * 0.65 + noise(p * 13.0 - rnd * 17.0) * 0.35;
	float body = smoothstep(0.5, 0.06, length(p) + (n - 0.5) * 0.75) * smoothstep(0.22, 0.7, n);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float soft = clamp((VERTEX.z - scene.z / scene.w) * 3.0, 0.0, 1.0);
	// Shade each card as a lumpy ball: warm from the key light above, cold on the other side.
	vec3 ball = normalize(vec3(p.x * 2.0, -p.y * 2.0, 0.55) + vec3(n - 0.5, noise(p * 9.0 + rnd * 7.0) - 0.5, 0.0) * 1.6);
	float key = pow(max(dot(ball, normalize(vec3(-0.6, 0.7, 0.35))), 0.0), 1.5);
	float back = pow(max(dot(ball, normalize(vec3(0.8, 0.1, 0.25))), 0.0), 2.0);
	float grey = dot(tint.rgb, vec3(0.333));
	ALBEDO = tint.rgb * (0.15 + rnd * 0.5) + grey * (vec3(3.2, 2.3, 1.6) * key + vec3(0.5, 0.9, 1.9) * back);
	ALPHA = body * soft * tint.a * smoothstep(1.0, 0.35, age) * smoothstep(0.0, 0.05, age);
}
