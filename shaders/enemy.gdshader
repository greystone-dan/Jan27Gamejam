shader_type spatial;
// The enemy robots: each part's metal is picked from a small palette by UV.x (tools/enemies).
// The model carries two baked values in its vertex colours: red is soft shadow (0 deep in a gap,
// 1 open), green is 0 on worn edges, and blue 0 says that UV2 and UV.y hold its place on the body. A model
// without them still works: there UV2 lays the grime on.
uniform vec4 colors[16] : source_color;
uniform vec2 metal_rough[16];
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform float grime = 1.0;
uniform float rust = 0.95;
uniform float dents = 0.0016;
uniform float power = 1.0;
// A faint grey light along the outline, so it reads in the dark.
uniform float edge = 1.0;
// Reddish, so a robot in the dark reads as one to shoot, and never as the player.
uniform vec3 rim : source_color = vec3(0.72, 0.34, 0.27);
uniform vec3 hurt : source_color = vec3(0.0);

// Where it has been shot: a place on the part and when, and which way the shot went with how hard.
// Less than nothing is a groove from a shot that skipped off.
uniform float now = 0.0;
instance uniform vec4 hit0 = vec4(0.0);
instance uniform vec4 hit1 = vec4(0.0);
instance uniform vec4 hit2 = vec4(0.0);
instance uniform vec4 hit3 = vec4(0.0);
instance uniform vec4 hit4 = vec4(0.0);
instance uniform vec4 way0 = vec4(0.0);
instance uniform vec4 way1 = vec4(0.0);
instance uniform vec4 way2 = vec4(0.0);
instance uniform vec4 way3 = vec4(0.0);
instance uniform vec4 way4 = vec4(0.0);
varying vec3 local;
varying vec3 facing;
varying flat mat3 turned;

void vertex() {
	local = VERTEX;
	facing = NORMAL;
	turned = mat3(MODELVIEW_MATRIX);
}

// Adds one mark. mark: hole, bare metal, scorch, heat. dent: how the surface tips, in the part's own space.
void shot(vec4 hit, vec4 way, float ragged, inout vec4 mark, inout vec3 dent) {
	float hard = abs(way.w);
	if (hard < 0.01) {
		return;
	}
	vec3 off = local - hit.xyz;
	off -= way.xyz * dot(off, way.xyz);
	float side = smoothstep(0.05, 0.35, -dot(facing, way.xyz));
	vec3 flat_ = off;
	if (way.w < 0.0) {
		// A groove is long and thin.
		vec3 along = normalize(cross(way.xyz, vec3(0.0, 1.0, 0.0)) + vec3(1e-4));
		flat_ = off - along * dot(off, along) * 0.8;
	}
	float d = length(flat_) / (0.055 * hard);
	d += (ragged - 0.5) * 0.9;
	float age = max(now - hit.w, 0.0);
	float heat = exp(-age * 1.1);
	mark.x = max(mark.x, smoothstep(0.72, 0.5, d) * side * step(0.0, way.w));
	mark.y = max(mark.y, smoothstep(1.35, 0.9, d) * side);
	mark.z = max(mark.z, smoothstep(3.2, 0.9, d) * side);
	// The lip glows longest. It starts white and is out in a few seconds.
	float ring = exp(-pow((d - 0.75) * 2.0, 2.0));
	mark.w = max(mark.w, side * (ring * heat * 1.9 + smoothstep(2.4, 0.3, d) * exp(-age * 5.0) * 1.3));
	dent += normalize(flat_ + vec3(1e-5)) * smoothstep(0.1, 0.7, d) * smoothstep(1.7, 0.8, d) * side;
}

// Grime laid on from three sides, by where the surface sits on the body itself.
vec3 three(vec3 p, vec3 w, float s, float tall) {
	vec3 k = vec3(s, s * tall, s);
	return texture(wear, p.zy * k.zy).rgb * w.x + texture(wear, p.xz * k.xz).rgb * w.y + texture(wear, p.xy * k.xy).rgb * w.z;
}

void fragment() {
	int slot = int(UV.x * 16.0);
	vec3 base = colors[slot].rgb;
	float open = COLOR.r;
	float worn = 1.0 - COLOR.g;
	float gap = 1.0 - smoothstep(0.15, 0.75, open);
	float big;
	float fine;
	float streak;
	if (COLOR.b < 0.5) {
		vec3 at = vec3(UV2, UV.y);
		vec3 w = abs(cross(dFdx(at), dFdy(at)));
		w = pow(w / max(max(w.x, w.y), max(w.z, 1e-12)), vec3(3.0));
		w /= w.x + w.y + w.z;
		big = three(at, w, 1.6, 1.0).r;
		fine = three(at + 0.37, w, 6.0, 1.0).r;
		streak = three(at, w, 7.0, 0.12).r;
	} else {
		big = texture(wear, UV2 * 1.1).r;
		fine = texture(wear, UV2 * 5.3 + 0.37).r;
		streak = texture(wear, UV2 * vec2(7.0, 0.7)).r;
	}
	bool painted = slot == 4 || slot == 8 || slot == 9 || slot == 10;
	// Joints and eyes stay clean because they move.
	float clean = (slot == 3 || slot == 5 || slot == 6) ? 0.15 : 1.0;
	float soft = (slot == 2 || slot == 7 || slot == 11) ? 0.1 : clean;

	// Paint rubs through to bare steel along the edges and in a few patches.
	float patches = big * 0.55 + fine * 0.45;
	float chip = painted ? clamp(smoothstep(0.34, 0.5, patches) * worn + smoothstep(0.63, 0.66, patches), 0.0, 1.0) : 0.0;
	float halo = painted ? smoothstep(0.56, 0.66, patches) * (1.0 - chip) : 0.0;
	float shine = painted ? 0.0 : worn * smoothstep(0.3, 0.55, fine) * soft;
	float metal = mix(metal_rough[slot].x, 0.85, max(chip, shine));
	float rough = mix(metal_rough[slot].y + (fine - 0.5) * 0.22, 0.4, max(chip, shine));
	vec3 color = base * (0.86 + 0.28 * big);
	color = mix(color, vec3(0.30, 0.29, 0.27), chip);
	color = mix(color, color * 1.7 + 0.03, shine * 0.8);

	// Rust starts round the chips and in the gaps; dirt runs down from them.
	float rusty = clamp(halo * 0.8 + gap * smoothstep(0.45, 0.62, patches) * 0.8, 0.0, 1.0) * rust * soft * 1.6;
	float dirt = clamp(gap * 0.85 + smoothstep(0.52, 0.74, streak) * 0.35 + smoothstep(0.55, 0.75, big) * 0.25, 0.0, 1.0) * grime * soft * (1.0 - chip * 0.6);
	color = mix(color, mix(vec3(0.10, 0.04, 0.018), vec3(0.20, 0.085, 0.035), fine), clamp(rusty, 0.0, 0.85));
	color = mix(color, vec3(0.022, 0.020, 0.017), dirt * 0.75);
	color *= mix(0.35, 1.0, smoothstep(0.0, 0.7, open));

	// Lightly hammered: the wear map tips the surface a little.
	float here = big * 0.75 + fine * 0.25 - chip * 0.12;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * (dFdx(here) * r1 + dFdy(here) * r2);
	NORMAL = normalize(abs(det) * NORMAL - slope * dents * soft);
	// Shot marks: a dark hole with a bright torn lip, scorched paint round it, and heat that fades.
	vec4 mark = vec4(0.0);
	vec3 dent = vec3(0.0);
	shot(hit0, way0, fine, mark, dent);
	shot(hit1, way1, fine, mark, dent);
	shot(hit2, way2, fine, mark, dent);
	shot(hit3, way3, fine, mark, dent);
	shot(hit4, way4, fine, mark, dent);
	color = mix(color, color * 0.22, mark.z * 0.75);
	color = mix(color, vec3(0.5, 0.48, 0.45), mark.y);
	color = mix(color, vec3(0.004), mark.x);
	metal = mix(metal, 1.0, mark.y);
	rough = mix(rough, 0.3, mark.y);
	rusty *= 1.0 - mark.z;
	dirt *= 1.0 - mark.y;
	NORMAL = normalize(NORMAL + turned * dent * 0.9);
	float h = mark.w * (1.0 - mark.x * 0.6);
	vec3 hot = vec3(smoothstep(0.0, 0.5, h), smoothstep(0.25, 1.4, h) * 0.5, smoothstep(0.9, 1.9, h) * 0.35) * h * 5.0;
	ALBEDO = slot == 6 ? vec3(0.0) : color;
	METALLIC = metal * (1.0 - dirt * 0.5) * (1.0 - clamp(rusty, 0.0, 1.0) * 0.8);
	ROUGHNESS = clamp(mix(mix(rough, 0.85, dirt * 0.6), 0.9, clamp(rusty, 0.0, 1.0)), 0.12, 1.0);
	AO = open;
	AO_LIGHT_AFFECT = 0.45;
	EMISSION = (slot == 6 ? colors[6].rgb * 1.1 * power : vec3(0.0)) + hurt + hot
		+ edge * open * (rim * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0) + ALBEDO * 0.7);
}
