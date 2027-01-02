shader_type spatial;
// Sparks for machines without the simulated air. Each is set going once and the graphics card works out the rest
// of its flight, so a thousand of them cost the processor nothing. fx.gd packs how it set off into the transform:
// x = its speed, y = (when it started, how long it lasts, its size), z = (its weight, how the air slows it, chance).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
uniform float now;
uniform float big = 1.0;
const float FLOOR = 0.05;
varying vec3 glow;
varying vec2 at;

// Falling through air that slows it: where it is after t seconds, and how fast.
vec3 place(vec3 p, vec3 v, float g, float d, float t) {
	float k = (1.0 - exp(-d * t)) / d;
	return p + v * k + vec3(0.0, -g / d * (t - k), 0.0);
}
vec3 speed(vec3 v, float g, float d, float t) {
	float k = exp(-d * t);
	return v * k - vec3(0.0, g / d * (1.0 - k), 0.0);
}

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 when = MODEL_MATRIX[1].xyz;
	float g = MODEL_MATRIX[2].x, d = max(MODEL_MATRIX[2].y, 0.05);
	vec3 p = MODEL_MATRIX[3].xyz;
	float t = now - when.x;
	float left = 1.0 - t / max(when.y, 0.001);
	at = UV;
	if (t < 0.0 || left <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 100.0);
		glow = vec3(0.0);
	} else {
		// When it meets the floor: a few steps of closing in on it.
		p.y = max(p.y, FLOOR + 0.01);
		float hit = v.y > -g / d ? 2.0 * (v.y + sqrt(v.y * v.y + 2.0 * g * p.y)) / g + 0.1 : 0.0;
		for (int i = 0; i < 7; i++) hit -= (place(p, v, g, d, hit).y - FLOOR) / min(speed(v, g, d, hit).y, -0.05);
		hit = max(hit, 0.0);
		if (t > hit) {
			p = place(p, v, g, d, hit);
			v = speed(v, g, d, hit) * vec3(0.65, -0.35, 0.65);
			t -= hit;
		}
		p = place(p, v, g, d, t);
		v = speed(v, g, d, t);
		if (p.y < FLOOR) { p.y = FLOOR; v.y = 0.0; }
		// A hair-thin line as long as it travels in a blink, so slow ones are only dots.
		vec3 c = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		vec3 w = mat3(VIEW_MATRIX) * v;
		float fast = length(w);
		vec2 way = length(w.xy) > 0.02 ? normalize(w.xy) : vec2(1.0, 0.0);
		float thin = 0.013 * when.z * big;
		// Never thinner than a dot on the screen; it gets fainter instead.
		float dot_ = -c.z * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) * 1.3;
		float faint = sqrt(min(1.0, thin / dot_));
		thin = max(thin, dot_);
		float long_ = max(thin, length(w.xy) * 0.03 * when.z * big);
		VERTEX = c + vec3(way * (UV.y - 1.0) * long_ + vec2(-way.y, way.x) * (UV.x - 0.5) * thin, 0.0);
		// White hot, then its own colour, then dull red.
		vec3 own = COLOR.rgb;
		vec3 hue = mix(own, vec3(1.0, 0.95, 0.85), clamp((left - 0.65) / 0.35, 0.0, 1.0) * 0.8);
		hue = mix(hue, own * vec3(1.0, 0.25, 0.2), clamp(1.0 - left * 2.0, 0.0, 1.0));
		glow = hue * 6.0 * min(1.0, left * 1.6) * faint;
	}
}

void fragment() {
	// The head of the line is brightest and it thins out behind.
	float k = clamp(at.y, 0.0, 1.0);
	ALBEDO = glow * (0.25 + 0.75 * k * k);
	ALPHA = 1.0;
}
