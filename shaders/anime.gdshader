shader_type spatial;
render_mode specular_disabled, cull_disabled;

#include "house_light.gdshaderinc"

// The look of recent anime games in one cheap pass: three flat tones with coloured
// shadows, a clean face, a ring of light on the hair, painted metal and a bright rim.
// KIND: 0 cloth, 1 skin, 2 face, 3 hair, 4 metal, 5 eyes.
uniform int kind = 0;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 half_shadow : source_color = vec3(0.8, 0.78, 0.88);
uniform vec3 deep_shadow : source_color = vec3(0.62, 0.58, 0.74);
uniform vec3 edge_glow : source_color = vec3(0.0);
uniform float rim = 0.35;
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
// In world space, set every frame by AnimeLook.
uniform vec3 head_centre;
uniform vec3 head_forward = vec3(0.0, 0.0, -1.0);
uniform vec3 head_up = vec3(0.0, 1.0, 0.0);
uniform float head_size = 1.0;

varying vec3 world_pos;
varying vec3 ball;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ball = (world_pos - head_centre) / head_size;
}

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

// The same tones as in light(), turned toward whatever lights this spot.
vec3 house_tones(int room, vec3 p, vec3 n, vec3 to_eye) {
	vec3 in_doll;
	if (k_doll(p, n, in_doll)) {
		return in_doll * 1.1;
	}
	vec4 seen;
	vec3 soft = k_soft(room, p, vec3(0.0, 0.5, 0.0), seen) * mix(1.1, 1.6, house_lamp_level);
	vec3 to_lamp = normalize(K_LAMP[room].xyz - p);
	vec3 to_window = normalize(k_window(room) - p);
	float lamp_here = k_lamplight(room, p + n * 0.3, clamp(dot(n, to_lamp), 0.0, 1.0));
	float pull = house_lamp_level * 1.5;
	vec3 key = normalize(to_lamp * pull + to_window * (1.0 - 0.8 * house_lamp_level) + vec3(0.0, 0.35, 0.0));
	float wrap = dot(n, key) * 0.5 + 0.5;
	float width = kind == 2 ? 0.012 : 0.02;
	float lit = smoothstep(0.52 - width, 0.52 + width, wrap);
	float mid = smoothstep(0.34 - width, 0.34 + width, wrap);
	if (kind == 5) {
		return soft * 1.25 + k_lamp_colour(room) * lamp_here * 0.6;
	}
	vec3 l = soft * mix(mix(deep_shadow, half_shadow, mid), vec3(1.25), lit);
	l += soft * edge_glow * smoothstep(0.42, 0.52, wrap) * (1.0 - lit);
	l += k_lamp_colour(room) * lamp_here * lit * 0.75;
	float slope = dot(n, -k_way(room, K_FALL[room]));
	if (slope > 0.0) {
		float s = k_sunbeam(room, p);
		l += (house_sun * s * 0.8 + house_fringe * s * (1.0 - s) * 3.0) * smoothstep(0.06, 0.1, slope);
	}
	// A bright rim on the side of the window, in the colour of what shines through it.
	float edge = 1.0 - max(0.0, dot(n, to_eye));
	float line = smoothstep(0.66, 0.72, edge);
	l += (house_sun * 0.55 + house_sky * 0.3) * line * rim * 2.2 * smoothstep(0.0, 0.25, dot(n, to_window)) * seen.g;
	l += k_lamp_colour(room) * lamp_here * line * rim * 2.6 * smoothstep(-0.3, 0.1, dot(n, to_lamp));
	l += k_glow_colour(room) * line * rim * smoothstep(0.1, 0.35, dot(n, normalize(K_SCREEN[room].xyz - p))) * seen.r * 0.6;
	return l;
}

void fragment() {
	// Her shadow is this same model, drawn small and seen from the light: only its outline counts.
	if (CAMERA_VISIBLE_LAYERS == 4u) {
		ALBEDO = vec3(0.0);
	} else {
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
		} else if (kind == 1 && detail_strength > 0.0) {
			vec3 dp1 = dFdx(VERTEX);
			vec3 dp2 = dFdy(VERTEX);
			vec2 du1 = dFdx(UV2);
			vec2 du2 = dFdy(UV2);
			vec3 a = cross(dp2, n);
			vec3 b = cross(n, dp1);
			vec3 t = a * du1.x + b * du2.x;
			vec3 s = a * du1.y + b * du2.y;
			float size = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-20));
			vec3 m = texture(detail, UV2).xyz * 2.0 - 1.0;
			float foot = clamp(2.0 - 2.0 * COLOR.a, 0.0, 1.0);
			float sole = clamp(1.0 - 2.0 * COLOR.a, 0.0, 1.0);
			m.xy *= detail_strength * foot;
			n = normalize(t * size * m.x + s * size * m.y + n * max(m.z, 0.3));
			c *= 1.0 - 0.35 * clamp(length(m.xy), 0.0, 1.0);
			vec2 bend = vec2(sin(UV2.y * 31.0) + 0.5 * sin(UV2.x * 57.0 + 1.0), sin(UV2.x * 27.0) + 0.5 * sin(UV2.y * 49.0));
			float phase = (UV2.y + 0.012 * bend.x + 0.35 * UV2.x + 0.008 * bend.y) * ridge_count;
			float seen = sole * smoothstep(0.45, 0.15, fwidth(phase));  // fades before it can shimmer
			float groove = smoothstep(0.25, 0.4, abs(fract(phase) - 0.5));
			c *= 1.0 - vec3(0.1, 0.19, 0.18) * groove * seen;
			if (dust > 0.0) {
				// The dirt map says how soon each spot gets dirty. Grime sits deepest in the grooves.
				float soon = texture(dirt, (UV2 - dirt_area.xy) / dirt_area.zw).r * foot;
				float cover = smoothstep(0.0, 0.85, soon - 0.6 * (1.0 - dust)) * min(1.0, dust * 2.5);
				cover *= 0.9 + 0.2 * (groove - 0.5) * seen;
				for (int i = 0; i < washed_count; i++) {
					if (washed[i].w > 0.0) {
						cover *= smoothstep(washed[i].w * 0.7, washed[i].w, distance(world_pos, washed[i].xyz));
					}
				}
				c = mix(c, c * vec3(0.38, 0.35, 0.34), cover);
			}
			if (bloody && foot > 0.01) {
				// It fills the grooves between the ridges and leaves their tops paler.
				float red = blood_here(world_pos) * foot * (0.8 + 0.35 * groove * seen);
				c = mix(c, vec3(0.30, 0.03, 0.03), clamp(red, 0.0, 0.85));
			}
		}
		NORMAL = n;
		vec3 place = world_pos / house_unit;
		int room = k_room(place);
		if (room >= 0) {
			EMISSION = k_calm(c * house_tones(room, place, normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz), normalize(CAMERA_POSITION_WORLD - world_pos)));
			c = vec3(0.0);
		}
		ALBEDO = c;
		ROUGHNESS = 1.0;
	}
}

void light() {
	float wrap = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	vec3 band;
	if (kind == 5) {
		band = vec3(1.0);
	} else {
		float soft = kind == 2 ? 0.012 : 0.02;
		float lit = smoothstep(0.52 - soft, 0.52 + soft, wrap);
		float mid = smoothstep(0.34 - soft, 0.34 + soft, wrap);
		band = mix(mix(deep_shadow, half_shadow, mid), vec3(1.0), lit);
		// A thin warm line where light turns to shadow.
		band += edge_glow * smoothstep(0.42, 0.52, wrap) * (1.0 - lit);
		float edge = 1.0 - max(0.0, dot(NORMAL, VIEW));
		band += rim * smoothstep(0.68, 0.74, edge) * smoothstep(0.45, 0.65, wrap);
	}
	DIFFUSE_LIGHT += band * LIGHT_COLOR * ATTENUATION / PI;
}
