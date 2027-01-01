shader_type spatial;
#include "res://shaders/flesh.gdshaderinc"

void vertex() {
	float h = VERTEX.y;
	// Breathing and a slow slump, strongest at the top.
	VERTEX.xz *= 1.0 + 0.035 * sin(TIME * 2.3 + h * 5.0 + look.x * 7.0);
	VERTEX.x += 0.05 * h * sin(TIME * 1.1 + look.x * 3.0);
	VERTEX.z += 0.05 * h * cos(TIME * 0.9 + look.x * 5.0);
	// Laid over from above at a slant, so the top has no pinched middle.
	skin = VERTEX.xz * 0.8 + vec2(0.7, 0.5) * VERTEX.y + look.x;
}
