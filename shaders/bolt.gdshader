shader_type spatial;
// A bolt of electricity: a hair of white with a faint coloured glow either side, flickering as it dies.
// Built in scripts/fx.gd as a strip along the bolt; here it is turned to face the camera. Our own code.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint = vec3(0.45, 0.62, 1.0);
uniform float left = 1.0;    // 1 when it strikes, 0 when it is gone
uniform float seed = 0.0;
varying float across;
varying float strength;
varying float halo;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 way = normalize(NORMAL);
	float far = distance(CAMERA_POSITION_WORLD, at);
	vec3 side = normalize(cross(way, CAMERA_POSITION_WORLD - at) + vec3(1e-5));
	float pixel = 2.0 * far / max(abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y, 1.0);
	float thin = UV.y;
	float core = max(thin, pixel * 0.9);
	across = UV.x * 7.0;
	strength = clamp(thin / core, 0.25, 1.0);
	halo = COLOR.a;
	at += side * UV.x * core * 7.0;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at, 1.0));
}

void fragment() {
	float beat = fract(sin(floor(TIME * 50.0) * 12.9898 + seed * 78.233) * 43758.5453);
	float on = clamp(left * 2.2, 0.0, 1.0) * (0.45 + 0.75 * beat);
	float d = abs(across);
	float core = smoothstep(1.25, 0.25, d);
	float glow = exp(-d * 0.75) * smoothstep(7.0, 4.0, d);
	ALBEDO = (mix(tint, vec3(1.0), 0.75) * core * 2.2 * strength + tint * glow * 0.3 * halo) * on;
	ALPHA = 1.0;
}
