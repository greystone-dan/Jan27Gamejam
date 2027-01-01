shader_type canvas_item;
// The operator's monitor: vignette and signal break-up when the robot is hit.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float hurt = 0.0;
uniform float low = 0.0;
uniform float edges = 0.9;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float band = floor(uv.y * 40.0);
	float tear = step(0.88, hash(band + floor(TIME * 22.0) * 7.0)) * hurt * hurt;
	uv.x += tear * (hash(band * 3.0 + TIME) - 0.5) * 0.025;
	float split = hurt * 0.004;
	vec3 col = vec3(
		texture(screen_tex, uv + vec2(split, 0.0)).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - vec2(split, 0.0)).b);
	float d = distance(SCREEN_UV, vec2(0.5));
	col *= 1.0 - smoothstep(0.3, 0.82, d) * edges;
	float edge = smoothstep(0.25, 0.75, d);
	col = mix(col, vec3(0.75, 0.05, 0.03), edge * clamp(hurt * 0.55 + low * (0.35 + 0.15 * sin(TIME * 6.0)), 0.0, 1.0));
	COLOR = vec4(col, 1.0);
}
