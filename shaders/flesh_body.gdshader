shader_type spatial;
#include "res://shaders/flesh.gdshaderinc"

void vertex() {
	float h = VERTEX.y;
	// Breathing and a slow slump, strongest at the top.
	VERTEX.xz *= 1.0 + 0.035 * sin(TIME * 2.3 + h * 5.0 + look.x * 7.0);
	VERTEX.x += 0.05 * h * sin(TIME * 1.1 + look.x * 3.0);
	VERTEX.z += 0.05 * h * cos(TIME * 0.9 + look.x * 5.0);
	skin = vec2(UV.x * 2.0, UV.y * 0.9 + look.x);
}
