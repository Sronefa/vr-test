shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// The toy cars: their picture, their lamps, and what crashes and her weight do to the metal.
// All parts of one car are drawn in the space of the whole car, doors included, so that one
// dent runs on from a door into the body. See CarModel.
#include "house_light.gdshaderinc"

const int DENTS = 12;

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lamps : filter_linear_mipmap, repeat_disable;  // red: headlights, green: tail lights
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 dents[DENTS];  // where, and how deep in metres
uniform vec4 ways[DENTS];  // which way it went in, and how wide
uniform int dent_count = 0;
uniform vec3 crush = vec3(0.0);  // how far she has trodden it down, and where along the car most
uniform float floor_y = 0.12;
uniform vec4 paint : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec2 lit = vec2(0.0);  // headlights, tail lights
uniform float gloss = 1.0;
uniform float dust = 0.0;

varying vec3 world_pos;
varying vec3 world_n;
varying vec4 where_;  // on the car, and how scratched
#define scratched where_.w

vec3 k_bend(vec3 v, out float hurt) {
	hurt = 0.0;
	for (int i = 0; i < dent_count; i++) {
		float near = 1.0 - smoothstep(0.0, ways[i].w, distance(v, dents[i].xyz));
		// Metal folds, it doesn't flow: the edge of a dent is broken.
		float fold = 0.75 + 0.25 * sin(dot(v, vec3(19.0, 23.0, 17.0)) + float(i) * 2.1);
		hurt = max(hurt, near * min(1.0, dents[i].w * 5.0));
		v += ways[i].xyz * dents[i].w * near * fold;
	}
	if (crush.x > 0.0) {
		float here = crush.x * mix(0.72, 1.0, 1.0 - smoothstep(0.4, 2.4, abs(v.z - crush.y)));
		float high = max(0.0, v.y - floor_y);
		float jag = sin(v.x * 9.0 + v.z * 4.0) * sin(v.z * 7.0 - v.x * 3.0);
		float flat_ = high * (1.0 - 0.74 * here) + jag * 0.05 * here * min(1.0, high * 3.0);
		v.y = min(v.y, floor_y) + max(0.0, flat_);
		// What has no room left goes outward.
		v.xz *= 1.0 + 0.10 * here * smoothstep(0.1, 0.9, high) * (1.0 + 0.6 * jag);
		hurt = max(hurt, here * 0.8 * (0.5 + 0.5 * jag));
	}
	return v;
}

void vertex() {
	float hurt;
	vec3 before = VERTEX;
	VERTEX = k_bend(VERTEX, hurt);
	where_ = vec4(before, hurt);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	K_LOOSE_VERTEX(world_pos / house_unit, world_n, world_n)
}

float k_band(float light) {
	return 0.35 + 0.35 * smoothstep(-0.02, 0.02, light) + 0.3 * smoothstep(0.5, 0.54, light);
}

void fragment() {
	vec3 c = texture(picture, UV).rgb;
	vec2 lamp = texture(lamps, UV).rg;
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, paint.rgb * (0.25 + 1.1 * grey), paint.a * (1.0 - max(lamp.r, lamp.g)));
	vec3 n = normalize(world_n);
	if (scratched > 0.02 && gloss > 0.5) {  // not on what is inside, that has no paint
		// In a dent the surface is flat pieces, and the paint is off its edges.
		vec3 flat_n = normalize(cross(dFdy(world_pos), dFdx(world_pos)));
		flat_n *= sign(dot(flat_n, n) + 0.0001);
		n = normalize(mix(n, flat_n, min(1.0, scratched * 1.6)));
		float lines = texture(noise, vec2(where_.z * 0.9 + where_.y * 0.3, (where_.y + where_.x) * 6.0)).r;
		float bare = smoothstep(0.62 - 0.22 * scratched, 0.66 - 0.2 * scratched, lines) * smoothstep(0.05, 0.4, scratched);
		c = mix(c, vec3(0.62, 0.63, 0.68), bare * 0.85);
		c *= 1.0 - 0.35 * scratched * (1.0 - bare);
	}
	float dirty = dust * smoothstep(0.9, 0.1, where_.y) * smoothstep(0.35, 0.6, texture(noise, where_.zy * 0.7 + where_.x).r);
	c = mix(c, vec3(0.42, 0.37, 0.33), dirty * 0.7);
	vec3 p = world_pos / house_unit;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_pos);
	vec3 r = reflect(-to_eye, n);
	float graze = 1.0 - max(0.0, dot(n, to_eye));
	float shine = gloss * (1.0 - scratched) * (0.05 + 0.3 * graze * graze) * (smoothstep(0.32, 0.36, r.y) * smoothstep(0.62, 0.58, r.y) + 0.7 * smoothstep(0.74, 0.77, r.y));
	vec3 light;
	if (r_room >= 0.0) {
		light = k_loose(p, n);
		// Enamel shows its own colour, even in the violet shade of her furniture.
		light = mix(light, vec3(dot(light, vec3(0.35, 0.5, 0.15))) * vec3(1.04, 1.0, 0.97) * 1.12, 0.6);
		ALBEDO = k_calm(c * light + light * shine);
	} else {
		vec3 to_bulb = house_bulb_at - p;
		float reach = k_bulb_reach(p);
		light = k_as_seen(house_old_soft + house_old_sun * k_band(dot(n, house_old_way)) + house_bulb * step(0.0001, reach) * k_band(dot(n, normalize(to_bulb)) * reach) + k_den_tv(p, n));
		ALBEDO = c * light + light * shine;
	}
	float glow = lamp.r * lit.x + lamp.g * lit.y;
	ALBEDO = mix(ALBEDO * mix(1.0, 0.62, max(lamp.r, lamp.g)), mix(c, vec3(1.0), lamp.r * 0.45) * 1.25, min(1.0, glow));
	ALBEDO = K_HAZE(ALBEDO);
}
