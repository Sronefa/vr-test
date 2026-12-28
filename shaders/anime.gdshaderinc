#include "house_light.gdshaderinc"
#include "parted.gdshaderinc"

// The look of recent anime games in one cheap pass: three flat tones with coloured
// shadows, a clean face, a ring of light on the hair, painted metal and a bright rim.
// Two shaders use this: anime.gdshader, and anime_sole.gdshader (K_SOLE) for skin with feet.
// KIND: 0 cloth, 1 skin, 2 face, 3 hair, 4 metal, 5 eyes.
uniform int kind = 0;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 half_shadow : source_color = vec3(0.8, 0.78, 0.88);
uniform vec3 deep_shadow : source_color = vec3(0.62, 0.58, 0.74);
uniform vec3 edge_glow : source_color = vec3(0.0);
uniform float rim = 0.35;
#ifdef K_SOLE
// Fine creases on the feet, on the second UV map. Vertex alpha says where:
// 1 nowhere, 0.5 on a foot, 0 on a sole.
uniform sampler2D detail : hint_normal, filter_linear_mipmap_anisotropic;
uniform float detail_strength = 0.0;
// Skin ridges are about 0.5 mm apart, which is 3 cm to someone 3 cm tall.
uniform float ridge_count = 0.0;  // across the whole second UV map
uniform sampler2D dirt : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 dirt_area = vec4(0.0, 0.0, 1.0, 1.0);  // corner and size on the second UV map
uniform float dust = 0.0;  // 0 clean, 1 filthy; the patches spread as it grows
uniform vec4 washed[12];  // rubbed clean: world position and radius
uniform int washed_count = 0;
uniform bool bloody = false;
uniform vec4 blood[8];  // four spots on each sole: across, along, how wide, how much
uniform mat4 left_sole;  // from the world to that foot, in layout units
uniform mat4 right_sole;
#include "sole_print.gdshaderinc"
#endif
// In world space, set every frame by AnimeLook.
uniform vec3 head_centre;
uniform vec3 head_forward = vec3(0.0, 0.0, -1.0);
uniform vec3 head_up = vec3(0.0, 1.0, 0.0);
uniform float head_size = 1.0;
#include "sole_give.gdshaderinc"
varying vec3 world_pos;
varying vec3 ball;
varying vec4 l_rim_;
#define l_rim l_rim_.rgb  // from a screen or something else that glows
#define l_open l_rim_.w  // how much window there is from here

void vertex() {
#ifdef K_SOLE
	on_print = CUSTOM0.xyz;
#endif
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (parted.w > 0.0) {
		vec3 aside = k_part_hair(world_pos);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * (aside - world_pos) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
		world_pos = aside;
	}
	if (gap_wall > -1e5 || gap_floor > -1e5 || view_from.w > 0.0) {
		vec3 kept = k_at_gap(world_pos);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * (kept - world_pos) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
		world_pos = kept;
	}
	vec3 world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (give_on) {
		vec3 from = world_pos;
		k_give_vertex(world_pos, world_n, CAMERA_POSITION_WORLD);
		mat3 back = transpose(mat3(MODEL_MATRIX)) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
		VERTEX += back * (world_pos - from);
		NORMAL = normalize(back * world_n);
	}
	ball = (world_pos - head_centre) / head_size;
	vec3 place = world_pos / house_unit;
	K_LOOSE_VERTEX(place, world_n, vec3(0.0, 0.5, 0.0))
	if (gap_wall > -1e5) {
		r_lit.w = -1.0;
	}
	l_open = 0.0;
	l_rim = vec3(0.0);
	int room = int(r_room);
	if (room >= 0) {
		vec4 seen = k_seen(place + vec3(0.0, 0.55, 0.0), K_LOW[room], K_HIGH[room]);
		l_open = seen.g;
		l_rim = k_glow_colour(room) * smoothstep(0.1, 0.35, dot(world_n, normalize(K_SCREEN[room].xyz - place))) * seen.r * 0.6;
	}
}

#ifdef K_SOLE
float b_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float b_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(b_hash(i), b_hash(i + vec2(1.0, 0.0)), f.x), mix(b_hash(i + vec2(0.0, 1.0)), b_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How much blood sticks here. Pressed flat, it is thin in the middle and stronger at its rim.
float blood_here(vec3 p) {
	vec3 l = (left_sole * vec4(p, 1.0)).xyz;
	vec3 r = (right_sole * vec4(p, 1.0)).xyz;
	bool right = abs(r.x) + abs(r.z) * 0.3 < abs(l.x) + abs(l.z) * 0.3;
	vec2 at = right ? r.xz : l.xz;
	float rough = b_noise(at * 5.0 + 9.0) * 0.55 + b_noise(at * 13.0) * 0.3 + b_noise(at * 31.0) * 0.15;
	float most = 0.0;
	for (int i = 0; i < 4; i++) {
		vec4 spot = blood[right ? i + 4 : i];
		if (spot.w > 0.0) {
			float deep = 1.0 - distance(at, spot.xy) / spot.z + (rough - 0.5) * 1.3;
			float edge = smoothstep(0.0, 0.08, deep) * (1.0 - 0.4 * smoothstep(0.1, 0.35, deep));
			most = max(most, edge * spot.w * (0.55 + 0.9 * rough));
		}
	}
	// Only what touches the floor, and a little up the sides.
	return most * smoothstep(0.42, 0.12, right ? r.y : l.y);
}
#endif

vec3 k_band(float turned) {
	if (kind == 5) {
		return vec3(1.0);
	}
	float wrap = turned * 0.5 + 0.5;
	float soft = kind == 2 ? 0.012 : 0.02;
	float lit = smoothstep(0.52 - soft, 0.52 + soft, wrap);
	// A thin warm line where light turns to shadow.
	return mix(mix(deep_shadow, half_shadow, smoothstep(0.34 - soft, 0.34 + soft, wrap)), vec3(1.0), lit) + edge_glow * smoothstep(0.42, 0.52, wrap) * (1.0 - lit);
}

// The same tones as in k_band(), turned toward whatever lights this spot.
// `even` lets the tones run into each other, for skin that is painted softly.
vec3 house_tones(vec3 p, vec3 n, vec3 to_eye, float even) {
	if (l_doll > 0.5) {
		return k_loose(p, n) * 1.1;
	}
	vec3 soft = l_soft * mix(1.1, 1.6, house_lamp_level);
	vec3 to_lamp = normalize(r_lamp.xyz - p);
	float lamp_turned = dot(n, to_lamp);
	float lamp_here = k_lamplight(p + n * 0.3, clamp(lamp_turned, 0.0, 1.0));
	if (kind == 5) {
		return soft * 1.25 + r_lamp_light * lamp_here * 0.6;
	}
	vec3 to_window = normalize(k_along() * r_pane.x + vec3(0.0, r_pane.y, 0.0) - r_inward.xyz * r_inward.w - p);
	vec3 key = normalize(to_lamp * house_lamp_level * 1.5 + to_window * (1.0 - 0.8 * house_lamp_level) + vec3(0.0, 0.35, 0.0));
	float wrap = dot(n, key) * 0.5 + 0.5;
	float width = mix(kind == 2 ? 0.012 : 0.02, 0.16, even);
	float lit = smoothstep(0.52 - width, 0.52 + width, wrap);
	float mid = smoothstep(0.34 - width, 0.34 + width, wrap);
	vec3 l = soft * (mix(mix(deep_shadow, half_shadow, mid), vec3(1.25), lit) + edge_glow * smoothstep(0.42, 0.52, wrap) * (1.0 - lit) * (1.0 - even));
	l += r_lamp_light * lamp_here * lit * 0.75;
	float slope = -dot(n, r_way);
	if (slope > 0.06) {
		float s = k_sunbeam(p);
		l += (house_sun * s * 0.8 + house_fringe * s * (1.0 - s) * 3.0) * smoothstep(0.06, 0.1, slope);
	}
	// A bright rim on the side of the window, in the colour of what shines through it.
	float line = smoothstep(0.66, 0.72, 1.0 - max(0.0, dot(n, to_eye))) * rim;
	if (line > 0.0) {
		l += line * ((house_sun * 0.55 + house_sky * 0.3) * 2.2 * smoothstep(0.0, 0.25, dot(n, to_window)) * l_open
			+ r_lamp_light * lamp_here * 2.6 * smoothstep(-0.3, 0.1, lamp_turned) + l_rim);
	}
	return l;
}

void fragment() {
	// Her shadow is this same model, drawn small and seen from the light: only its outline counts.
	if (CAMERA_VISIBLE_LAYERS == 4u) {
		ALBEDO = vec3(0.0);
	} else {
		float even = 0.0;
		vec4 tex = texture(albedo, UV);
		vec3 c = tex.rgb * tint * COLOR.rgb;
		vec3 n = normalize(NORMAL);
		vec3 up_view = normalize((VIEW_MATRIX * vec4(head_up, 0.0)).xyz);
		if (kind == 2) {
			// Shade the face as a smooth egg, so the nose and lips cast no blotches.
			vec3 egg = ball - head_up * dot(ball, head_up) * 0.75;
			vec3 smooth_n = normalize((VIEW_MATRIX * vec4(egg, 0.0)).xyz);
			n = normalize(mix(n, smooth_n, 0.92));
		} else if (kind == 3) {
			vec3 round_n = normalize((VIEW_MATRIX * vec4(ball, 0.0)).xyz);
			n = normalize(mix(n, round_n, 0.45));
			// The ring of light follows the head and breaks up along the strands.
			float height = dot(normalize(ball), head_up);
			float strand = (sin(UV.x * 190.0) + sin(UV.x * 433.0) + sin(UV.x * 1010.0)) * 0.012;
			float facing = max(0.0, dot(n, VIEW));
			float ring = smoothstep(0.05, 0.035, abs(height - 0.5 - strand + 0.12 * facing));
			c += c * ring * smoothstep(0.35, 0.75, facing) * 0.4;
		} else if (kind == 4) {
			vec3 r = reflect(-VIEW, n);
			float sheen = smoothstep(0.1, 0.16, r.y) * smoothstep(0.62, 0.56, r.y) + smoothstep(0.8, 0.84, r.y);
			c *= mix(0.62, 1.55, clamp(sheen, 0.0, 1.0));
		}
#ifdef K_SOLE
		if (kind == 1 && detail_strength > 0.0) {
			float foot = clamp(2.0 - 2.0 * COLOR.a, 0.0, 1.0);
			float sole = clamp(1.0 - 2.0 * COLOR.a, 0.0, 1.0);
			bool flat_on = printed && on_print.z > 0.99 && sole > 0.0;
			vec3 dp1 = dFdx(VERTEX);
			vec3 dp2 = dFdy(VERTEX);
			vec2 du1 = dFdx(flat_on ? on_print.xy : UV2);
			vec2 du2 = dFdy(flat_on ? on_print.xy : UV2);
			vec3 a = cross(dp2, n);
			vec3 b = cross(n, dp1);
			vec3 t = a * du1.x + b * du2.x;
			vec3 s = a * du1.y + b * du2.y;
			float size = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-20));
			vec3 m = texture(detail, UV2).xyz * 2.0 - 1.0;
			float groove = 0.0;
			float seen = 0.0;
			float fold = 0.0;
			if (flat_on) {
				Print p = k_print(on_print.xy);
				m = vec3(p.slope * sole, 1.0);
				groove = p.groove;
				seen = p.seen * sole;
				fold = p.depth * sole;
				even = sole;
				// A faint wet shine on the round of the toes, the ball and the heel.
				float shine = smoothstep(0.90, 1.0, dot(n, normalize(VIEW + up_view * 0.9)));
				c += vec3(0.16, 0.15, 0.13) * shine * p.red * sole;
				c *= mix(vec3(1.0), mix(vec3(1.13, 1.17, 1.09), vec3(1.11, 1.0, 0.92), p.red), sole);
				c *= 1.0 - vec3(0.025, 0.05, 0.05) * groove * seen;
				c *= mix(vec3(1.0), vec3(0.82, 0.60, 0.57), fold);
				n = normalize(n - (t * size * m.x + s * size * m.y) * 0.9);
			} else {
				m.xy *= detail_strength * foot;
				n = normalize(t * size * m.x + s * size * m.y + n * max(m.z, 0.3));
				c *= 1.0 - 0.35 * clamp(length(m.xy), 0.0, 1.0);
				vec2 bend = vec2(sin(UV2.y * 31.0) + 0.5 * sin(UV2.x * 57.0 + 1.0), sin(UV2.x * 27.0) + 0.5 * sin(UV2.y * 49.0));
				float phase = (UV2.y + 0.012 * bend.x + 0.35 * UV2.x + 0.008 * bend.y) * ridge_count;
				seen = sole * smoothstep(0.45, 0.15, fwidth(phase));  // fades before it can shimmer
				groove = smoothstep(0.25, 0.4, abs(fract(phase) - 0.5));
				c *= 1.0 - vec3(0.1, 0.19, 0.18) * groove * seen;
			}
			if (dust > 0.0) {
				// The dirt map says how soon each spot gets dirty. Grime sits deepest in the grooves.
				float soon = texture(dirt, (UV2 - dirt_area.xy) / dirt_area.zw).r * foot;
				float cover = smoothstep(0.0, 0.85, soon - 0.6 * (1.0 - dust)) * min(1.0, dust * 2.5);
				cover *= 0.9 + 0.2 * (groove - 0.5) * seen;
				cover = clamp(cover + fold * min(1.0, dust * 3.0) * 0.6, 0.0, 1.0);
				for (int i = 0; i < washed_count; i++) {
					if (washed[i].w > 0.0) {
						cover *= smoothstep(washed[i].w * 0.7, washed[i].w, distance(world_pos, washed[i].xyz));
					}
				}
				c = mix(c, c * vec3(0.38, 0.35, 0.34), cover);
			}
			if (bloody && foot > 0.01) {
				// It fills the grooves between the ridges and leaves their tops paler.
				float red = blood_here(world_pos) * foot * (0.8 + 0.35 * groove * seen + 0.6 * fold);
				c = mix(c, vec3(0.30, 0.03, 0.03), clamp(red, 0.0, 0.85));
			}
		}
#endif
		vec3 place = world_pos / house_unit;
		vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
		if (r_room >= 0.0) {
			ALBEDO = k_calm(c * (house_tones(place, world_n, normalize(CAMERA_POSITION_WORLD - world_pos), even) + k_give_glow(world_pos, world_n)));
		} else {
			float edge = kind == 5 ? 0.0 : rim * smoothstep(0.68, 0.74, 1.0 - max(0.0, dot(n, VIEW))) * smoothstep(0.45, 0.65, dot(world_n, house_old_way) * 0.5 + 0.5);
			ALBEDO = c * (K_OLD(place, world_n) + sqrt(house_old_sun) * edge * 0.5);
		}
	}
	ALBEDO = K_HAZE(ALBEDO);
}
