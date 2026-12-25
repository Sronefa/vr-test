// The light of the house, shared by everything that can stand in it. See scripts/house_light.gd.
// Places are in layout units, directions in the world.
global uniform float house_on;
global uniform float house_unit;
global uniform float house_shadows;  // 0 none, 1 one look at a stored distance, 2 and 3 smooth edges
global uniform highp sampler2DArray house_beam_map : filter_nearest, repeat_disable;
global uniform highp sampler2DArray house_lamp_map : filter_nearest, repeat_disable;
// How open a place is, how much window it sees, light from the sunny patch, light from what the lamp lights.
global uniform sampler3D house_probe : filter_linear, repeat_disable;
global uniform vec3 house_sun;
global uniform vec3 house_sky;
global uniform vec3 house_shade;
global uniform vec3 house_deep;
global uniform vec3 house_bounce;
global uniform vec3 house_lamp;
global uniform vec3 house_neon;
global uniform vec3 house_screen;
global uniform vec4 house_screens;  // how bright each room's is
global uniform vec3 house_fringe;
global uniform float house_lamp_level;
global uniform vec4 house_doll;  // where the dollhouse stands, in metres, and how bright its bathroom is; 0 without one
global uniform vec4 house_doll_pull;  // how far she has pulled a room out of it, and which: 1 the kitchen, 2 the bathroom
global uniform vec3 house_doll_tv;  // light of its little television

// Kitchen, bedroom, hallway, living room, bathroom: the same as HouseLight.ROOMS.
const int K_ROOMS = 5;
// The air of a room: probes outside it belong to its neighbours.
const vec3 K_LOW[K_ROOMS] = vec3[](vec3(-39.0, 1.0, -29.0), vec3(-57.0, 1.0, 33.0), vec3(17.0, 1.0, 33.0), vec3(43.0, 1.0, 33.0), vec3(43.0, 1.0, -13.0));
const vec3 K_HIGH[K_ROOMS] = vec3[](vec3(39.0, 49.0, 29.0), vec3(13.0, 49.0, 91.0), vec3(37.0, 49.0, 91.0), vec3(107.0, 49.0, 91.0), vec3(83.0, 49.0, 29.0));
// Of its window: which way it runs, which way it faces (and how far off it lies), its middle
// and half its size, where its bars cross, and how light comes in: sideways, and down.
const vec3 K_ALONG[K_ROOMS] = vec3[](vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, 1.0), vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, 1.0), vec3(1.0, 0.0, 0.0));
const vec4 K_INWARD[K_ROOMS] = vec4[](vec4(0.0, 0.0, 1.0, 29.4), vec4(1.0, 0.0, 0.0, 57.3), vec4(0.0, 0.0, -1.0, 91.6), vec4(-1.0, 0.0, 0.0, 108.2), vec4(0.0, 0.0, 1.0, 13.6));
const vec4 K_PANE[K_ROOMS] = vec4[](vec4(-20.0, 33.2, 9.4, 7.3), vec4(62.0, 31.0, 9.9, 8.4), vec4(27.5, 45.6, 5.8, 2.0), vec4(60.0, 22.2, 12.9, 15.9), vec4(63.5, 38.0, 4.4, 4.4));
const vec2 K_BARS[K_ROOMS] = vec2[](vec2(-20.0, 34.0), vec2(62.0, 31.0), vec2(27.5, 99.0), vec2(60.0, 30.0), vec2(63.5, 99.0));
const vec2 K_FALL[K_ROOMS] = vec2[](vec2(0.22, -0.8), vec2(0.12, -0.62), vec2(0.1, -0.95), vec2(-0.12, -0.75), vec2(0.15, -1.3));
const vec2 K_RISE = vec2(0.12, 0.62);  // neon light, up to the ceiling
// The lamp, and how high its shade lets light out: far below zero for a bare one.
const vec4 K_LAMP[K_ROOMS] = vec4[](vec4(12.0, 32.4, 10.0, 0.09), vec4(-9.6, 11.8, 86.4, -9.0), vec4(27.5, 48.2, 74.0, -9.0), vec4(64.2, 34.6, 88.0, 0.03), vec4(51.0, 41.0, -12.0, -9.0));
// Something small that glows: fridge, fairy lights, the gap under the living room's door, television.
const vec4 K_SCREEN[K_ROOMS] = vec4[](vec4(35.0, 27.0, -15.5, 30.0), vec4(-22.0, 36.0, 89.5, 90.0), vec4(38.6, 0.8, 62.5, 40.0), vec4(75.0, 16.6, 38.5, 260.0), vec4(0.0, 0.0, 0.0, 1.0));
const vec3 K_SCREEN_LONG[K_ROOMS] = vec3[](vec3(1.0), vec3(0.12, 1.0, 1.0), vec3(1.0, 1.0, 0.35), vec3(0.5, 0.7, 1.0), vec3(1.0));
const vec3 K_SCREEN_TINT[K_ROOMS] = vec3[](vec3(1.0), vec3(6.0, 0.28, 0.6), vec3(1.0, 0.45, 1.1), vec3(1.6, 0.42, 1.25), vec3(0.0));
// Each room its own mood: cosy, pink, nearly black, blue, and cold and too clean.
const vec3 K_SHADE_TINT[K_ROOMS] = vec3[](vec3(1.0), vec3(1.14, 0.9, 1.04), vec3(0.6, 0.62, 0.8), vec3(0.82, 0.88, 1.12), vec3(0.72, 1.12, 1.0));
const vec3 K_LAMP_TINT[K_ROOMS] = vec3[](vec3(1.0), vec3(1.0, 0.6, 0.95), vec3(0.95, 0.85, 1.0), vec3(1.0, 0.92, 0.85), vec3(0.62, 1.12, 1.45));

// The room at `p`, or -1 where the old light stays: in the mouse hole.
int k_room(vec3 p) {
	if (house_on < 0.5) {
		return -1;
	}
	if (p.z < 31.0) {
		return p.x < -40.2 ? -1 : (p.x < 41.0 ? 0 : 4);
	}
	return p.x < 15.0 ? 1 : (p.x < 40.0 ? 2 : 3);
}

// Where light that arrives at `p` came through the window, and from how far.
vec3 k_through(int room, vec3 p, vec2 dir) {
	float far = dot(p, K_INWARD[room].xyz) + K_INWARD[room].w;
	return vec3(vec2(dot(p, K_ALONG[room]), p.y) - dir * far, far);
}

vec3 k_way(int room, vec2 dir) {
	return normalize(K_ALONG[room] * dir.x + vec3(0.0, dir.y, 0.0) + K_INWARD[room].xyz);
}

vec3 k_window(int room) {
	return K_ALONG[room] * K_PANE[room].x + vec3(0.0, K_PANE[room].y, 0.0) - K_INWARD[room].xyz * K_INWARD[room].w;
}

// 1 where light still gets as far as `d`. A cell on the edge of something knows how far light
// gets on both sides of that edge and how much of the cell each side takes: see bake_light.gd.
float k_reach(highp sampler2DArray map, int room, ivec2 cell, float d) {
	highp vec4 t = texelFetch(map, ivec3(clamp(cell, ivec2(0), textureSize(map, 0).xy - 1), room), 0) * 255.0;
	float high = floor(t.g / 16.0 + 0.001);
	float near = (t.r * 16.0 + high) * 0.025;
	float far = ((t.g - high * 16.0) * 256.0 + t.b) * 0.025;
	return d <= near ? 1.0 : (d <= far ? t.a / 255.0 : 0.0);
}

float k_reaches(highp sampler2DArray map, int room, vec2 uv, float d) {
	vec2 at = uv * vec2(textureSize(map, 0).xy) - 0.5;
	if (house_shadows < 1.5) {
		return k_reach(map, room, ivec2(floor(at + 0.5)), d);
	}
	ivec2 c = ivec2(floor(at));
	vec2 f = at - vec2(c);
	return smoothstep(0.1, 0.9, mix(mix(k_reach(map, room, c, d), k_reach(map, room, c + ivec2(1, 0), d), f.x),
		mix(k_reach(map, room, c + ivec2(0, 1), d), k_reach(map, room, c + ivec2(1, 1), d), f.x), f.y));
}

// The panes of the window. Farther away the edges get softer.
float k_panes(int room, vec3 w) {
	vec4 pane = K_PANE[room];
	float e = 0.04 + w.z * 0.004;
	vec2 inner = smoothstep(vec2(0.4 - e), vec2(0.4 + e), abs(w.xy - K_BARS[room]));
	vec2 outer = 1.0 - smoothstep(pane.zw - e, pane.zw + e, abs(w.xy - pane.xy));
	return w.z > 0.0 ? inner.x * inner.y * outer.x * outer.y : 0.0;
}

float k_sunbeam(int room, vec3 p) {
	vec3 w = k_through(room, p, K_FALL[room]);
	float lit = k_panes(room, w);
	if (lit > 0.0) {
		vec4 pane = K_PANE[room];
		lit *= k_reaches(house_beam_map, room, (w.xy - pane.xy) / pane.zw * 0.5 + 0.5, w.z - 0.2);
	}
	return lit;
}

float k_neonbeam(int room, vec3 p) {
	vec3 w = k_through(room, p, K_RISE);
	return k_panes(room, w) * (1.0 - smoothstep(20.0, 62.0, w.z));
}

// All directions, unfolded into a square with straight down in its middle.
vec2 k_fold(vec3 d) {
	d /= abs(d.x) + abs(d.y) + abs(d.z);
	vec2 q = d.y <= 0.0 ? d.xz : (1.0 - abs(d.zx)) * vec2(d.x < 0.0 ? -1.0 : 1.0, d.z < 0.0 ? -1.0 : 1.0);
	return q * 0.5 + 0.5;
}

// Direct light of the lamp at `p`. `turned` is how much the surface faces it, as a cosine: a
// slanting one needs more room between it and what is stored, or it would shade itself.
float k_lamplight(int room, vec3 p, float turned) {
	vec3 d = p - K_LAMP[room].xyz;
	float r = length(d);
	float low = smoothstep(0.02, -0.02, d.y / r + K_LAMP[room].w);  // the shade stops the rest
	if (low <= 0.0 || house_lamp_level <= 0.0 || house_shadows < 0.5) {
		return 0.0;
	}
	return low * k_reaches(house_lamp_map, room, k_fold(d), r - 0.7 - r * 0.01 * min(sqrt(1.0 - turned * turned) / max(turned, 0.01), 6.0)) / (1.0 + r * r / 700.0);
}

vec3 k_lamp_colour(int room) {
	return house_lamp * K_LAMP_TINT[room];
}

vec3 k_glow_colour(int room) {
	return house_screen * K_SCREEN_TINT[room] * (room < 4 ? house_screens[room] : 0.0);
}

// Very bright spots keep some of their colour instead of turning white.
vec3 k_calm(vec3 c) {
	float most = max(c.r, max(c.g, c.b));
	vec3 calm = most > 0.7 ? c * (0.7 + 0.3 * (1.0 - exp(-(most - 0.7) * 1.6))) / most : c;
	return mix(calm, min(c, vec3(1.0)), 0.6);
}

// Everything that arrives from all around, before any direct light.
vec3 k_soft(int room, vec3 p, vec3 n, out vec4 seen) {
	seen = texture(house_probe, (clamp(p + n * 1.1, K_LOW[room], K_HIGH[room]) - vec3(-58.0, 0.0, -30.0)) / vec3(168.0, 50.0, 122.0));
	seen.ba *= seen.ba;
	vec3 c = mix(house_deep, house_shade, smoothstep(0.12, 0.8, seen.r)) * K_SHADE_TINT[room] * (0.94 + 0.1 * n.y);
	float to_window = dot(n, normalize(k_window(room) - p)) * 0.4 + 0.6;
	// Without shadows the lamp lights only softly, or it would shine through the furniture.
	c += house_sky * seen.g * to_window + house_bounce * seen.b + k_lamp_colour(room) * seen.a * (house_shadows < 0.5 ? 1.1 : 0.55);
	vec3 glow = k_glow_colour(room);
	if (dot(glow, vec3(1.0)) > 0.0) {
		vec3 s = (K_SCREEN[room].xyz - p) * K_SCREEN_LONG[room];
		float near = dot(s, s);
		c += glow * max(0.0, dot(n, s * inversesqrt(near + 0.0001)) * 0.6 + 0.4) * seen.r / (1.0 + near / K_SCREEN[room].w);
	}
	return c;
}

// The dollhouse has lamps of its own. Bedroom, toy kitchen, bathroom, living room and attic, in
// metres from the middle of its bedroom floor: the same places as in Dollhouse.
// Of each: its lamp and how fast that fades, its colour, and the dark from below and from above.
const vec4 K_DOLL_LAMP[5] = vec4[](vec4(0.0, 2.85, 0.0, 0.16), vec4(-4.7, 2.35, 0.9, 0.24), vec4(5.85, 2.35, -1.0, 0.2), vec4(2.75, 1.45, -4.45, 0.42), vec4(3.05, 4.75, 0.1, 0.16));
const vec3 K_DOLL_GLOW[5] = vec3[](vec3(1.0, 0.5, 0.62), vec3(1.35, 0.72, 0.28), vec3(0.5, 1.05, 1.1), vec3(1.35, 0.68, 0.36), vec3(0.6, 0.85, 1.4));
const vec3 K_DOLL_UNDER[5] = vec3[](vec3(0.3, 0.2, 0.42), vec3(0.34, 0.2, 0.26), vec3(0.12, 0.28, 0.36), vec3(0.2, 0.07, 0.2), vec3(0.17, 0.13, 0.25));
const vec3 K_DOLL_OVER[5] = vec3[](vec3(0.5, 0.36, 0.56), vec3(0.5, 0.34, 0.34), vec3(0.24, 0.42, 0.46), vec3(0.34, 0.13, 0.27), vec3(0.27, 0.23, 0.42));
// Middle and half size of each, and its window: middle and half size.
const vec3 K_DOLL_MID[5] = vec3[](vec3(0.0, 1.6, 0.0), vec3(-5.0, 1.6, 0.0), vec3(4.72, 1.6, 0.0), vec3(0.0, 1.6, -3.6), vec3(0.0, 4.6, 0.0));
const vec3 K_DOLL_HALF[5] = vec3[](vec3(3.17, 1.6, 2.2), vec3(1.7, 1.6, 2.2), vec3(1.38, 1.6, 2.2), vec3(3.2, 1.6, 1.3), vec3(3.2, 1.3, 2.2));
const vec4 K_DOLL_PANE[3] = vec4[](vec4(0.0, 1.6, 1.4, 0.85), vec4(-5.0, 1.62, 0.8, 0.67), vec4(4.7, 1.7, 0.85, 0.75));

int k_doll_room(vec3 q) {
	if (q.y > 3.3) {
		return abs(q.x) < 3.27 && abs(q.z) < 2.26 && q.y < 6.02 - abs(q.z) * 0.74 ? 4 : -1;
	}
	if (q.y < 0.0) {
		return -1;
	}
	if (abs(q.z) < 2.26) {
		return abs(q.x) < 3.26 ? 0 : (q.x < 0.0 ? (q.x > -6.76 ? 1 : -1) : (q.x < 6.16 ? 2 : -1));
	}
	return q.z < 0.0 && q.z > -4.96 && abs(q.x) < 3.26 ? 3 : -1;
}

// True for whatever is inside the dollhouse, with the light on it.
bool k_doll(vec3 p, vec3 n, out vec3 l) {
	l = vec3(0.0);
	vec3 q = p * house_unit - house_doll.xyz + n * 0.07;
	if (house_doll.w < 0.1 || any(greaterThan(abs(q - vec3(-0.3, 3.6, -1.35)), vec3(11.0, 3.7, 4.9)))) {
		return false;
	}
	int room = k_doll_room(q);
	if (house_doll_pull.w > 0.5) {
		vec3 out_there = q - house_doll_pull.xyz;
		int there = k_doll_room(out_there);
		if (float(there) == floor(house_doll_pull.w + 0.5)) {
			q = out_there;
			room = there;
		} else if (float(room) == floor(house_doll_pull.w + 0.5)) {
			return false;
		}
	}
	if (room < 0) {
		return false;
	}
	l = mix(K_DOLL_UNDER[room], K_DOLL_OVER[room], n.y * 0.5 + 0.5);
	// Darker into the corners, but not all over a wall because it is one.
	vec3 room_left = max(K_DOLL_HALF[room] - abs(q - K_DOLL_MID[room]), vec3(0.0));
	vec3 tight = mix(vec3(0.62), vec3(1.0), smoothstep(vec3(0.0), vec3(0.7), room_left));
	tight = mix(tight, vec3(1.0), abs(n));
	l *= tight.x * tight.y * tight.z;
	vec3 to_lamp = K_DOLL_LAMP[room].xyz - q;
	float far = dot(to_lamp, to_lamp);
	float s = dot(n, to_lamp * inversesqrt(far + 0.0001));
	float power = (room == 2 ? house_doll.w : 1.0) / (1.0 + far * K_DOLL_LAMP[room].w);
	l += K_DOLL_GLOW[room] * power * (0.2 + 0.4 * smoothstep(-0.04, 0.04, s) + 0.4 * smoothstep(0.5, 0.56, s));
	if (room < 3) {
		// The light of the big room falls in through the window, between the bars.
		vec4 pane = K_DOLL_PANE[room];
		vec2 w = q.xy + vec2(0.24, 0.62) * (2.25 - q.z);
		float e = 0.03 + 0.02 * (2.25 - q.z);
		vec2 inside = 1.0 - smoothstep(pane.zw - e, pane.zw + e, abs(w - pane.xy));
		float bar = room == 0 ? abs(fract((w.x + 0.84) / 0.56 + 0.5) - 0.5) * 0.56 : abs(fract((w.x - pane.x) / (pane.z * 0.5) + 0.5) - 0.5) * pane.z * 0.5;
		float open = inside.x * inside.y * smoothstep(0.03 - e * 0.4, 0.03 + e, bar);
		l += (house_sun * 0.75 + house_sky * 0.35 + house_lamp * 0.25) * open * smoothstep(0.02, 0.35, dot(n, vec3(0.2, 0.52, 0.83)));
		l += (house_sky * 0.35 + house_shade * 0.12) * (0.5 + 0.5 * n.z) / (1.0 + dot(q - vec3(pane.xy, 2.25), q - vec3(pane.xy, 2.25)) * 0.35);
	} else if (room == 3) {
		// Little lamps over the pictures, and whatever is on.
		vec3 wall = K_DOLL_HALF[3] - abs(q - K_DOLL_MID[3]);
		float at_wall = 1.0 - smoothstep(0.0, 0.5, min(wall.x, wall.z));
		l += vec3(0.5, 0.38, 0.27) * at_wall * (1.0 - smoothstep(0.35, 1.1, abs(q.y - 1.75))) * (1.0 - abs(n.y));
		vec3 d = vec3(-2.0, 0.62, -2.95) - q;
		float near = dot(d, d);
		l += house_doll_tv * (0.35 + 0.65 * smoothstep(-0.1, 0.5, dot(n, d * inversesqrt(near + 0.0001)))) * smoothstep(-0.3, 0.3, d.z) / (1.0 + near * 0.55);
	}
	return true;
}

// Light on loose things, in the three tones they had already.
vec3 k_loose(int room, vec3 p, vec3 n) {
	vec3 in_doll;
	if (k_doll(p, n, in_doll)) {
		return in_doll;
	}
	vec4 seen;
	vec3 l = k_soft(room, p, n, seen);
	vec3 to_lamp = normalize(K_LAMP[room].xyz - p);
	vec3 fall = k_way(room, K_FALL[room]);
	vec3 from = house_lamp_level > 0.5 ? to_lamp : normalize(vec3(-fall.x, 0.9, -fall.z));
	float s = dot(n, from);
	l *= 0.72 + 0.2 * smoothstep(-0.02, 0.02, s) + 0.22 * smoothstep(0.5, 0.54, s);
	float slope = dot(n, -fall);
	if (slope > 0.0) {
		l += house_sun * k_sunbeam(room, p) * smoothstep(0.0, 0.1, slope);
	}
	if (house_lamp_level > 0.0) {
		l += k_lamp_colour(room) * k_lamplight(room, p, clamp(dot(n, to_lamp), 0.0, 1.0)) * smoothstep(0.0, 0.06, dot(n, to_lamp));
	}
	return l;
}
