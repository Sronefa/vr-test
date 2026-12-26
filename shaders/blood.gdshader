shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, fog_disabled;

#include "house_light.gdshaderinc"

// Blood on the floor, one flat square for every spot, all in one draw. INSTANCE_CUSTOM holds
// a number that makes every spot different, how much splashes around it (0 a calm pool,
// 1 all droplets, 2 dragged along its length), how wet it still is, and how much there is.

varying vec3 place;
varying vec2 at;
varying flat vec4 what;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / house_unit;
	at = VERTEX.xz * 2.0;
	K_LOOSE_VERTEX(place, vec3(0.0, 1.0, 0.0), vec3(0.0, 1.0, 0.0))
	what = INSTANCE_CUSTOM;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + what.x * 0.137);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How deep the blood stands here, below 0 beside it.
float depth_at(vec2 p) {
	vec2 q = p + what.x * 7.0;
	float rough = noise(q * 2.1) * 0.6 + noise(q * 5.3) * 0.28 + noise(q * 13.0) * 0.12 - 0.5;
	if (what.y > 1.5) {
		// Dragged: streaks along the way you went, running dry towards the end.
		float streak = noise(vec2(q.x * 9.0, q.y * 0.9)) * 0.65 + noise(vec2(q.x * 23.0, q.y * 1.7)) * 0.35;
		return min(0.75 - abs(p.x) * 1.15, 0.85 - abs(p.y)) + rough * 0.4 - (1.0 - streak) * (0.62 + 0.3 * p.y);
	}
	float pool = mix(0.68, 0.3, what.y) - length(p) + rough * 0.42;
	if (what.y > 0.0) {
		// Drops that flew off, stretched away from the middle.
		float turn = atan(p.y, p.x);
		float far = length(p);
		for (int i = 0; i < 9; i++) {
			float n = float(i) + what.x * 3.0;
			float a = hash(vec2(n, 1.0)) * TAU;
			float r = 0.42 + 0.48 * hash(vec2(n, 2.0));
			float size = 0.035 + 0.07 * hash(vec2(n, 3.0)) * (1.15 - r);
			float off = (mod(turn - a + PI, TAU) - PI) * far;
			pool = max(pool, (size - length(vec2(off * 1.5, (far - r) * 0.75))) * 2.5);
		}
	}
	return pool;
}

vec3 k_band(float turned) {
	return vec3(max(turned, 0.0));
}

void fragment() {
	float deep = depth_at(at);
	float soft = fwidth(deep) + 0.012;
	float a = smoothstep(0.0, soft, deep);
	if (a < 0.02 || what.w <= 0.0) {
		discard;
	}
	float wet = what.z;
	// Thin at the rim and nearly black where it stands deep. Drying leaves a dark line around it.
	float thick = smoothstep(0.0, 0.3, deep);
	vec3 fresh = mix(vec3(0.40, 0.012, 0.02), vec3(0.21, 0.004, 0.012), thick);
	vec3 old = mix(vec3(0.25, 0.085, 0.055), vec3(0.17, 0.05, 0.035), thick);
	old *= 1.0 - 0.35 * smoothstep(0.07, 0.02, deep);
	vec3 c = mix(old, fresh, wet);
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (wet > 0.05) {
		// It bulges a little at the rim, and that is where it catches the light.
		vec2 slope = vec2(dFdx(deep), dFdy(deep));
		float bulge = smoothstep(0.1, 0.0, deep);
		vec3 n = normalize(NORMAL + vec3(-slope.x, slope.y, 0.0) * bulge * 9.0);
		vec3 r = reflect(-VIEW, n);
		vec3 lamp = normalize((VIEW_MATRIX * vec4(0.25, 0.9, -0.35, 0.0)).xyz);
		float glint = smoothstep(0.86, 0.95, dot(r, lamp));
		c = mix(c, vec3(0.92, 0.62, 0.6), glint * wet * (0.08 + 0.55 * bulge));
	}
	ALBEDO = r_room >= 0.0 ? c * k_loose(place, up) : c * K_OLD(place, up);
	ALPHA = a * mix(0.72, 0.95, max(thick, wet * 0.6)) * what.w;
	ALBEDO = K_HAZE(ALBEDO);
}
