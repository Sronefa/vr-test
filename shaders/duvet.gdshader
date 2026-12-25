shader_type spatial;
render_mode specular_disabled, cull_disabled;

#include "house_light.gdshaderinc"

// Her duvet, lying over whatever is under it. The lumps are capsules in layout units
// around the bed's corner: xyz and radius at one end, the other end in lump_to. Bed.height()
// is the same sum for what you walk on.
uniform vec4 lump_from[7];
uniform vec3 lump_to[7];
uniform float tense = 0.0;  // it shivers before she turns
uniform vec3 color : source_color = vec3(1.0);
uniform vec3 second : source_color = vec3(1.0);
uniform float size = 2.0;

varying vec2 spot;
varying vec3 place;

float height(vec2 p) {
	float top = 0.0;
	for (int i = 0; i < 7; i++) {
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
}

void fragment() {
	vec2 s = step(0.5, fract(spot / (size * 2.0)));
	vec3 c = mix(color, second, 0.5 * (s.x + s.y));
	// Quilting: a stitched line around every square.
	vec2 f = abs(fract(spot / size) - 0.5);
	c *= mix(0.86, 1.0, smoothstep(0.0, 0.05, 0.5 - max(f.x, f.y)));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= vec3(0.62, 0.55, 0.75);
		ALBEDO = c;
	}
	int room = k_room(place);
	if (room >= 0) {
		EMISSION = k_calm(c * k_loose(room, place, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)));
		ALBEDO = vec3(0.0);
	}
}

void light() {
	float wrap = dot(normalize(NORMAL), LIGHT) * 0.5 + 0.5;
	float lit = smoothstep(0.7, 0.74, wrap);
	float mid = smoothstep(0.42, 0.46, wrap);
	vec3 band = mix(mix(vec3(0.68, 0.6, 0.82), vec3(0.85, 0.8, 0.93), mid), vec3(1.0), lit);
	DIFFUSE_LIGHT += band * LIGHT_COLOR * ATTENUATION / PI;
}
