shader_type spatial;
// The player robot for phones and simple graphics: flat colours, no textures, no shine.
render_mode specular_disabled;
uniform vec4 colors[16] : source_color;
uniform float power = 1.0;
// A faint grey light along his outline, so he reads in the dark.
uniform float edge = 0.9;
uniform vec3 hurt : source_color = vec3(0.0);
varying flat int slot;

void vertex() {
	slot = int(UV.x * 16.0);
}

void fragment() {
	ALBEDO = slot == 6 ? vec3(0.0) : colors[slot].rgb * UV.y * (slot == 0 || slot == 3 || slot == 8 || slot == 9 ? 0.55 : 0.85);
	ROUGHNESS = 1.0;
	EMISSION = (slot == 6 ? colors[6].rgb * 1.0 * power : vec3(0.0)) + hurt
		+ edge * (vec3(0.34, 0.35, 0.35) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2) + ALBEDO * 0.3);
}
