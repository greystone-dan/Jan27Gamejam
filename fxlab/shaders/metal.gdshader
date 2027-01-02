shader_type spatial;
// Painted armour steel that remembers every hit. Wounds are kept in the part's own space, so they
// ride along when it moves, tears off and tumbles. Vertex: dents and torn petals. Fragment: holes,
// bare steel, soot, and heat that cools from white through orange to dull red.
render_mode cull_disabled;

const int MAX_WOUNDS = 32;
uniform int count = 0;
uniform vec4 w_pos[MAX_WOUNDS];  // xyz where, w radius
uniform vec4 w_nrm[MAX_WOUNDS];  // xyz surface normal, w kind: 0 hole, 1 dent, 2 gouge, 3 scorch, 4 exit, 5 lance
uniform vec4 w_dir[MAX_WOUNDS];  // xyz gouge run, w time of the hit
uniform float now = 0.0;
uniform vec3 paint : source_color = vec3(0.2, 0.22, 0.2);
uniform float painted = 1.0;
uniform bool see_through = false;
uniform vec3 half_size = vec3(0.5);
uniform float seed = 0.0;

varying vec3 lp;
varying mat3 to_view;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.23, 0.37));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Offset from a wound; a gouge is a line, everything else a point.
vec3 from_wound(int i, vec3 p) {
	vec3 d = p - w_pos[i].xyz;
	vec3 run = w_dir[i].xyz;
	float len2 = dot(run, run);
	if (len2 > 0.0) {
		d -= run * clamp(dot(d, run) / len2, 0.0, 1.0);
	}
	return d;
}

void vertex() {
	lp = VERTEX;
	to_view = MODELVIEW_NORMAL_MATRIX;
	for (int i = 0; i < count; i++) {
		int kind = int(w_nrm[i].w + 0.5);
		if (kind == 3) {
			continue;
		}
		float r = w_pos[i].w;
		float d = length(from_wound(i, VERTEX)) / r;
		if (d > 2.6) {
			continue;
		}
		vec3 n = w_nrm[i].xyz;
		if (kind == 4) {
			// Where the round came out: the steel is peeled outward in petals.
			float petal = 0.55 + 0.9 * noise3(VERTEX * 38.0 + seed);
			VERTEX += n * r * 0.9 * exp(-pow(d - 0.55, 2.0) * 4.0) * petal;
		} else {
			float depth = kind == 1 ? 0.55 : (kind == 2 ? 0.22 : 0.4);
			VERTEX -= n * r * depth * exp(-d * d * 0.9);
		}
	}
}

vec3 heat_colour(float t) {
	// A rough blackbody ramp: dull red, orange, yellow, white.
	vec3 c = vec3(smoothstep(0.02, 0.45, t), smoothstep(0.25, 0.85, t) * 0.75, smoothstep(0.6, 1.15, t) * 0.7);
	return c * (t * t * 4.0 + t * 0.7);
}

void fragment() {
	float grime = noise3(lp * 9.0 + seed);
	float fine = noise3(lp * 55.0 + seed * 3.0);
	// Worn edges: the paint goes first where two faces meet.
	vec3 near_edge = half_size - abs(lp);
	vec3 s = step(near_edge, vec3(0.022));
	float edge = step(2.0, s.x + s.y + s.z);
	float chipped = step(0.74, noise3(lp * 23.0 + seed) * 0.65 + fine * 0.35 + edge * 0.28);
	float on_paint = painted * (1.0 - chipped);
	vec3 steel = vec3(0.17, 0.16, 0.15) * (0.6 + fine * 0.7);
	vec3 col = mix(steel, paint * (0.6 + grime * 0.6), on_paint);
	// Rust creeping out of the chips, oil running down.
	float rust = smoothstep(0.55, 0.75, noise3(lp * 13.0 - seed)) * (1.0 - on_paint * 0.75);
	col = mix(col, vec3(0.09, 0.035, 0.012), rust * 0.7);
	float run_off = smoothstep(0.62, 0.8, noise3(vec3(lp.x * 40.0, lp.y * 3.0, lp.z * 40.0) + seed));
	col *= 1.0 - run_off * 0.45;
	float metal = mix(0.85, 0.3, on_paint) * (1.0 - rust * 0.6);
	float rough = mix(0.42, 0.58, on_paint) + (grime - 0.5) * 0.4 + rust * 0.3 - run_off * 0.2;
	col *= 1.0 - smoothstep(0.55, 0.85, grime) * 0.4;

	vec3 glow = vec3(0.0);
	vec3 bend = vec3(0.0);
	float jag = (noise3(lp * 70.0 + seed) - 0.5) * 0.75 + (noise3(lp * 160.0) - 0.5) * 0.3;
	for (int i = 0; i < count; i++) {
		int kind = int(w_nrm[i].w + 0.5);
		float r = w_pos[i].w;
		vec3 off = from_wound(i, lp);
		float d = length(off) / r;
		if (d > 3.2) {
			continue;
		}
		vec3 n = w_nrm[i].xyz;
		vec3 radial = off - n * dot(off, n);
		radial = radial / max(length(radial), 0.0001);
		float age = max(now - w_dir[i].w, 0.0);
		float j = d * (1.0 + jag);
		float soot = (1.0 - smoothstep(0.7, kind == 3 ? 1.6 : 2.6, d * (1.0 + jag * 0.6)));
		if (kind == 3) {
			col *= 1.0 - soot * (0.55 + 0.4 * grime);
			rough = mix(rough, 0.85, soot);
			metal = mix(metal, 0.2, soot);
			glow += heat_colour(max(0.0, 0.5 - age * 0.35) * soot * step(0.72, fine)) * 0.6;
			continue;
		}
		col *= 1.0 - soot * 0.5 * smoothstep(0.35, 0.9, noise3(lp * 30.0 + float(i)));
		// Paint blown off around the strike, leaving bright torn steel.
		float bare = 1.0 - smoothstep(0.95, 1.1, j + (fine - 0.5) * 0.9);
		col = mix(col, vec3(0.55, 0.53, 0.5) * (0.5 + fine * 0.8), bare);
		metal = mix(metal, 1.0, bare);
		rough = mix(rough, 0.24, bare);
		bool holed = kind == 0 || kind == 4 || kind == 5;
		if (holed) {
			float hole = kind == 4 ? 0.5 : 0.36;
			if (j < hole) {
				if (see_through) {
					discard;
				}
				col = vec3(0.005);
				metal = 0.0;
				rough = 1.0;
				bare = 0.0;
			}
			float lip = exp(-pow((j - hole - 0.14) * 7.0, 2.0));
			bend += radial * lip * (kind == 4 ? -1.4 : 0.9);
			col = mix(col, vec3(0.8, 0.77, 0.72), lip * 0.5 * step(0.35, j - hole + fine * 0.3));
		}
		if (kind != 4) {
			float slope = (kind == 1 ? 1.3 : 0.75) * d * exp(-d * d * 0.9);
			bend -= radial * slope;
		}
		// Heat: hottest at the torn edge, cooling over a few seconds.
		float hot = kind == 5 ? 1.25 : (kind == 1 ? 0.62 : (kind == 2 ? 0.8 : 1.0));
		float fade = exp(-age / (kind == 5 ? 5.0 : 2.6));
		float reach = kind == 2 ? 0.75 : (kind == 5 ? 1.15 : 0.85);
		float t = hot * fade * (1.0 - smoothstep(0.25, reach, j));
		glow = max(glow, heat_colour(t));
		if (holed) {
			glow = max(glow, heat_colour(min(1.1, 1.3 * exp(-age / 1.8)) * exp(-pow((j - (kind == 4 ? 0.62 : 0.48)) * 9.0, 2.0))));
		}
		// Temper colours left behind once it has cooled: straw to blue.
		float ring = smoothstep(0.5, 0.75, j) * (1.0 - smoothstep(0.95, 1.3, j));
		col = mix(col, col * mix(vec3(1.25, 0.9, 0.55), vec3(0.55, 0.7, 1.35), smoothstep(0.6, 1.1, j)), ring * bare * 0.8);
	}

	vec3 bent = NORMAL + to_view * bend;
	NORMAL = normalize(bent);
	if (!FRONT_FACING) {
		// Inside of the shell, seen through a hole.
		col = vec3(0.025, 0.022, 0.02);
		metal = 0.4;
		rough = 0.7;
	}
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	EMISSION = glow;
}
