shader_type spatial;
// The stand-in for worn.gdshader when simple graphics is on: one flat colour, or the model's own texture.
render_mode specular_disabled;
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 1.0;
uniform float lit_trim = 0.0;

void fragment() {
	vec3 base = textureLod(albedo_tex, UV, 4.5).rgb;
	ALBEDO = base * tint * 0.8 + 0.02;
	ROUGHNESS = 1.0;
	float amber = lit_trim * smoothstep(0.12, 0.3, base.r - base.b) * step(0.3, base.r);
	EMISSION = glow * glow_power + vec3(1.0, 0.45, 0.08) * amber * 1.2;
}
