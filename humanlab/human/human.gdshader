// Skin, cloth, leather, metal and raw flesh from vertex colour plus detail drawn on the rest pose,
// so nothing swims when the body bends or when a piece comes off. UV = rest x,y; UV2 = rest z, material.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 wounds[16]; // rest position, radius: blood soaking out from hits
uniform float flash = 0.0;

varying vec3 rest;
varying float kind;

void vertex() {
	rest = vec3(UV, UV2.x);
	kind = UV2.y;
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

void fragment() {
	int m = int(kind + 0.5);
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
		float weave = sin(rest.x * 1900.0 + rest.z * 1900.0) * sin(rest.y * 1900.0);
		col *= 0.82 + 0.22 * mid + 0.1 * weave * near + 0.14 * big;
		rough = 0.95;
		spec = 0.15;
		height = weave * 0.00022 * near + (mid - 0.5) * 0.0016;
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
	EMISSION = vec3(1.0, 0.25, 0.15) * flash * 0.5;
	RIM = 0.12;
	RIM_TINT = 0.6;
}
