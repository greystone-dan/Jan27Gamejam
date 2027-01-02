shader_type spatial;
// One spark: a hair of hot metal as long as it travels in a blink. Smoke in front of it dims it.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D picture : filter_linear, repeat_disable;
uniform sampler2D picture_depth : filter_linear, repeat_disable;
uniform float bright = 1.0;
uniform float thin = 1.0;
varying vec3 tint;
varying float hot;
varying float across;
varying float along;
varying float away;

void vertex() {
	float speed = length(INSTANCE_CUSTOM.xyz);
	hot = INSTANCE_CUSTOM.w;
	tint = COLOR.rgb;
	if (length(MODEL_MATRIX[1]) < 0.5) {
		POSITION = vec4(0.0, 0.0, -2.0, 1.0);
	} else {
		vec3 at = MODEL_MATRIX[3].xyz;
		vec3 dir = speed > 0.02 ? normalize(mat3(MODEL_MATRIX) * INSTANCE_CUSTOM.xyz) : vec3(0.0, 1.0, 0.0);
		float far = distance(CAMERA_POSITION_WORLD, at);
		vec3 side = normalize(cross(dir, CAMERA_POSITION_WORLD - at) + vec3(1e-5));
		float size = COLOR.a;
		float wide = 0.0052 * size * thin * (0.55 + 0.45 * clamp(hot, 0.0, 1.2));
		// Never thinner than about a pixel and a half: fade it instead, or far sparks break up into dots.
		float least = 1.5 * far / max(abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y, 1.0);
		float fade = clamp(wide / least, 0.35, 1.0);
		wide = max(wide, least);
		float len = clamp(speed * 0.027 * (0.55 + 0.45 * size), wide * 1.2, 1.0);
		across = VERTEX.x * 2.0;
		along = VERTEX.y + 0.5;
		tint *= fade;
		vec3 world = at + side * VERTEX.x * wide * 2.0 + dir * (VERTEX.y - 0.5) * len;
		vec4 view = VIEW_MATRIX * vec4(world, 1.0);
		away = -view.z;
		POSITION = PROJECTION_MATRIX * view;
	}
}

void fragment() {
	if (!(abs(along) < 9.0 && abs(across) < 9.0)) discard;
	float t = clamp(hot, 0.0, 1.7);
	vec3 c = vec3(smoothstep(0.0, 0.4, t), smoothstep(0.15, 1.5, t) * 0.62, smoothstep(0.9, 1.7, t) * 0.45);
	// Blue ones are electricity: they fade through their own colour instead of through red.
	float cold = smoothstep(0.0, 0.25, tint.b - tint.r);
	c = mix(c * tint * vec3(1.0, 1.35, 2.2), mix(tint, vec3(1.0), smoothstep(0.7, 1.4, t) * 0.7) * smoothstep(0.0, 0.5, t), cold);
	float smoke = texture(picture, SCREEN_UV).a * smoothstep(-0.3, 0.6, away - texture(picture_depth, SCREEN_UV).g);
	ALBEDO = c * (0.8 + t * t * 4.0) * bright * (1.0 - smoke * 0.85);
	// With smoothed edges the card can ask about a point just outside the spark, hence the clamp.
	ALPHA = clamp(1.0 - across * across, 0.0, 1.0) * clamp(along * along * 0.75 + 0.25 * along, 0.0, 1.0) * smoothstep(0.0, 0.1, t);
}
