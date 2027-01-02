shader_type spatial;
// For phones: one flat colour per shape, lit at the corners only.
render_mode specular_disabled, vertex_lighting;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 1.0;

void fragment() {
	ALBEDO = tint * COLOR.rgb * 1.1 + 0.03;
	EMISSION = glow * glow_power;
}
