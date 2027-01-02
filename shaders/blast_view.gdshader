shader_type canvas_item;
// What a blast does to the picture as a whole: its pressure front bends everything behind it, smoke and
// sparks included, the first instant is too bright for the lens, and then the lens is stopped down for a
// moment. Our own code. scripts/blast_view.gd fills this in, and hides it when nothing is going on.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec3 eye;
uniform mat3 facing;           // right, up and back, with the lens angle worked in
uniform vec4 wave_at[4];       // place, radius now
uniform vec4 wave_how[4];      // strength left, width of the band, seed, place on screen x
uniform float wave_y[4];       // place on screen y
uniform int waves = 0;
uniform float glare = 0.0;
uniform vec3 glare_tint : source_color = vec3(1.0, 0.86, 0.66);
uniform float dip = 0.0;
uniform float split = 0.0;     // colours pulled apart, in parts of the picture

float ripple(float a, float seed) {
	return 0.72 + 0.28 * sin(a * 5.0 + seed * 9.0 + 1.7 * sin(a * 3.0 - seed * 4.0)) * sin(a * 11.0 + seed * 3.0);
}

// A real front is a sudden jump and then a longer pull back the other way.
float front(float x) {
	return smoothstep(0.1, 0.0, x) * smoothstep(-1.5, -0.9, x) * clamp(1.0 + 2.0 * min(x, 0.0), -1.0, 1.0);
}

// The very edge, where the air is squeezed hardest: a thin pale line.
float edge(float x) { return exp(-x * x * 160.0); }

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 uv = SCREEN_UV;
	vec3 ray = normalize(facing * vec3(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0, -1.0));
	vec2 push = vec2(0.0);
	float shade = 0.0;
	float mist = 0.0;
	for (int i = 0; i < waves; i++) {
		vec3 to = wave_at[i].xyz - eye;
		float r = wave_at[i].w;
		vec2 mid = vec2(wave_how[i].w, wave_y[i]);
		vec2 d = (uv - mid) * vec2(aspect, 1.0);
		vec2 way = d / max(length(d), 0.001);
		float rough = ripple(atan(way.y, way.x), wave_how[i].z);
		// The dome, where the line of sight only just grazes it.
		float near = length(cross(to, ray));
		float dome = front((near - r) / wave_how[i].y);
		// And where it runs along the floor.
		float ground = 0.0;
		float rim = edge((near - r) / wave_how[i].y) * 0.6;
		if (ray.y < -0.02) {
			vec3 hit = eye + ray * (eye.y / -ray.y);
			float x = (distance(hit, wave_at[i].xyz) - r) / (wave_how[i].y * 0.75);
			ground = front(x);
			rim += edge(x);
		}
		float f = (dome + 0.8 * ground) * rough * wave_how[i].x;
		push += way / vec2(aspect, 1.0) * f;
		shade += f;
		mist += (max(dome, 0.0) * 0.5 + max(ground, 0.0) + rim * 1.3) * rough * wave_how[i].x * wave_how[i].x;
	}
	vec2 at = uv - push * 0.021;
	vec2 apart = push * 0.006 + (uv - 0.5) * split;
	vec3 col = vec3(texture(screen_tex, at - apart).r, texture(screen_tex, at).g, texture(screen_tex, at + apart).b);
	// Squeezed air catches the light on one side and loses it on the other, so it shows on a black floor too.
	col *= 1.0 + clamp(shade * 0.65, -0.5, 1.1);
	col += glare_tint * mist * 0.045;
	float l = dot(col, vec3(0.3, 0.59, 0.11));
	col = col * (1.0 + glare * 1.6) + glare_tint * glare * (0.05 + 0.35 * l);
	// Stopped down: the dark goes darker while bright things stay.
	col = mix(col, mix(vec3(l), col, 0.75) * (0.35 + 0.65 * smoothstep(0.1, 0.9, l)), dip);
	COLOR = vec4(col, 1.0);
}
