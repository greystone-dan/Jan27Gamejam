shader_type spatial;
// Smoke for machines that cannot simulate it: soft cards that face the camera, each torn up by noise, shaded
// as a lump lit from above, and eaten away from its edges as it ages. All of them are one draw. Our own code.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise : repeat_enable, filter_linear;
varying flat vec4 how;      // age 0 to 1, seed, heat, turn
varying flat float curl;    // how far its middle has been wrung round by something passing

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 mid = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	// Drawn a little nearer the camera and as much smaller, so it is not cut off where it meets the floor.
	float far = length(mid);
	float near = min(size * 0.5, far * 0.5);
	mid *= 1.0 - near / far;
	POSITION = PROJECTION_MATRIX * vec4(mid + vec3(VERTEX.xy * size * (1.0 - near / far), 0.0), 1.0);
	how = INSTANCE_CUSTOM;
	curl = MODEL_MATRIX[1].x;
}

float lumps(vec2 p, float drift) {
	return texture(noise, p * 0.2 + how.y).r * 0.72 + texture(noise, p * 0.55 + how.y * 3.7 + drift).r * 0.28;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float turn = how.w + curl * exp(-dot(p, p) * 2.2);
	float s = sin(turn), c = cos(turn);
	vec2 q = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	// Up the screen, in the card's own turned frame: that is where the light comes from.
	vec2 up = vec2(s, -c);
	float n = lumps(q, how.x * 0.25);
	float lit = n - lumps(q + up * 0.16, how.x * 0.25);
	float r2 = dot(p, p);
	float body = 1.0 - r2 + (n - 0.5) * 2.0 - how.x * 0.6;
	float thick = smoothstep(0.0, 1.15, body) * smoothstep(1.0, 0.45, r2);
	float shade = clamp(0.72 + lit * 3.2 - p.y * 0.28, 0.3, 1.7);
	// What still burns shows in the cracks between the lumps, and only for a moment.
	float hot = how.z * smoothstep(0.62, 0.3, n + how.x * 2.2);
	vec3 fire = vec3(2.6, 0.75, 0.14) * hot;
	// Soot thins to a grey haze.
	ALBEDO = mix(COLOR.rgb, max(COLOR.rgb, vec3(0.27, 0.27, 0.28)), smoothstep(0.05, 0.6, how.x)) * shade + fire;
	ALPHA = clamp(thick * COLOR.a * smoothstep(1.0, 0.3, how.x) * smoothstep(0.0, 0.03, how.x + 0.01), 0.0, 1.0);
}
