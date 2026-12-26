// The light of the house, shared by everything that can stand in it. See scripts/house_light.gd.
// Places are in layout units, directions in the world.
//
// Every pixel you see goes through this, twice, 72 times a second, so:
// - What belongs to a room is looked up for each point of a mesh and handed on in the r_ values,
//   or, if K_HERE is defined as the number of a room, put in as the shader is made.
//   Looking into the tables below for each pixel is what the headset can't keep up with.
// - The shaders are unshaded. The light of the engine only counted in the mouse hole, and there
//   it is worked out by K_OLD, from the k_band() of each shader.
// - What includes this calls K_ROOM_VERTEX or K_LOOSE_VERTEX in vertex(). Defining K_SURFACE
//   first adds what surfaces of the house need, which work out their soft light for each pixel.
//   Loose things are small or have many points: theirs is worked out for each point.
//   K_IN_DOLL is for the walls and furniture of the dollhouse, loose things with big surfaces.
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
// The light in the mouse hole, and everywhere else while house_on is 0: from all around, from
// one side, and from the lamp in there, with where it hangs.
global uniform vec3 house_old_soft;
global uniform vec3 house_old_sun;
global uniform vec3 house_old_way;
global uniform vec3 house_bulb;
global uniform vec3 house_bulb_at;
global uniform vec3 house_den_tv;  // light of the television in the mouse hole
global uniform vec3 house_den_tv_at;
// And of whatever neon you have put up in there, gathered into two lights.
global uniform vec3 house_glow_a;
global uniform vec3 house_glow_a_at;
global uniform vec3 house_glow_b;
global uniform vec3 house_glow_b_at;
// The haze: its colour, and in w how thick it is. The haze of the engine reckons with much
// more, so what includes this is fog_disabled and ends with K_HAZE. Colours are as bright here
// as on a screen, but light adds up by its real strength, which is close to their square.
global uniform vec4 house_haze;
#define K_HAZE(c) sqrt(mix(house_haze.rgb * house_haze.rgb, (c) * (c), exp(-length(VERTEX) * house_haze.w)))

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

// Of the room a point is in. Graphics chips only hand on so many values from the points of a
// mesh to its pixels, and nobody knows it before the house turns black: keep them few and full.
#ifdef K_HERE
// Everything is in one room, so all of this is known before the game starts.
#define r_room float(K_HERE)
#define r_lamp K_LAMP[K_HERE]
#define r_inward K_INWARD[K_HERE]
#define r_pane K_PANE[K_HERE]
#define r_bars vec4(K_BARS[K_HERE], K_FALL[K_HERE])
#define r_lamp_light k_lamp_colour(K_HERE)
#define r_low K_LOW[K_HERE]
#define r_high K_HIGH[K_HERE]
#define r_tint K_SHADE_TINT[K_HERE]
#define r_glow k_glow_colour(K_HERE)
#define r_screen K_SCREEN[K_HERE]
#define r_long K_SCREEN_LONG[K_HERE]
#else
// Flat, because a triangle can't be in two rooms.
varying flat vec4 r_lamp;
varying flat vec4 r_inward;
varying flat vec4 r_pane;
varying flat vec4 r_bars;  // and in zw how light falls in
varying flat vec4 r_lit;
#define r_lamp_light r_lit.rgb
#define r_room r_lit.w  // -1 for the old light
#ifdef K_SURFACE
varying flat vec4 r_low_;
varying flat vec4 r_high_;
varying flat vec4 r_glow_;
varying flat vec4 r_screen;
varying flat vec3 r_long;
#define r_low r_low_.xyz
#define r_high r_high_.xyz
#define r_glow r_glow_.rgb
#define r_tint vec3(r_low_.w, r_high_.w, r_glow_.w)
#define K_ROOM_MORE(k) r_low_ = vec4(K_LOW[k], K_SHADE_TINT[k].r); r_high_ = vec4(K_HIGH[k], K_SHADE_TINT[k].g); r_glow_ = vec4(k_glow_colour(k), K_SHADE_TINT[k].b); r_screen = K_SCREEN[k]; r_long = K_SCREEN_LONG[k];
#else
varying vec4 l_soft_;
varying vec3 l_key;  // where the light it is shaded by comes from
varying vec3 l_step;  // light that falls off in steps, of a lamp in the dollhouse
#define l_soft l_soft_.rgb  // from all around
#define l_doll l_soft_.w  // 1 inside the dollhouse
#define K_ROOM_MORE(k)
#endif
#endif
// Which way light falls in, and where the middle of the window is.
#define r_way normalize(k_along() * r_bars.z + vec3(0.0, r_bars.w, 0.0) + r_inward.xyz)
#define r_window (k_along() * r_pane.x + vec3(0.0, r_pane.y, 0.0) - r_inward.xyz * r_inward.w)
#ifdef K_IN_DOLL
#define K_DOLL_POINT(p, n, q) -1
#else
#define K_DOLL_POINT(p, n, q) k_doll_at(p, n, q)
#endif
#define K_ROOM_VERTEX(room) { int k_i = max(room, 0); r_lamp = K_LAMP[k_i]; r_inward = K_INWARD[k_i]; r_pane = K_PANE[k_i]; r_bars = vec4(K_BARS[k_i], K_FALL[k_i]); r_lit = vec4(k_lamp_colour(k_i), float(room)); K_ROOM_MORE(k_i) }
// `p` is the place, `n` which way it faces, and `soft_n` which way it faces for soft light.
#define K_LOOSE_VERTEX(p, n, soft_n) { int k_r = k_room(p); K_ROOM_VERTEX(k_r) l_doll = 0.0; l_soft = vec3(1.0); l_step = vec3(0.0); l_key = vec3(0.0, 1.0, 0.0); if (k_r >= 0) { vec3 k_q; int k_d = K_DOLL_POINT(p, n, k_q); if (k_d >= 0) { l_doll = 1.0; l_soft = k_doll_soft(k_d, k_q, n); l_step = k_doll_lamp(k_d, k_q, l_key); } else { l_soft = k_soft_at(k_r, p, soft_n); l_key = house_lamp_level > 0.5 ? K_LAMP[k_r].xyz - p : k_slant(k_r); } } }

// Toward the light of day, but steeper than it falls, for a soft edge of light on top.
vec3 k_slant(int room) {
	vec3 way = normalize(K_ALONG[room] * K_FALL[room].x + vec3(0.0, K_FALL[room].y, 0.0) + K_INWARD[room].xyz);
	return vec3(-way.x, 0.9, -way.z);
}

vec3 k_window(int room) {
	return K_ALONG[room] * K_PANE[room].x + vec3(0.0, K_PANE[room].y, 0.0) - K_INWARD[room].xyz * K_INWARD[room].w;
}

vec3 k_lamp_colour(int room) {
	return house_lamp * K_LAMP_TINT[room];
}

vec3 k_glow_colour(int room) {
	return house_screen * K_SCREEN_TINT[room] * (room < 4 ? house_screens[room] : 0.0);
}

// Which way the window of this room runs.
vec3 k_along() {
	return vec3(abs(r_inward.z), 0.0, abs(r_inward.x));
}

// Where light that arrives at `p` came through the window, and from how far.
vec3 k_through(vec3 p, vec2 dir) {
	float far = dot(p, r_inward.xyz) + r_inward.w;
	return vec3(vec2(dot(p, k_along()), p.y) - dir * far, far);
}

const int K_CELLS = 1024;  // of a map, along each side: the same as in bake_light.gd

// 1 where light still gets as far as `d`. A cell on the edge of something knows how far light
// gets on both sides of that edge and how much of the cell each side takes: see bake_light.gd.
float k_reaches(highp sampler2DArray map, vec2 uv, highp float d) {
	highp vec2 at = uv * float(K_CELLS) - 0.5;
	int layer = int(r_room);
	if (house_shadows < 1.5) {
		highp vec4 t = texelFetch(map, ivec3(clamp(ivec2(floor(at + 0.5)), ivec2(0), ivec2(K_CELLS - 1)), layer), 0) * 255.0;
		highp float high = floor(t.g / 16.0 + 0.001);
		return d <= (t.r * 16.0 + high) * 0.025 ? 1.0 : (d <= ((t.g - high * 16.0) * 256.0 + t.b) * 0.025 ? t.a / 255.0 : 0.0);
	}
	ivec2 c = clamp(ivec2(floor(at)), ivec2(0), ivec2(K_CELLS - 2));
	vec2 f = clamp(at - vec2(c), 0.0, 1.0);
	// Four cells at once, one in each column.
	highp mat4 t = transpose(mat4(texelFetch(map, ivec3(c, layer), 0), texelFetch(map, ivec3(c + ivec2(1, 0), layer), 0),
		texelFetch(map, ivec3(c + ivec2(0, 1), layer), 0), texelFetch(map, ivec3(c + ivec2(1, 1), layer), 0)));
	highp vec4 g = t[1] * 255.0;
	highp vec4 high = floor(g / 16.0 + 0.001);
	highp vec4 near = (t[0] * 4080.0 + high) * 0.025;
	highp vec4 far = ((g - high * 16.0) * 256.0 + t[2] * 255.0) * 0.025;
	vec4 lit = mix(t[3] * step(vec4(d), far), vec4(1.0), step(vec4(d), near));
	vec2 row = mix(lit.xz, lit.yw, f.x);
	return smoothstep(0.1, 0.9, mix(row.x, row.y, f.y));
}

// The panes of the window. Farther away the edges get softer.
float k_panes(vec3 w) {
	float e = 0.04 + w.z * 0.004;
	vec2 inner = smoothstep(vec2(0.4 - e), vec2(0.4 + e), abs(w.xy - r_bars.xy));
	vec2 outer = 1.0 - smoothstep(r_pane.zw - e, r_pane.zw + e, abs(w.xy - r_pane.xy));
	return w.z > 0.0 ? inner.x * inner.y * outer.x * outer.y : 0.0;
}

float k_sunbeam(vec3 p) {
	vec3 w = k_through(p, r_bars.zw);
	float lit = k_panes(w);
	if (lit > 0.0) {
		lit *= k_reaches(house_beam_map, (w.xy - r_pane.xy) / r_pane.zw * 0.5 + 0.5, w.z - 0.2);
	}
	return lit;
}

float k_neonbeam(vec3 p) {
	vec3 w = k_through(p, K_RISE);
	return k_panes(w) * (1.0 - smoothstep(20.0, 62.0, w.z));
}

// All directions, unfolded into a square with straight down in its middle.
vec2 k_fold(vec3 d) {
	d /= abs(d.x) + abs(d.y) + abs(d.z);
	vec2 q = d.y <= 0.0 ? d.xz : (1.0 - abs(d.zx)) * vec2(d.x < 0.0 ? -1.0 : 1.0, d.z < 0.0 ? -1.0 : 1.0);
	return q * 0.5 + 0.5;
}

// Direct light of the lamp at `p`. `turned` is how much the surface faces it, as a cosine: a
// slanting one needs more room between it and what is stored, or it would shade itself.
float k_lamplight(vec3 p, float turned) {
	if (house_lamp_level <= 0.0 || house_shadows < 0.5) {
		return 0.0;
	}
	vec3 d = p - r_lamp.xyz;
	float r = length(d);
	float low = smoothstep(0.02, -0.02, d.y / r + r_lamp.w);  // the shade stops the rest
	if (low <= 0.0) {
		return 0.0;
	}
	return low * k_reaches(house_lamp_map, k_fold(d), r - 0.7 - r * 0.01 * min(sqrt(1.0 - turned * turned) / max(turned, 0.01), 6.0)) / (1.0 + r * r / 700.0);
}

// Very bright spots keep some of their colour instead of turning white.
vec3 k_calm(vec3 c) {
	float most = max(c.r, max(c.g, c.b));
	vec3 calm = most > 0.7 ? c * (0.7 + 0.3 * (1.0 - exp(-(most - 0.7) * 1.6))) / most : c;
	return mix(calm, min(c, vec3(1.0)), 0.6);
}

// How open a place is, how much window it sees, and light thrown back by the sunny patch and
// by what the lamp lights.
vec4 k_seen(vec3 p, vec3 low, vec3 high) {
	vec4 seen = textureLod(house_probe, (clamp(p, low, high) - vec3(-58.0, 0.0, -30.0)) / vec3(168.0, 50.0, 122.0), 0.0);
	seen.ba *= seen.ba;
	return seen;
}

// Everything that arrives from all around, before any direct light. `to_screen` is in the
// proportions of what glows there, and `fades` how far that reaches.
vec3 k_soft(vec4 seen, vec3 n, vec3 tint, vec3 to_window, vec3 lamp, vec3 glow, vec3 to_screen, float fades) {
	vec3 c = mix(house_deep, house_shade, smoothstep(0.12, 0.8, seen.r)) * tint * (0.94 + 0.1 * n.y);
	// Without shadows the lamp lights only softly, or it would shine through the furniture.
	c += house_sky * seen.g * (dot(n, normalize(to_window)) * 0.4 + 0.6) + house_bounce * seen.b + lamp * seen.a * (house_shadows < 0.5 ? 1.1 : 0.55);
	if (glow.r + glow.g + glow.b > 0.0) {
		float near = dot(to_screen, to_screen);
		c += glow * max(0.0, dot(n, to_screen * inversesqrt(near + 0.0001)) * 0.6 + 0.4) * seen.r / (1.0 + near / fades);
	}
	return c;
}

// The same for one point of a loose thing.
vec3 k_soft_at(int room, vec3 p, vec3 n) {
	return k_soft(k_seen(p + n * 1.1, K_LOW[room], K_HIGH[room]), n, K_SHADE_TINT[room], k_window(room) - p,
		k_lamp_colour(room), k_glow_colour(room), (K_SCREEN[room].xyz - p) * K_SCREEN_LONG[room], K_SCREEN[room].w);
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

// Which room of the dollhouse this is in, or -1, and where in there.
int k_doll_at(vec3 p, vec3 n, out vec3 q) {
	q = p * house_unit - house_doll.xyz + n * 0.07;
	if (house_doll.w < 0.1 || any(greaterThan(abs(q - vec3(-0.3, 3.6, -1.35)), vec3(11.0, 3.7, 4.9)))) {
		return -1;
	}
	int room = k_doll_room(q);
	if (house_doll_pull.w > 0.5) {
		vec3 out_there = q - house_doll_pull.xyz;
		int there = k_doll_room(out_there);
		if (float(there) == floor(house_doll_pull.w + 0.5)) {
			q = out_there;
			return there;
		}
		if (float(room) == floor(house_doll_pull.w + 0.5)) {
			return -1;
		}
	}
	return room;
}

// The light of its lamp, and the way there.
vec3 k_doll_lamp(int room, vec3 q, out vec3 to_lamp) {
	to_lamp = K_DOLL_LAMP[room].xyz - q;
	return K_DOLL_GLOW[room] * (room == 2 ? house_doll.w : 1.0) / (1.0 + dot(to_lamp, to_lamp) * K_DOLL_LAMP[room].w);
}

// Everything but the light of its lamp.
vec3 k_doll_soft(int room, vec3 q, vec3 n) {
	vec3 l = mix(K_DOLL_UNDER[room], K_DOLL_OVER[room], n.y * 0.5 + 0.5);
	// Darker into the corners, but not all over a wall because it is one.
	vec3 room_left = max(K_DOLL_HALF[room] - abs(q - K_DOLL_MID[room]), vec3(0.0));
	vec3 tight = mix(vec3(0.62), vec3(1.0), smoothstep(vec3(0.0), vec3(0.7), room_left));
	tight = mix(tight, vec3(1.0), abs(n));
	l *= tight.x * tight.y * tight.z;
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
	return l;
}

#if defined(K_SURFACE) || defined(K_IN_DOLL)
// The light inside the dollhouse, or false outside it.
bool k_doll(vec3 p, vec3 n, out vec3 l) {
	vec3 q;
	int room = k_doll_at(p, n, q);
	l = vec3(0.0);
	if (room < 0) {
		return false;
	}
	vec3 to_lamp;
	vec3 lamp = k_doll_lamp(room, q, to_lamp);
	float s = dot(n, normalize(to_lamp));
	l = k_doll_soft(room, q, n) + lamp * (0.2 + 0.4 * smoothstep(-0.04, 0.04, s) + 0.4 * smoothstep(0.5, 0.56, s));
	return true;
}
#endif

#ifndef K_SURFACE
// Light on loose things, in the three tones they had already. Only where r_room is not -1.
vec3 k_loose(vec3 p, vec3 n) {
#ifdef K_IN_DOLL
	vec3 in_doll;
	if (k_doll(p, n, in_doll)) {
		return in_doll;
	}
#endif
	float s = dot(n, normalize(l_key));
	float lit = smoothstep(-0.02, 0.02, s);
	float bright = smoothstep(0.5, 0.54, s);
	if (l_doll > 0.5) {
		return l_soft + l_step * (0.2 + 0.4 * lit + 0.4 * bright);
	}
	vec3 l = l_soft * (0.72 + 0.2 * lit + 0.22 * bright);
	float slope = -dot(n, r_way);
	if (slope > 0.0) {
		l += house_sun * k_sunbeam(p) * smoothstep(0.0, 0.1, slope);
	}
	if (house_lamp_level > 0.0) {
		float turned = dot(n, normalize(r_lamp.xyz - p));
		if (turned > 0.0) {
			l += r_lamp_light * k_lamplight(p, turned) * smoothstep(0.0, 0.06, turned);
		}
	}
	return l;
}
#endif

// From the real strength of light to how bright it makes a colour on the screen.
vec3 k_as_seen(vec3 light) {
	return pow(light, vec3(0.4545));
}

// What the television in the mouse hole throws into the room.
vec3 k_glow(vec3 light, vec3 at, vec3 p, vec3 n) {
	vec3 to_it = (at - p) * house_unit;
	float near = clamp(1.0 - length(to_it) / 9.5, 0.0, 1.0);
	return light * near * near * (0.45 + 0.55 * smoothstep(-0.2, 0.5, dot(n, normalize(to_it))));
}

vec3 k_den_tv(vec3 p, vec3 n) {
	vec3 to_it = (house_den_tv_at - p) * house_unit;
	float near = clamp(1.0 - length(to_it) / 8.0, 0.0, 1.0);
	return house_den_tv * near * near * (0.35 + 0.65 * smoothstep(-0.1, 0.5, dot(n, normalize(to_it))))
		+ k_glow(house_glow_a, house_glow_a_at, p, n) + k_glow(house_glow_b, house_glow_b_at, p, n);
}

// The old light, for a shader with a k_band(): how bright it is by how much it faces the light.
float k_bulb_reach(vec3 p) {
	float d = distance(p, house_bulb_at) * house_unit;
	float n = d / 9.0;
	n = max(1.0 - n * n * n * n, 0.0);
	return n * n / max(d, 0.0001);
}
#define K_OLD(p, n) k_as_seen(house_old_soft + house_old_sun * k_band(dot(n, house_old_way)) + house_bulb * k_bulb_reach(p) * k_band(dot(n, normalize(house_bulb_at - (p)))) + k_den_tv(p, n))
