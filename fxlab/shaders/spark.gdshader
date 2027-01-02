shader_type spatial;
// One spark: a thin ribbon stretched along its own speed, turned to face the camera.
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying float temp;
varying float across;
varying float along;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 vel = INSTANCE_CUSTOM.xyz;
	temp = INSTANCE_CUSTOM.w;
	float speed = length(vel);
	vec3 dir = speed > 0.01 ? vel / speed : vec3(0.0, 1.0, 0.0);
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - at);
	vec3 side = normalize(cross(dir, to_eye));
	float len = clamp(speed * 0.018, 0.006, 0.38);
	float wide = 0.0012 + 0.0016 * clamp(temp, 0.0, 1.0);
	// Keep it at least about a pixel wide so far sparks do not crawl.
	wide = max(wide, distance(CAMERA_POSITION_WORLD, at) * 0.00045);
	across = VERTEX.x * 2.0;
	along = VERTEX.y + 0.5;
	vec3 world = at + side * VERTEX.x * wide * 2.0 + dir * VERTEX.y * len;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float t = clamp(temp, 0.0, 1.3);
	vec3 c = vec3(smoothstep(0.0, 0.35, t), smoothstep(0.15, 0.8, t) * 0.72, smoothstep(0.55, 1.15, t) * 0.75);
	ALBEDO = c * (1.2 + t * 4.0);
	ALPHA = (1.0 - across * across) * smoothstep(0.0, 0.35, along) * smoothstep(0.0, 0.12, t);
}
