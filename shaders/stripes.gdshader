shader_type spatial;
// Chipped yellow and black warning paint, laid on in world space so any two pieces match.
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float every = 0.34;
varying vec3 spot;
varying vec3 face;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	float along = (face.x > face.z ? spot.z : spot.x) + spot.y + (face.y > 0.7 ? spot.z : 0.0);
	float band = step(0.5, fract(along / every));
	vec2 p = face.y > 0.7 ? spot.xz : vec2(face.x > face.z ? spot.z : spot.x, spot.y);
	vec4 w = texture(wear, p * 0.31);
	vec4 f = texture(wear, p * 1.1);
	vec3 paint = mix(vec3(0.018), vec3(0.46, 0.29, 0.035), band) * (0.55 + f.g * 0.65);
	// Worn through to rusty metal where things have knocked it.
	float chip = smoothstep(0.58, 0.72, w.r * 0.5 + f.r * 0.5);
	ALBEDO = mix(paint, vec3(0.09, 0.05, 0.028), chip);
	ROUGHNESS = mix(0.6, 0.85, chip);
	METALLIC = chip * 0.5;
}
