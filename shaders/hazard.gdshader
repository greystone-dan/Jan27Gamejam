shader_type spatial;
// Yellow and black floor tape, mostly worn away.
render_mode depth_draw_never;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
varying vec3 spot;
void vertex() { spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float band = smoothstep(0.46, 0.5, abs(fract((spot.x + spot.z) * 1.6) - 0.5) * 2.0);
	vec4 w = texture(wear, spot.xz * 0.23);
	vec4 f = texture(wear, spot.xz * 0.9);
	ALBEDO = mix(vec3(0.015), vec3(0.42, 0.24, 0.03), band) * (0.5 + f.g * 0.6);
	ROUGHNESS = 0.75;
	ALPHA = smoothstep(0.25, 0.6, w.r * 0.6 + f.r * 0.4) * (1.0 - f.b) * 0.9;
}
