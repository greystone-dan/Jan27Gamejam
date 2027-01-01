shader_type spatial;
// The same cable where it is wound on a reel. UV.y runs along it from the end fixed to the drum;
// `spare` is the length wound on. It is laid side by side, layer on layer, and leaves for the guide.
uniform float spare = 8.0;
uniform float all_of_it = 18.0;
uniform float wind = 0.336;      // the first layer's radius
uniform float rise = 0.06;       // each layer after that sits this much further out
uniform float per_layer = 99.0;  // turns in a layer
uniform float radius = 0.036;
uniform float pitch = 0.084;
uniform float first = -0.315;
uniform vec2 guide = vec2(0.8, 0.0); // z and y from the axle
uniform float straight = 1.0;    // draw the piece from the drum to the guide too
uniform float loose = 0.0;       // how far the wraps have sprung off the drum
uniform float mark = 0.0;        // stripe position where it leaves the drum
uniform float unit = 1.0;        // stripe lengths per unit of length here
varying float along;
varying float turn;

// turns so far, radius, sideways
vec3 lay(float s) {
	float r = wind;
	float turns = 0.0;
	float x = first;
	float way = 1.0;
	for (int k = 0; k < 3; k++) {
		float t = s / (TAU * r);
		if (t <= per_layer || k == 2) {
			float up = k == 0 ? 0.0 : rise * (1.0 - smoothstep(0.0, 0.2, t));
			return vec3(turns + t, r - up, x + way * t * pitch);
		}
		s -= per_layer * TAU * r;
		turns += per_layer;
		x += way * per_layer * pitch;
		way = -way;
		r += rise;
	}
	return vec3(0.0);
}

void vertex() {
	float s = UV.y * all_of_it;
	vec3 end = lay(spare);
	float d = length(guide);
	float leave = atan(guide.y, guide.x) + acos(end.y / d);
	s = min(s, spare + straight * sqrt(d * d - end.y * end.y));
	vec3 at = lay(min(s, spare));
	float a = leave + (end.x - at.x) * TAU;
	at.y += loose * (0.6 + 0.4 * sin(at.x * 17.0 + spare * 3.0)) * smoothstep(0.0, 0.6, end.x - at.x);
	vec3 n = vec3(0.0, sin(a), cos(a));
	vec3 way = vec3(0.0, -cos(a), sin(a));
	vec3 p = vec3(at.z, 0.0, 0.0) + n * at.y + way * max(0.0, s - spare);
	vec3 o = cross(way, n);
	float ang = UV.x * TAU;
	NORMAL = n * cos(ang) + o * sin(ang);
	VERTEX = p + NORMAL * radius;
	along = mark + (spare - s) * unit;
	turn = UV.x;
}

void fragment() {
	float s = fract(along * 7.0 + turn);
	float w = fwidth(along) * 7.0 + 0.01;
	float yellow = smoothstep(0.0, w, s) * smoothstep(0.5 + w, 0.5, s);
	float scuff = 0.9 + 0.1 * sin(along * 61.0 + sin(turn * 25.0) * 2.0) * sin(along * 23.0);
	ALBEDO = mix(vec3(0.014, 0.014, 0.016), vec3(0.60, 0.37, 0.012) * scuff, yellow);
	ROUGHNESS = 0.58;
	SPECULAR = 0.38;
}
