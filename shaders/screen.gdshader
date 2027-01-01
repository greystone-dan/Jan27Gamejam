shader_type canvas_item;
// The operator's monitor: vignette, faint scanlines, and signal break-up when the robot is hit.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float hurt = 0.0;
uniform float low = 0.0;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float band = floor(uv.y * 40.0);
	float tear = step(0.72, hash(band + floor(TIME * 22.0) * 7.0)) * hurt;
	uv.x += tear * (hash(band * 3.0 + TIME) - 0.5) * 0.07;
	float split = 0.0009 + hurt * 0.012;
	vec3 col = vec3(
		texture(screen_tex, uv + vec2(split, 0.0)).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - vec2(split, 0.0)).b);
	col *= 0.955 + 0.045 * sin(SCREEN_UV.y / SCREEN_PIXEL_SIZE.y * 2.0);
	float d = distance(SCREEN_UV, vec2(0.5));
	col *= 1.0 - smoothstep(0.42, 0.85, d) * 0.75;
	float edge = smoothstep(0.25, 0.75, d);
	col = mix(col, vec3(0.75, 0.05, 0.03), edge * clamp(hurt * 0.9 + low * (0.35 + 0.15 * sin(TIME * 6.0)), 0.0, 1.0));
	COLOR = vec4(col, 1.0);
}
