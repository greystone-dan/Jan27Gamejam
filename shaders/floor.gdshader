shader_type spatial;
// Worn metal deck plates, drawn from math so there is no texture file.
varying vec3 world;

uniform sampler2D grime_tex : repeat_enable, filter_linear_mipmap;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = world.xz / 2.0;
	vec2 cell = fract(p);
	float edge = min(min(cell.x, 1.0 - cell.x), min(cell.y, 1.0 - cell.y));
	float seam = smoothstep(0.012, 0.03, edge);
	float grime = texture(grime_tex, world.xz * 0.045).r * 0.65 + texture(grime_tex, world.xz * 0.19).r * 0.35;
	float wet = smoothstep(0.52, 0.64, texture(grime_tex, world.xz * 0.03 + 0.37).r);
	float plate = hash(floor(p));
	vec3 base = mix(vec3(0.17, 0.19, 0.21), vec3(0.27, 0.27, 0.28), plate);
	base *= 0.6 + grime * 0.75;
	vec2 rivet = abs(cell - 0.5) - 0.4;
	float dot_ = 1.0 - smoothstep(0.018, 0.03, length(rivet));
	ALBEDO = base * mix(0.35, 1.0, seam) * (1.0 - wet * 0.25) + dot_ * 0.08;
	ROUGHNESS = mix(0.45 + grime * 0.35, 0.12, wet);
	METALLIC = 0.1;
}
