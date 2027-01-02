shader_type spatial;
// The enemy robots for phones and simple graphics: flat colours and the baked soft shadow.
render_mode specular_disabled;
uniform vec4 colors[16] : source_color;
uniform float edge = 1.0;
uniform vec3 rim : source_color = vec3(0.72, 0.34, 0.27);

void fragment() {
	int slot = int(UV.x * 16.0);
	ALBEDO = colors[slot].rgb * mix(0.35, 1.0, COLOR.r) * (slot == 0 || slot == 3 ? 0.75 : 1.15);
	ROUGHNESS = 1.0;
	EMISSION = edge * (rim * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0) + ALBEDO * 0.35);
}
