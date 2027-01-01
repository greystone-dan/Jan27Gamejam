// Wet dark flesh, shared by bodies and limbs.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D bumps : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 deep : source_color = vec3(0.045, 0.007, 0.011);
uniform vec3 raw : source_color = vec3(0.25, 0.055, 0.048);
// seed, hit flash, tension glow, unused
instance uniform vec4 look = vec4(0.0);
varying vec2 skin;

void fragment() {
	float n = texture(grain, skin).r;
	float fine = texture(grain, skin * 3.1 + 0.37).r;
	// Veins: thin ridges where the noise crosses its middle.
	float vein = 1.0 - smoothstep(0.0, 0.05, abs(n - 0.5));
	vec3 c = mix(deep, raw, smoothstep(0.25, 0.8, n * 0.7 + fine * 0.3));
	c = mix(c, vec3(0.13, 0.01, 0.05), vein * 0.45);
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = c;
	ROUGHNESS = mix(0.24, 0.6, fine);
	SPECULAR = 0.45;
	NORMAL_MAP = texture(bumps, skin * 1.5).rgb;
	NORMAL_MAP_DEPTH = 0.5;
	// Light shines a little way through it.
	BACKLIGHT = vec3(0.12, 0.01, 0.008);
	// A little light bleeding through at the edges keeps it readable in the dark.
	EMISSION = vec3(0.5, 0.03, 0.03) * rim * 0.12 + vec3(1.0, 0.16, 0.06) * look.z * (0.25 + vein) + (c * 2.5 + vec3(0.35, 0.05, 0.03)) * look.y * 0.45;
}
