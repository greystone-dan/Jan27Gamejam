shader_type spatial;
// Low drifting mist. It is lit, so lamps and muzzle flashes show up in it.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float density = 0.25;
uniform float drift = 1.0;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 uv = world.xz * 0.04;
	float a = texture(noise_tex, uv + vec2(TIME * 0.011, TIME * 0.004) * drift).r;
	float b = texture(noise_tex, uv * 2.3 - vec2(TIME * 0.007, TIME * 0.013) * drift).r;
	ALBEDO = vec3(0.55, 0.65, 0.8);
	ROUGHNESS = 1.0;
	ALPHA = smoothstep(0.32, 0.85, a * 0.65 + b * 0.35) * density;
}
