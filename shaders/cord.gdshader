shader_type spatial;
// The cable behind him: the same yellow and black cable as in his arm (cable.gdshader), drawn in
// short pieces. INSTANCE_CUSTOM.x is how far along the cable the piece starts, y how long it is.
uniform float shift = 0.0;
varying float along;
varying float turn;

void vertex() {
	along = shift + INSTANCE_CUSTOM.x + (0.5 - VERTEX.y) * INSTANCE_CUSTOM.y;
	turn = UV.x;
}

void fragment() {
	float s = fract(along * 7.0 + turn);
	float w = fwidth(along) * 7.0 + 0.01;
	// Too far off to tell the stripes apart: blend them instead of flickering.
	float yellow = mix(smoothstep(0.0, w, s) * smoothstep(0.5 + w, 0.5, s), 0.5, smoothstep(0.35, 0.8, w));
	float scuff = 0.9 + 0.1 * sin(along * 61.0 + sin(turn * 25.0) * 2.0) * sin(along * 23.0);
	ALBEDO = mix(vec3(0.014, 0.014, 0.016), vec3(0.60, 0.37, 0.012) * scuff, yellow);
	ROUGHNESS = 0.58;
	SPECULAR = 0.38;
}
