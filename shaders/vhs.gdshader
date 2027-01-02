shader_type canvas_item;
// Worn video tape over the whole picture. Our own code; the looks are set up in scripts/vhs.gd.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform float soft = 2.0;      // sideways smear of the picture, in pixels at 1080 lines
uniform float bleed = 6.0;     // how far colour runs past its edges
uniform float wobble = 1.0;    // lines shaking sideways
uniform float tracking = 0.5;  // the noisy band that crawls up the picture
uniform float grain = 0.05;
uniform float lines = 0.12;    // dark scan lines
uniform float bloom = 0.35;    // light spilling out of bright things
uniform float lift = 0.05;     // blacks turned milky
uniform vec3 lift_tint : source_color = vec3(0.4, 0.45, 0.6);
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation = 0.85;
uniform float vignette = 0.35;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 to_yiq(vec3 c) {
	return vec3(dot(c, vec3(0.299, 0.587, 0.114)), dot(c, vec3(0.596, -0.274, -0.322)), dot(c, vec3(0.211, -0.523, 0.312)));
}

vec3 from_yiq(vec3 c) {
	return vec3(c.x + 0.956 * c.y + 0.621 * c.z, c.x - 0.272 * c.y - 0.647 * c.z, c.x - 1.106 * c.y + 1.703 * c.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// Everything is measured on a 1080 line picture, so any window size looks the same.
	float unit = 1.0 / 1080.0 * SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y;
	float frame = floor(TIME * 30.0);
	float row = floor(uv.y * 360.0);

	float shake = (hash(vec2(row, frame)) - 0.5) * 1.6 + sin(uv.y * 9.0 + TIME * 2.3) * sin(uv.y * 23.0 - TIME * 3.7) * 1.4;
	float at = fract(0.15 - TIME * 0.07);
	float band = smoothstep(0.045, 0.0, abs(uv.y - at)) * tracking;
	// It stays off the top strip, where the hint and the bars have to be read.
	band *= smoothstep(0.15, 0.22, uv.y);
	shake += band * (hash(vec2(row * 3.0, frame)) - 0.35) * 28.0;
	// The bottom few lines tear where the tape heads switch.
	float torn = smoothstep(0.982, 1.0, uv.y) * min(wobble, 1.0);
	shake += torn * (22.0 + hash(vec2(row, frame)) * 30.0);
	uv.x += shake * wobble * unit;

	// Brightness stays fairly sharp; colour is smeared much wider and drags to the right.
	vec3 luma = vec3(0.0);
	vec2 chroma = vec2(0.0);
	for (int i = -3; i <= 3; i++) {
		float f = float(i) / 3.0;
		float w = 1.0 - abs(f) * 0.75;
		luma += texture(screen_tex, uv + vec2(f * soft * unit, 0.0)).rgb * w;
		chroma += to_yiq(texture(screen_tex, uv + vec2((f - 0.8) * bleed * unit, 0.0)).rgb).yz * w;
	}
	const float total = 4.0;
	vec3 yiq = vec3(to_yiq(luma / total).x, chroma / total * saturation);
	vec3 col = from_yiq(yiq);

	vec3 glow = textureLod(screen_tex, uv, 3.5).rgb + textureLod(screen_tex, uv, 5.5).rgb;
	col += max(glow * 0.5 - 0.04, vec3(0.0)) * bloom * 1.2;

	col = clamp(col, 0.0, 1.0) * tint;
	col = col * (0.97 - lift) + lift_tint * lift * 2.0;

	vec2 cell = floor(FRAGCOORD.xy * SCREEN_PIXEL_SIZE.y * 540.0);
	float fine = hash(cell + vec2(frame * 17.0, frame * 5.0)) - 0.5;
	col += fine * grain * (0.35 + 0.85 * dot(col, vec3(0.6)));
	vec3 blotch = vec3(hash(floor(cell / vec2(6.0, 2.0)) + frame), hash(floor(cell / vec2(6.0, 2.0)) + frame * 1.7), hash(floor(cell / vec2(6.0, 2.0)) + frame * 2.3));
	col += (blotch - 0.5) * grain * 0.4;
	col += band * (hash(vec2(floor(cell.x / 3.0), row + frame)) - 0.5) * 0.3;
	col += torn * (hash(cell + frame) - 0.5) * 0.5;

	// Dropouts: the odd short white scratch where the tape has lost its coating.
	float gone = step(0.9985 - tracking * 0.001, hash(vec2(row, frame * 3.1)));
	float from = hash(vec2(row * 7.0, frame));
	col += gone * step(from, uv.x) * step(uv.x, from + 0.06) * hash(cell) * 0.6 * min(tracking * 2.0, 1.0);

	col *= 1.0 - lines * (0.5 + 0.5 * cos(uv.y * 540.0 * TAU));
	col *= 1.0 - smoothstep(0.35, 0.85, distance(SCREEN_UV, vec2(0.5))) * vignette;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
