shader_type spatial;
// The rope arm. COLOR.r picks the metal, mask holds baked detail: R soft shadow, G worn edges, B hollows.
uniform vec4 colors[16] : source_color;
uniform vec2 metal_rough[16];
uniform sampler2D mask : filter_linear_mipmap_anisotropic;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform vec3 lamps = vec3(0.0);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.62, 0.22);
uniform float rust = 0.45;
uniform float power = 1.0;
uniform vec3 hurt : source_color = vec3(0.0);
varying flat int slot;

void vertex() {
	slot = int(COLOR.r * 15.99);
}

void fragment() {
	vec3 m = texture(mask, UV).rgb;
	float big = texture(wear, UV * 5.0).r;
	float fine = texture(wear, UV * 23.0).r;
	float streak = texture(wear, UV * vec2(9.0, 60.0)).r;
	bool painted = slot == 4 || slot == 8 || slot == 9 || slot == 10;
	bool rubber = slot == 2 || slot == 7 || slot == 11;
	float clean = slot == 3 ? 0.2 : 1.0;
	// Edges rub down to bright steel, unevenly.
	float edge = smoothstep(0.18, 0.6, m.g * (0.55 + 0.9 * fine)) * (rubber ? 0.25 : 1.0);
	float chip = painted ? max(edge, smoothstep(0.64, 0.69, big * 0.5 + fine * 0.5)) : edge * 0.7;
	// Grime settles in the hollows.
	float dirt = clamp((1.0 - m.b) * 1.1 + smoothstep(0.5, 0.8, big) * 0.35, 0.0, 1.0) * clean;
	float rusty = smoothstep(0.55, 0.72, big * 0.55 + fine * 0.3 + (1.0 - m.b) * 0.35) * rust * clean * (rubber ? 0.1 : 1.0) * (1.0 - chip);
	vec3 color = colors[slot].rgb * (0.78 + 0.4 * fine);
	// The forearm's covers are painted like the body's plates: pale, with sharp dark flecks.
	bool pale = slot == 4 || slot == 8 || slot == 9;
	float ink = 0.0;
	if (pale) {
		color = colors[12].rgb * (slot == 4 ? 0.85 : 1.0) * (0.84 + 0.3 * big);
		ink = smoothstep(0.0, 0.03, big * 0.5 + fine * 0.5 - 0.66 + m.g * 0.12);
		chip = 0.0;
		rusty *= 0.1;
		dirt *= 0.15;
	}
	color = mix(color, rubber ? vec3(0.07) : vec3(0.40, 0.385, 0.36), chip);
	color *= 1.0 + smoothstep(0.62, 0.7, streak) * 0.35 * clean;
	color = mix(color, vec3(0.022, 0.019, 0.015), dirt * 0.75);
	color = mix(color, mix(vec3(0.13, 0.045, 0.018), vec3(0.27, 0.115, 0.045), fine), rusty);
	color = mix(color, vec3(0.016, 0.015, 0.014), ink * 0.9);
	ALBEDO = color * mix(0.45, 1.0, m.r);
	AO = m.r;
	AO_LIGHT_AFFECT = 0.35;
	METALLIC = mix(metal_rough[slot].x, rubber ? 0.0 : 0.92, chip) * (1.0 - dirt * 0.5) * (1.0 - rusty * 0.8);
	ROUGHNESS = clamp(mix(mix(metal_rough[slot].y + (fine - 0.5) * 0.3, 0.36, chip * (rubber ? 0.0 : 1.0)), 0.88, max(dirt * 0.7, rusty)), 0.08, 1.0);
	if (pale) {
		METALLIC = 0.0;
		ROUGHNESS = 0.82;
	}
	EMISSION = hurt;
	if (slot == 6) { EMISSION += colors[6].rgb * 1.2 * power; }
	if (slot >= 12 && slot <= 14) {
		float on = slot == 12 ? lamps.x : (slot == 13 ? lamps.y : lamps.z);
		ALBEDO = lamp_color * 0.12;
		EMISSION += lamp_color * on * 2.6 * power;
	}
}
