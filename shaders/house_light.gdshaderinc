// The kitchen's light, shared by everything that can stand in it. See scripts/house_light.gd.
// Places are in layout units, directions in the world.
global uniform float kitchen_on;
global uniform float kitchen_unit;
global uniform highp sampler2D kitchen_beam_map : filter_nearest, repeat_disable;
global uniform highp sampler2D kitchen_lamp_map : filter_nearest, repeat_disable;
// How open a place is, how much window it sees, light from the sunny patch, light from what the lamp lights.
global uniform sampler3D kitchen_probe : filter_linear, repeat_disable;
global uniform vec3 kitchen_sun;
global uniform vec3 kitchen_sky;
global uniform vec3 kitchen_shade;
global uniform vec3 kitchen_deep;
global uniform vec3 kitchen_bounce;
global uniform vec3 kitchen_lamp;
global uniform vec3 kitchen_neon;
global uniform vec3 kitchen_screen;
global uniform vec3 kitchen_fringe;
global uniform float kitchen_lamp_level;

const vec3 K_BEAM = vec3(0.22, -0.8, 1.0);
const vec3 K_NEON = vec3(0.12, 0.62, 1.0);
const vec3 K_LAMP = vec3(12.0, 32.4, 10.0);
const vec3 K_WINDOW = vec3(-20.0, 33.0, -29.4);
const vec3 K_SCREEN = vec3(35.0, 27.0, -15.5);

bool in_kitchen(vec3 p) {
	return kitchen_on > 0.5 && p.x > -40.2 && p.x < 40.6 && p.z > -32.5 && p.z < 31.0;
}

// Four stored distances around a spot, compared one by one: the edge stays sharp and smooth.
float k_reaches(highp sampler2D map, vec2 uv, float d) {
	vec2 size = vec2(textureSize(map, 0));
	vec2 at = uv * size - 0.5;
	ivec2 cell = ivec2(floor(at));
	ivec2 most = ivec2(size) - 1;
	vec2 f = fract(at);
	vec4 s = vec4(texelFetch(map, clamp(cell, ivec2(0), most), 0).r, texelFetch(map, clamp(cell + ivec2(1, 0), ivec2(0), most), 0).r,
		texelFetch(map, clamp(cell + ivec2(0, 1), ivec2(0), most), 0).r, texelFetch(map, clamp(cell + ivec2(1, 1), ivec2(0), most), 0).r);
	s = step(vec4(d), s);
	return smoothstep(0.25, 0.75, mix(mix(s.x, s.y, f.x), mix(s.z, s.w, f.x), f.y));
}

// The four panes of the window, seen along `dir`. Farther away the edges get softer.
float k_panes(vec3 p, vec3 dir, out vec2 w, out float far) {
	far = p.z - K_WINDOW.z;
	w = p.xy - dir.xy * far;
	vec2 m = abs(w - vec2(-20.0, 33.2));
	float e = 0.04 + far * 0.004;
	vec2 inner = smoothstep(vec2(0.4 - e), vec2(0.4 + e), abs(w - vec2(-20.0, 34.0)));
	vec2 outer = 1.0 - smoothstep(vec2(9.4, 7.3) - e, vec2(9.4, 7.3) + e, m);
	return far > 0.0 ? inner.x * inner.y * outer.x * outer.y : 0.0;
}

float k_sunbeam(vec3 p) {
	vec2 w;
	float far;
	float lit = k_panes(p, K_BEAM, w, far);
	if (lit > 0.0) {
		lit *= k_reaches(kitchen_beam_map, (w - vec2(-32.0, 25.0)) / vec2(24.0, 16.0), far - 0.2);
	}
	return lit;
}

float k_neonbeam(vec3 p) {
	vec2 w;
	float far;
	return k_panes(p, K_NEON, w, far) * (1.0 - smoothstep(20.0, 62.0, far));
}

vec2 k_fold(vec3 d) {
	// The lower half of a sphere, unfolded into a square.
	d /= abs(d.x) + abs(d.y) + abs(d.z);
	return vec2(d.x + d.z, d.x - d.z) * 0.5 + 0.5;
}

// Direct light of the lamp at `p`, without the slope of the surface.
float k_lamplight(vec3 p) {
	vec3 d = p - K_LAMP;
	float r = length(d);
	float low = smoothstep(0.02, -0.02, d.y / r + 0.09);  // the shade stops the rest
	if (low <= 0.0 || kitchen_lamp_level <= 0.0) {
		return 0.0;
	}
	return low * k_reaches(kitchen_lamp_map, k_fold(d), r - 0.45 - r * 0.02) / (1.0 + r * r / 700.0);
}

// Very bright spots keep some of their colour instead of turning white.
vec3 k_calm(vec3 c) {
	float most = max(c.r, max(c.g, c.b));
	vec3 calm = most > 0.7 ? c * (0.7 + 0.3 * (1.0 - exp(-(most - 0.7) * 1.6))) / most : c;
	return mix(calm, min(c, vec3(1.0)), 0.6);
}

// Everything that arrives from all around, before any direct light.
vec3 k_soft(vec3 p, vec3 n, out vec4 seen) {
	seen = texture(kitchen_probe, (p + n * 1.1 - vec3(-40.0, 0.0, -30.0)) / vec3(80.0, 50.0, 60.0));
	seen.ba *= seen.ba;
	vec3 c = mix(kitchen_deep, kitchen_shade, smoothstep(0.12, 0.8, seen.r)) * (0.94 + 0.1 * n.y);
	float to_window = dot(n, normalize(K_WINDOW - p)) * 0.4 + 0.6;
	c += kitchen_sky * seen.g * to_window + kitchen_bounce * seen.b + kitchen_lamp * seen.a * 0.55;
	vec3 s = K_SCREEN - p;
	float near = dot(s, s);
	c += kitchen_screen * max(0.0, dot(n, s * inversesqrt(near)) * 0.6 + 0.4) * seen.r / (1.0 + near / 30.0);
	return c;
}

// Light on loose things, in the three tones they had already.
vec3 k_loose(vec3 p, vec3 n) {
	vec4 seen;
	vec3 l = k_soft(p, n, seen);
	vec3 to_lamp = normalize(K_LAMP - p);
	vec3 from = kitchen_lamp_level > 0.5 ? to_lamp : normalize(vec3(-0.2, 0.9, -0.8));
	float s = dot(n, from);
	l *= 0.72 + 0.2 * smoothstep(-0.02, 0.02, s) + 0.22 * smoothstep(0.5, 0.54, s);
	float slope = dot(n, -normalize(K_BEAM));
	if (slope > 0.0) {
		l += kitchen_sun * k_sunbeam(p) * smoothstep(0.0, 0.1, slope);
	}
	if (kitchen_lamp_level > 0.0) {
		l += kitchen_lamp * k_lamplight(p) * smoothstep(0.0, 0.06, dot(n, to_lamp));
	}
	return l;
}
