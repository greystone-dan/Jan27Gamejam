shader_type spatial;
// Bends one straight tube along a curve, so a limb is a single smooth skin.
instance uniform vec3 p0;
instance uniform vec3 p1;
instance uniform vec3 p2;
instance uniform vec3 p3;
// radius at the base, radius at the tip, size of the club at the tip, length
instance uniform vec4 shape = vec4(0.2, 0.1, 0.0, 1.0);
#include "res://shaders/flesh.gdshaderinc"

vec3 curve(float t) {
	float u = 1.0 - t;
	return u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3;
}

vec3 heading(float t) {
	float u = 1.0 - t;
	vec3 d = 3.0 * u * u * (p1 - p0) + 6.0 * u * t * (p2 - p1) + 3.0 * t * t * (p3 - p2);
	return normalize(d + vec3(0.00001, 0.00002, 0.0));
}

float girth(float t) {
	float r = mix(shape.x, shape.y, pow(t, 0.8));
	r += shape.z * smoothstep(0.62, 0.9, t);
	// Slow lumps along the length.
	r *= 1.0 + 0.07 * sin(t * 17.0 + look.x * 9.0) + 0.04 * sin(t * 31.0 + look.x * 5.0 + TIME * 2.5);
	// Round off the end.
	float cap = clamp((shape.y + shape.z) / max(shape.w, 0.05), 0.02, 0.45);
	float k = clamp((t - (1.0 - cap)) / cap, 0.0, 1.0);
	return r * sqrt(max(0.0, 1.0 - k * k));
}

void vertex() {
	float t = UV.y;
	vec3 f = heading(t);
	vec3 ref = normalize(cross(p3 - p0, vec3(0.13, 1.0, 0.07)) + vec3(0.0001));
	vec3 side = normalize(cross(f, abs(dot(f, ref)) > 0.97 ? vec3(0.0, 1.0, 0.0) : ref));
	vec3 up = cross(side, f);
	float a = UV.x * TAU;
	vec3 out_ = side * cos(a) + up * sin(a);
	float r = girth(t);
	float slope = (girth(min(t + 0.01, 1.0)) - girth(max(t - 0.01, 0.0))) / (0.02 * max(shape.w, 0.05));
	VERTEX = curve(t) + out_ * r;
	NORMAL = normalize(out_ - f * clamp(slope, -6.0, 6.0));
	TANGENT = f;
	BINORMAL = cross(NORMAL, TANGENT);
	skin = vec2(UV.x * 1.0, t * shape.w * 0.55 + look.x);
}
