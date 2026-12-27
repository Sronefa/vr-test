shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "house_light.gdshaderinc"

// Her duvet, lying over whatever is under it. The lumps are capsules in layout units
// around the bed's corner: xyz and radius at one end, the other end in lump_to. Bed.height()
// is the same sum for what you walk on.
uniform vec4 lump_from[12];
uniform vec3 lump_to[12];
uniform float tense = 0.0;  // it shivers before she turns
uniform vec3 color : source_color = vec3(1.0);
uniform vec3 second : source_color = vec3(1.0);
uniform float size = 2.0;

varying vec2 spot;
varying vec3 place;
varying vec3 world_n;

float height(vec2 p) {
	float top = 0.0;
	for (int i = 0; i < 12; i++) {
		vec4 a = lump_from[i];
		if (a.w <= 0.0) {
			continue;
		}
		vec3 ab = lump_to[i] - a.xyz;
		float t = clamp(dot(p - a.xz, ab.xz) / max(dot(ab.xz, ab.xz), 0.001), 0.0, 1.0);
		float d = distance(p, a.xz + ab.xz * t);
		top = max(top, (a.y + ab.y * t + a.w) * (1.0 - smoothstep(a.w * 0.4, a.w + 3.0, d)));
	}
	float fold = 0.13 * sin(p.x * 1.3 + 2.0 * sin(p.y * 0.55)) + 0.08 * sin(p.y * 2.1 + p.x * 0.6);
	// It folds down over the sides of the bed.
	float side = min(min(p.x, 28.0 - p.x), p.y + 0.4) / 0.8;
	return (top + 0.4 + fold * (1.0 - tense)) * clamp(side, 0.0, 1.0);
}

void vertex() {
	vec2 p = VERTEX.xz;
	spot = p;
	float h = height(p);
	VERTEX.y = h + tense * 0.06 * sin(TIME * 60.0 + p.x * 3.0);
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / house_unit;
	NORMAL = normalize(vec3(h - height(p + vec2(0.3, 0.0)), 0.3, h - height(p + vec2(0.0, 0.3))));
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	K_LOOSE_VERTEX(place, world_n, world_n)
}

vec3 k_band(float turned) {
	float wrap = turned * 0.5 + 0.5;
	return mix(mix(vec3(0.68, 0.6, 0.82), vec3(0.85, 0.8, 0.93), smoothstep(0.42, 0.46, wrap)), vec3(1.0), smoothstep(0.7, 0.74, wrap));
}

void fragment() {
	vec2 s = step(0.5, fract(spot / (size * 2.0)));
	vec3 c = mix(color, second, 0.5 * (s.x + s.y));
	// Quilting: a stitched line around every square.
	vec2 f = abs(fract(spot / size) - 0.5);
	c *= mix(0.86, 1.0, smoothstep(0.0, 0.05, 0.5 - max(f.x, f.y)));
	if (!FRONT_FACING) {
		c *= vec3(0.62, 0.55, 0.75);
	}
	vec3 n = normalize(world_n);
	ALBEDO = r_room >= 0.0 ? k_calm(c * k_loose(place, n)) : c * K_OLD(place, n);
	ALBEDO = K_HAZE(ALBEDO);
}
