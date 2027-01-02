// Skin, cloth, leather, metal and raw flesh from vertex colour plus detail drawn on the rest pose,
// so nothing swims when the body bends or when a piece comes off. UV = rest x,y; UV2 = rest z, material.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 wounds[16]; // rest position, radius: blood soaking out from hits
uniform float flash = 0.0;
uniform float fill = 0.0;       // lifts a body out of black, for a dark room with hard flashes
// the cuts made so far (see cuts.gd): plane, then (scope, far side or near, burnt, heat)
uniform vec4 cut_plane[8];
uniform vec4 cut_data[8];
uniform int cuts = 0;
uniform vec4 holes[3];         // rest position, radius: pieces blown clean out
uniform bool crater = false;    // this mesh is the inside of one, which the hole must not eat
uniform int own = -1;          // the cut this raw end belongs to, which must not trim it
uniform vec4 limits;
uniform vec3 arm_at;
uniform vec3 leg_at;
uniform vec3 neck_at;
uniform vec3 arc_color : source_color = vec3(0.25, 0.85, 1.0);

// a body thrown into a wall is pressed flat against it and spreads
uniform vec4 squash_wall;
uniform vec3 squash_at;
uniform float squash = 0.0;

varying vec3 rest;
varying float kind;

void vertex() {
	rest = vec3(UV, UV2.x);
	kind = UV2.y;
	if (squash > 0.0) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 n = squash_wall.xyz;
		float depth = dot(n, w) - squash_wall.w;
		vec3 foot = squash_at - n * (dot(n, squash_at) - squash_wall.w);
		vec3 along = w - n * depth - foot;
		float reach = squash * smoothstep(1.2, 0.6, length(along)) * smoothstep(0.7, 0.25, depth);
		depth = mix(depth, max(depth, 0.0) * 0.28 + 0.012, reach);
		w = foot + along * (1.0 + reach * 0.35) + n * depth;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

int region(vec3 q) {
	if (abs(q.x) > limits.x && q.y > limits.y) {
		return q.x > 0.0 ? 1 : 2;
	}
	if (q.y > limits.z) {
		return 5;
	}
	if (q.y < limits.w && abs(q.x) < 0.34) {
		return q.x > 0.0 ? 3 : 4;
	}
	return 0;
}

vec3 attach(int r) {
	if (r == 1 || r == 2) {
		return vec3(r == 1 ? arm_at.x : -arm_at.x, arm_at.yz);
	}
	if (r == 3 || r == 4) {
		return vec3(r == 3 ? leg_at.x : -leg_at.x, leg_at.yz);
	}
	return neck_at;
}

void fragment() {
	int m = int(kind + 0.5);
	float charred = 0.0;
	float glow = 0.0;
	float opened = 0.0;   // near enough to a cut to see inside
	int r = region(rest);
	float lip = 0.0;
	if (!crater) {
		for (int i = 0; i < 3; i++) {
			if (holes[i].w <= 0.0) {
				continue;
			}
			float away = length(rest - holes[i].xyz) + (vnoise(rest * 42.0) - 0.5) * 0.07 + (vnoise(rest * 110.0) - 0.5) * 0.025 - holes[i].w;
			if (away < 0.0) {
				discard;
			}
			opened = max(opened, smoothstep(0.2, 0.1, away));
			lip = max(lip, smoothstep(0.05, 0.0, away));
		}
	}
	for (int i = 0; i < cuts; i++) {
		if (i == own) {
			continue;
		}
		int scope = int(cut_data[i].x);
		bool burnt = cut_data[i].z > 0.5;
		float amp = burnt ? 0.004 : 0.02;
		float wander = (vnoise(rest * 34.0) - 0.5) * 2.0 * amp + (vnoise(rest * 95.0) - 0.5) * amp;
		vec3 at = scope == 0 && r != 0 ? attach(r) : rest;
		float s = dot(cut_plane[i].xyz, at) - cut_plane[i].w + wander;
		bool applies = scope == 0 || r == scope;
		bool beyond = applies && s > 0.0;
		if (beyond != (cut_data[i].y > 0.0)) {
			discard;
		}
		if (applies) {
			opened = max(opened, smoothstep(0.3, 0.18, abs(s)));
		}
		if (applies && (scope != 0 || r == 0)) {
			float near_edge = abs(s);
			float wet = smoothstep(0.05, 0.005, near_edge + (vnoise(rest * 60.0) - 0.5) * 0.04);
			if (burnt) {
				charred = max(charred, smoothstep(0.022, 0.004, near_edge + (vnoise(rest * 150.0) - 0.5) * 0.012));
				glow = max(glow, cut_data[i].w * smoothstep(0.014, 0.0, near_edge) * (0.5 + vnoise(rest * 220.0)));
			} else {
				charred = max(charred, -wet);
			}
		}
	}
	vec3 col = COLOR.rgb;
	float rough = 0.85;
	float metal = 0.0;
	float spec = 0.35;
	float height = 0.0;
	// fine detail fades with distance so it never sparkles
	float near = clamp(1.4 - length(fwidth(rest)) * 500.0, 0.0, 1.0);
	float big = vnoise(rest * 30.0);
	float mid = vnoise(rest * 110.0);
	if (m == 0) { // skin
		float pore = vnoise(rest * 520.0);
		col *= 0.86 + 0.2 * mid + 0.1 * pore * near;
		col = mix(col, col * vec3(1.15, 0.8, 0.75), smoothstep(0.55, 0.8, vnoise(rest * 55.0)));
		rough = 0.5 + 0.25 * big;
		height = (pore - 0.5) * 0.00035 * near + (mid - 0.5) * 0.0007;
	} else if (m == 1) { // cloth
		float weave = sin(rest.x * 1500.0 + rest.z * 1500.0) * sin(rest.y * 1500.0);
		// creases, sewn-on patches with stitching, mud low down and dust on the shoulders
		float crumple = vnoise(rest * vec3(26.0, 58.0, 26.0) + vnoise(rest * 14.0) * 2.0);
		float patch_n = vnoise(rest * vec3(9.0, 11.0, 9.0) + 7.0);
		float sewn = smoothstep(0.69, 0.70, patch_n);
		float stitch = (1.0 - smoothstep(0.004, 0.012, abs(patch_n - 0.685))) * step(0.5, fract((rest.x + rest.y + rest.z) * 90.0));
		col *= 0.75 + 0.3 * mid + 0.16 * weave * near + 0.22 * big;
		col *= 0.75 + 0.5 * crumple;
		col = mix(col, col * vec3(1.7, 1.35, 1.0) + vec3(0.006, 0.004, 0.002), sewn);
		col = mix(col, vec3(0.12, 0.1, 0.07), stitch * near * 0.8);
		float mud = smoothstep(0.62, 0.05, rest.y + (vnoise(rest * 24.0) - 0.5) * 0.5);
		col = mix(col, vec3(0.035, 0.024, 0.012) * (0.6 + mid), mud * 0.7);
		rough = 0.95;
		spec = 0.15;
		height = weave * 0.0003 * near + (mid - 0.5) * 0.0018 + (crumple - 0.5) * 0.007 + sewn * 0.0015;
	} else if (m == 2) { // leather
		float grain = vnoise(rest * 300.0);
		float scuff = smoothstep(0.62, 0.8, vnoise(rest * 48.0));
		col *= 0.85 + 0.25 * grain;
		col = mix(col, col * 2.0 + 0.012, scuff * 0.7);
		rough = 0.62 + 0.3 * scuff;
		height = (grain - 0.5) * 0.0006 * near;
	} else if (m == 3) { // metal
		float scratch = smoothstep(0.72, 0.9, vnoise(rest * vec3(520.0, 60.0, 520.0)));
		float dirt = smoothstep(0.35, 0.75, big);
		col = col * (0.75 + 0.4 * mid) + scratch * 0.06 * near;
		col = mix(col, vec3(0.03, 0.022, 0.016), dirt * 0.45);
		metal = 0.65;
		rough = 0.34 + 0.4 * dirt;
		spec = 0.5;
	} else if (m == 4) { // raw flesh
		float fibre = vnoise(rest * vec3(240.0, 60.0, 240.0));
		col *= 0.6 + 0.8 * fibre;
		rough = 0.16 + 0.2 * mid;
		spec = 0.6;
		height = (fibre - 0.5) * 0.0025;
	} else if (m == 5) { // bone
		col *= 0.8 + 0.35 * mid;
		rough = 0.4;
		height = (vnoise(rest * 260.0) - 0.5) * 0.0008;
	} else if (m == 6) { // rubber
		col *= 0.85 + 0.25 * mid;
		rough = 0.55 + 0.25 * big;
		height = (mid - 0.5) * 0.0006;
	} else if (m == 7) { // hair
		rough = 0.55;
		spec = 0.25;
	} else if (m == 8) { // eyes and teeth
		rough = 0.12;
		spec = 0.5;
	} else { // glass
		rough = 0.05;
		metal = 0.3;
		spec = 0.9;
	}
	float ragged = (vnoise(rest * 38.0) - 0.5) * 0.05 + (mid - 0.5) * 0.025;
	for (int i = 0; i < 16; i++) {
		if (wounds[i].w <= 0.0) {
			continue;
		}
		vec3 d = rest - wounds[i].xyz;
		d.y *= d.y < 0.0 ? 0.45 : 1.0; // it runs downward
		float r = length(d) + ragged;
		float soak = smoothstep(wounds[i].w, wounds[i].w * 0.55, r);
		float hole = smoothstep(0.019, 0.012, length(rest - wounds[i].xyz) + ragged * 0.15);
		col = mix(col, vec3(0.085, 0.002, 0.001), soak * 0.93);
		col = mix(col, vec3(0.012, 0.0, 0.0), hole);
		rough = mix(rough, 0.18, soak);
		spec = mix(spec, 0.55, soak);
		metal *= 1.0 - soak;
	}
	// the inside of anything cut open: lining and raw meat, never an empty shell
	if (!FRONT_FACING && m != 4 && m != 5 && opened > 0.5) {
		float f = vnoise(rest * vec3(90.0, 30.0, 90.0));
		col = vec3(0.09, 0.004, 0.002) * (0.4 + 1.6 * f);
		rough = 0.2;
		metal = 0.0;
		spec = 0.6;
	}
	col = mix(col, vec3(0.1, 0.004, 0.002), lip * 0.9);
	rough = mix(rough, 0.18, lip);
	col = mix(col, vec3(0.008, 0.005, 0.004), charred * 0.92);
	rough = mix(rough, 0.75, charred);
	// raise the surface by the detail height, using screen derivatives
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	vec3 grad = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	// opened flesh and soaked cloth keep a little of their own red, so wounds read from far off
	vec3 raw = (m == 4 || (!FRONT_FACING && m != 5 && opened > 0.5)) ? col * 0.9 : vec3(max(col.r - col.g * 2.0, 0.0) * 0.8, 0.0, 0.0) * step(col.g, 0.01);
	EMISSION = vec3(1.0, 0.25, 0.15) * flash * 0.5 + arc_color * glow * 3.5 + raw;
	EMISSION += (col * 1.4 + vec3(0.022, 0.015, 0.012)) * fill;
	// A thin cold edge, so dark clothes still stand out from a dark floor.
	if (FRONT_FACING && m != 4) { EMISSION += vec3(0.26, 0.33, 0.40) * 0.55 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4); }
	RIM = 0.12;
	RIM_TINT = 0.6;
}
