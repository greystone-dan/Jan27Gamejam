shader_type spatial;
// The rope arm for phones: flat colours and the baked shadows, one texture read.
uniform vec4 colors[16] : source_color;
uniform sampler2D mask : filter_linear_mipmap;
uniform vec3 lamps = vec3(0.0);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.62, 0.22);
uniform float power = 1.0;
uniform vec3 hurt : source_color = vec3(0.0);
varying flat int slot;

void vertex() {
	slot = int(COLOR.r * 15.99);
}

void fragment() {
	vec3 m = texture(mask, UV).rgb;
	bool metal = slot == 0 || slot == 1 || slot == 3 || slot == 10;
	ALBEDO = mix(colors[slot].rgb * (metal ? 0.75 : 0.95), vec3(0.42, 0.40, 0.37), min(0.75, m.g * 1.2)) * mix(0.25, 1.0, m.r * m.b);
	METALLIC = metal ? 0.45 : 0.0;
	ROUGHNESS = slot == 3 ? 0.25 : 0.5;
	EMISSION = hurt;
	if (slot == 6) { EMISSION += colors[6].rgb * power; }
	if (slot >= 12 && slot <= 14) {
		EMISSION += lamp_color * (slot == 12 ? lamps.x : (slot == 13 ? lamps.y : lamps.z)) * 2.0 * power;
	}
}
