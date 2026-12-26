// Surfaces of the house. One pass, one noise texture, no real-time shadows: the
// floor reads its shadows and sunlight from a small map made when the room is built.
// They come as three shaders, so that the walls and furniture that fill your view carry
// nothing they don't need:
// room.gdshader works anywhere and may move: doors, the dollhouse and what is in it.
// room_0.gdshader to room_4.gdshader (K_HERE) are for what stands still in one room.
// room_old.gdshader (K_OLD_ONLY) is for the mouse hole, and the house in its old light.
#ifndef K_OLD_ONLY
#define K_SURFACE
#endif
#include "house_light.gdshaderinc"

// KIND: 0 paint, 1 wood, 2 tiles, 3 metal, 4 cloth, 5 paper,
// 6 colours from a picture, with a weave where UV2.x is 1.
uniform int kind = 0;
uniform vec3 color : source_color = vec3(1.0);
uniform vec3 second : source_color = vec3(1.0);
uniform float size = 0.0;  // of a tile or stripe, in layout units
uniform float unit = 2.85;  // one layout unit in metres
uniform float grounded = 0.0;  // 1 for the floor itself
uniform vec2 half_room = vec2(40.0, 30.0);  // layout units
uniform vec2 room_middle = vec2(0.0);
uniform float sun = 1.0;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground : filter_linear, repeat_disable;
uniform vec3 half_shadow : source_color = vec3(0.85, 0.8, 0.93);
uniform vec3 deep_shadow : source_color = vec3(0.68, 0.6, 0.82);

// Her outline as the light sees it, and where that picture lies in the world.
global uniform sampler2D house_her_map : filter_linear, repeat_disable;
global uniform highp mat4 house_her_view;
global uniform vec4 house_her_side;
global uniform vec2 house_her_on;  // in sunbeams, in lamplight
global uniform mat4 house_feet;
global uniform float house_her_room;

varying vec4 place_;
varying vec3 upward;
#define place place_.xyz
#define corner place_.w

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / unit;
	upward = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	corner = UV2.x;
#if !defined(K_OLD_ONLY) && !defined(K_HERE)
	// Of a door between two rooms, each side is lit by its own.
	int here = k_room(place + upward * 0.8);
	K_ROOM_VERTEX(here)
#endif
}

#ifndef K_OLD_ONLY

// 1 where she stands between the light and this spot.
float her_shadow(vec3 p) {
	if (dot(p, house_her_side.xyz) < house_her_side.w) {
		return 0.0;
	}
	vec4 q = house_her_view * vec4(p * unit, 1.0);
	vec2 uv = q.xy / q.w * vec2(0.5, -0.5) + 0.5;
	if (q.w <= 0.0 || any(lessThan(uv, vec2(0.005))) || any(greaterThan(uv, vec2(0.995)))) {
		return 0.0;
	}
	return smoothstep(0.3, 0.7, texture(house_her_map, uv).a);
}

vec3 house_look(vec3 c, float shine, vec3 to_eye, float ground_shade) {
	vec3 n = normalize(upward);
#ifndef K_HERE
	vec3 in_doll;
	if (k_doll(place, n, in_doll)) {
		return k_calm(c * in_doll);
	}
#endif
	vec3 l = k_soft(k_seen(place + n * 1.1, r_low, r_high), n, r_tint, r_window - place, r_lamp_light, r_glow, (r_screen.xyz - place) * r_long, r_screen.w);
	if (grounded > 0.5) {
		l *= mix(vec3(0.62, 0.52, 0.8), vec3(1.0), ground_shade);
		// Where her feet touch the floor.
		for (int i = 0; i < 2; i++) {
			vec4 f = house_feet[i];
			vec2 d = place.xz - f.xz;
			l *= 1.0 - 0.55 * f.w * smoothstep(3.6, 0.8, length(d)) * smoothstep(5.0, 0.0, f.y);
		}
	}
	bool with_her = abs(r_room - house_her_room) < 0.5;
	float slope = -dot(n, r_way);
	float sunlit = 0.0;
	if (slope > 0.02) {
		float s = k_sunbeam(place);
		if (s > 0.0) {
			if (with_her && house_her_on.x > 0.0) {
				s *= 1.0 - her_shadow(place);
			}
			sunlit = s;
			l += house_sun * s * (0.45 + 0.55 * smoothstep(0.0, 0.6, slope)) + house_fringe * s * (1.0 - s) * 4.0;
		}
	}
	// Neon light goes up, so only what faces down or away from the window gets any.
	if (house_neon.r + house_neon.g + house_neon.b > 0.0 && dot(n, k_along() * K_RISE.x + vec3(0.0, K_RISE.y, 0.0) + r_inward.xyz) < -0.024) {
		l += house_neon * k_neonbeam(place) * 0.8;
	}
	float by_lamp = 0.0;
	vec3 to_lamp = vec3(0.0);
	if (house_lamp_level > 0.0) {
		to_lamp = normalize(r_lamp.xyz - place);
		float turned = dot(n, to_lamp);
		if (turned > 0.0) {
			by_lamp = k_lamplight(place + n * 0.3, min(turned, 1.0));
			if (by_lamp > 0.0 && with_her && house_her_on.y > 0.0) {
				by_lamp *= 1.0 - her_shadow(place);
			}
			l += r_lamp_light * by_lamp * smoothstep(0.0, 0.12, turned) * (0.45 + 0.55 * turned);
		}
	}
	// A little of a strong light keeps its own colour, whatever it falls on.
	vec3 out_ = c * l + house_sun * sunlit * 0.13;
	// Glossy things mirror the window and the lamp. Both are found by a sum, not by a reflection.
	if (shine > 0.0) {
		vec3 r = reflect(-to_eye, n);
		float graze = 1.0 - max(0.0, dot(n, to_eye));
		graze = shine * (0.12 + 0.88 * graze * graze * graze);
		float toward = -dot(r, r_inward.xyz);
		if (toward > 0.05) {
			vec3 w = k_through(place, vec2(0.0));
			float t = w.z / toward;
			w.xy += vec2(dot(r, k_along()), r.y) * t;
			float e = 0.5 + t * 0.03;
			vec2 pane = 1.0 - smoothstep(r_pane.zw - e, r_pane.zw + e, abs(w.xy - r_pane.xy));
			float open = pane.x * pane.y;
			if (r_room < 0.5 && place.z > -18.0) {
				// The worktop is in the way of the lower half.
				open *= smoothstep(17.0, 19.0, place.y + r.y * (place.z + 18.0) / toward);
			} else if (abs(r_room - 1.0) < 0.5 && open > 0.0) {
				// Her bed hides it from most of the floor.
				open *= smoothstep(0.35, 0.6, textureLod(house_probe, (place + vec3(58.0, 1.0, 30.0)) / vec3(168.0, 50.0, 122.0), 0.0).g);
			}
			out_ += (house_sky + house_sun * 0.45) * open * graze;
		}
		if (by_lamp > 0.0) {
			out_ += r_lamp_light * smoothstep(0.985, 0.995, dot(r, to_lamp)) * graze * step(0.01, by_lamp);
		}
	}
	return k_calm(out_);
}
#endif

#ifndef K_HERE
vec3 k_band(float turned) {
	float wrap = turned * 0.5 + 0.5;
	return mix(mix(deep_shadow, half_shadow, smoothstep(0.42, 0.46, wrap)), vec3(1.0), smoothstep(0.7, 0.74, wrap));
}

// What it looks like without the light of the house.
vec3 old_look(vec3 c, float sheen, float graze) {
	if (grounded > 0.5) {
		vec3 map = texture(ground, (place.xz - room_middle + half_room) / (2.0 * half_room)).rgb;
		c *= mix(vec3(0.5, 0.42, 0.66), vec3(1.0), map.r);
		c += c * vec3(0.4, 0.28, 0.08) * smoothstep(0.35, 0.65, map.g) * sun;
	} else {
		// Everything gets a little darker and cooler toward the floor.
		c *= mix(vec3(0.7, 0.63, 0.8), vec3(1.0), smoothstep(0.0, 9.0, place.y));
	}
	c += sheen * graze * graze * graze * vec3(1.0, 0.96, 0.9) * (0.5 + 0.5 * sun);
	return c * K_OLD(place, normalize(upward));
}
#endif

void fragment() {
	vec3 c = color;
	vec3 facing = abs(upward);
	// Lay the pattern flat on whichever way the surface faces.
	vec2 q = facing.y > 0.7 ? place.xz : (facing.x > facing.z ? place.zy : place.xy);
	float broad = texture(noise, q * 0.02).r;
	float sheen = 0.0;
	if (kind == 1) {
		vec2 along = facing.y > 0.7 ? q : q.yx;
		float grain = texture(noise, along * vec2(0.025, 0.6)).r;
		float lines = texture(noise, along * vec2(0.012, 0.17)).r;
		c = mix(c, second, smoothstep(0.42, 0.62, lines) * 0.4);
		c *= 0.93 + 0.14 * smoothstep(0.35, 0.65, grain);
	} else if (kind == 2) {
		vec2 cell = floor(q / size + 0.001);
		vec2 f = abs(fract(q / size + 0.001) - 0.5) * size;
		float to_edge = size * 0.5 - max(f.x, f.y);
		float blur = max(fwidth(to_edge), 0.004);
		c = mod(cell.x + cell.y, 2.0) < 1.0 ? color : second;
		c *= 0.96 + 0.08 * fract(sin(dot(cell, vec2(12.99, 78.23))) * 437.5);
		// Each tile has a soft bright border before the grout begins.
		c *= 1.0 + 0.07 * (1.0 - smoothstep(0.12, 0.2, to_edge));
		float speck = texture(noise, q * 1.7).r;
		float fine = texture(noise, q * 0.31).r;
		c *= 1.0 - 0.05 * smoothstep(0.62, 0.7, speck) - 0.02 * smoothstep(0.55, 0.65, fine);
		float scratch = texture(noise, vec2(q.x + q.y, q.x - q.y) * vec2(0.045, 1.1)).r;
		c *= 1.0 + 0.07 * smoothstep(0.7, 0.74, scratch);
		c = mix(c * vec3(0.58, 0.5, 0.55), c, smoothstep(0.05 - blur, 0.05 + blur, to_edge));
		sheen = 0.16;
	} else if (kind == 3) {
		vec3 r = reflect(-VIEW, normalize(NORMAL));
		float band = smoothstep(0.05, 0.12, r.y) * smoothstep(0.6, 0.52, r.y) + smoothstep(0.78, 0.84, r.y);
		c *= mix(0.78, 1.12, clamp(band, 0.0, 1.0)) * (0.96 + 0.08 * texture(noise, q * vec2(0.03, 2.0)).r);
	} else if (kind == 4) {
		if (size > 0.0) {
			vec2 s = step(0.5, fract(q / (size * 2.0)));
			c = mix(color, second, 0.5 * (s.x + s.y));
		}
		vec2 thread = sin(q * 60.0);
		float near = 1.0 - smoothstep(0.02, 0.06, max(fwidth(q.x), fwidth(q.y)));
		c *= 1.0 + 0.1 * thread.x * thread.y * near;
	} else if (kind == 5) {
		if (size > 0.0) {
			c = fract((q.x + q.y) / size) < 0.35 ? second : color;
		}
		c *= 0.95 + 0.1 * texture(noise, q * 2.3).r;
	} else if (kind == 6) {
		c = texture(picture, UV).rgb;
		vec2 thread = sin(q * 60.0);
		float near = 1.0 - smoothstep(0.02, 0.06, max(fwidth(q.x), fwidth(q.y)));
		c *= 1.0 + 0.1 * thread.x * thread.y * near * corner;
	}
	c *= 0.98 + 0.04 * broad;
	if (kind != 6) {
		c *= 1.0 + 0.16 * corner;
	}
#ifndef K_OLD_ONLY
#ifndef K_HERE
	if (r_room < 0.0) {
		ALBEDO = old_look(c, sheen, 1.0 - max(0.0, dot(normalize(NORMAL), VIEW)));
	} else
#endif
	{
		float shine = kind == 2 ? (grounded > 0.5 ? 0.75 : 0.5) : (kind == 3 ? 0.45 : (kind == 1 ? 0.12 : 0.0));
		float ground_shade = grounded > 0.5 ? texture(ground, (place.xz - room_middle + half_room) / (2.0 * half_room)).r : 1.0;
		ALBEDO = house_look(c, shine, normalize(CAMERA_POSITION_WORLD - place * unit), ground_shade);
	}
#else
	ALBEDO = old_look(c, sheen, 1.0 - max(0.0, dot(normalize(NORMAL), VIEW)));
#endif
	ALBEDO = K_HAZE(ALBEDO);
}
