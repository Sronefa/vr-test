shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "house_light.gdshaderinc"

// The inside of her mouth and her tongue. Lengths are in layout units (5 cm of the real
// house), with z pointing out between her lips.
uniform int kind = 0;  // 0 gums and palate, 1 teeth, 2 tongue
uniform float open = 1.0;  // how far her jaw is down
uniform float within = 1.0;  // 0 while you see it from outside
uniform float swallow = 0.0;  // her throat works
uniform float bite = 0.0;  // her back teeth come together
uniform sampler2D speckle : filter_linear_mipmap, repeat_enable;

// The tongue is a flat grid, bent along a curve from its root to its tip.
uniform vec3 root = vec3(0.0, -0.3, -1.3);
uniform vec3 lead = vec3(0.0, -0.1, -0.8);
uniform vec3 hook = vec3(0.0, -0.2, -0.3);
uniform vec3 tip = vec3(0.0, -0.2, -0.1);
uniform float wide = 0.25;
uniform float ripple = 0.0;

varying vec3 spot;  // in mouth space
varying vec3 out_n;
varying vec3 world;
varying vec3 world_n;
varying vec2 skin;

float jaw(float y, float z) {
	float shut = 1.0 - open;
	float near = smoothstep(-0.9, 0.0, z);
	// Each row of teeth comes half of the way.
	y -= sign(y) * min(abs(y), 0.23) * bite * smoothstep(-1.7, -1.1, z) * smoothstep(0.05, -0.15, z);
	return y < 0.0 ? y * (1.0 - 0.75 * shut * near) + 0.1 * shut * near : y * (1.0 - 0.45 * shut * near);
}

vec3 curve(float t) {
	float u = 1.0 - t;
	return root * u * u * u + lead * 3.0 * u * u * t + hook * 3.0 * u * t * t + tip * t * t * t;
}

void vertex() {
	skin = UV;
	vec3 n = NORMAL;
	if (kind == 2) {
		float t = UV.y;
		vec3 at = curve(t);
		vec3 along = normalize(curve(min(t + 0.03, 1.0)) - curve(min(t + 0.03, 1.0) - 0.06));
		// It bends up, down and a little sideways, but it never twists.
		vec3 side = normalize(vec3(-1.0, 0.0, 0.0) + along * along.x);
		vec3 up = cross(side, along);
		float a = UV.x * TAU;
		// Round at the end, thicker toward the root.
		float w = wide * mix(1.15, 0.82, t) * sqrt(max(0.004, 1.0 - pow(t, 7.0)));
		float h = mix(0.17, 0.075, t) * sqrt(max(0.004, 1.0 - pow(t, 9.0)));
		float x = cos(a);
		float y = sin(a);
		float groove = y > 0.0 ? 0.35 * exp(-x * x * 14.0) : 0.0;
		at += up * ripple * 0.03 * sin(t * 13.0 - TIME * 7.0) * smoothstep(0.25, 0.7, t);
		VERTEX = at + side * x * w + up * h * (y * (1.0 - groove) + 0.25 * x * x);
		n = normalize(side * x * h + up * y * w + along * pow(t, 6.0) * w);
	} else {
		VERTEX.y = jaw(VERTEX.y, VERTEX.z);
		if (kind == 0) {
			float deep = smoothstep(-1.5, -2.1, VERTEX.z);
			VERTEX.xy *= 1.0 - 0.3 * deep * (0.5 + 0.5 * sin(TIME * 2.2)) * (0.3 + swallow);
			VERTEX += n * -0.02 * sin(VERTEX.z * 9.0 + TIME * 3.0) * (0.4 + swallow * 2.0);
		}
	}
	spot = VERTEX;
	out_n = n;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
	NORMAL = n;
	K_LOOSE_VERTEX(world / house_unit, world_n, world_n)
}

// Soft round buds, one in every cell. From too far away to see them there are none.
float bud(vec2 p) {
	vec2 cell = floor(p);
	vec2 in_it = fract(p) - 0.5;
	vec2 off = (fract(sin(vec2(dot(cell, vec2(12.99, 78.23)), dot(cell, vec2(39.35, 11.14)))) * 4375.5) - 0.5) * 0.7;
	vec2 step_ = fwidth(p);
	return smoothstep(0.42, 0.05, length(in_it - off)) * smoothstep(0.7, 0.2, max(step_.x, step_.y));
}

void fragment() {
	vec3 n = normalize(out_n);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 wn = normalize(world_n);
	if (dot(wn, eye) < 0.0) {
		wn = -wn;
		n = -n;
	}
	vec3 ground;
	float wet = 1.0;
	float bump = 0.0;
	if (kind == 2) {
		// Tiny buds all over the top, bigger ones toward the back, and a line down the middle.
		float upper = step(skin.x, 0.5);
		vec2 on = vec2(cos(skin.x * TAU) * 1.2, skin.y * 5.0);
		float buds = bud(on * 11.0) * 0.7 + bud(on * 5.0 + 3.7) * 0.3;
		float broad = texture(speckle, on * 0.12).r;
		bump = (buds * 0.14 + (broad - 0.5) * 0.8) * upper;
		ground = mix(vec3(0.86, 0.38, 0.42), vec3(0.93, 0.5, 0.52), (buds * 0.35 + broad * 0.6) * upper);
		ground = mix(ground, vec3(0.74, 0.24, 0.3), exp(-on.x * on.x * 60.0) * upper * 0.6);
		ground = mix(ground, vec3(0.7, 0.24, 0.32), (1.0 - upper) * 0.6);
	} else if (kind == 1) {
		ground = mix(vec3(0.97, 0.95, 0.88), vec3(0.88, 0.66, 0.55), smoothstep(0.5, 1.0, skin.y));
	} else {
		float folds = texture(speckle, vec2(skin.x * 3.0, skin.y * 2.0)).r;
		bump = (folds - 0.5) * 0.5;
		// Ridges across the roof of her mouth.
		float roof = smoothstep(0.15, 0.6, n.y * -1.0) * smoothstep(-0.9, -0.3, spot.z);
		bump += 0.35 * roof * sin(spot.z * 42.0 + sin(spot.x * 6.0) * 1.5);
		ground = mix(vec3(0.8, 0.3, 0.32), vec3(0.88, 0.42, 0.43), smoothstep(0.25, 0.75, folds));
		// Fine veins, and gums above her teeth.
		ground = mix(ground, vec3(0.62, 0.14, 0.2), smoothstep(0.03, 0.0, abs(texture(speckle, skin * vec2(2.0, 1.3) + 0.3).r - 0.5)) * 0.4);
		ground = mix(ground, vec3(0.96, 0.56, 0.56), smoothstep(-0.75, -0.3, spot.z) * smoothstep(0.1, 0.3, abs(spot.y)) * 0.5);
		ground = mix(ground, vec3(0.94, 0.5, 0.5), smoothstep(-0.12, -0.02, spot.z));  // the lips from inside
		wet = 0.8;
	}
	// Light only comes in between her lips. Outside, it is that of the room.
	float inside = smoothstep(0.02, -0.12, spot.z);
	vec3 to_lips = normalize(vec3(0.0, 0.05, 0.25) - spot);
	float wrap = dot(n, to_lips) * 0.5 + 0.5;
	float tones = mix(0.55, 1.0, smoothstep(0.36, 0.5, wrap)) * mix(1.0, 1.16, smoothstep(0.62, 0.72, wrap));
	float reach = mix(0.14, 1.15, exp(min(0.0, spot.z + 0.45) * 1.25)) * mix(0.35, 1.0, open);
	reach = mix(max(reach, 0.75), reach, within);
	// Down there is nothing but dark.
	reach *= mix(1.0, 0.25, smoothstep(-1.55, -2.1, spot.z));
	vec3 cave = mix(vec3(0.75, 0.32, 0.36), vec3(1.0), reach) * reach * tones;
	vec3 lit = cave;
	if (r_room >= 0.0 && inside < 1.0) {
		lit = mix(k_loose(world / house_unit, wn), cave, inside);
	}
	vec3 color = ground * lit * (1.0 + bump * 0.5);
	// Spit shines in hard little highlights that slide as you move.
	vec3 facet = normalize(wn + (vec3(bump, bump * 0.6, -bump)) * 0.55);
	vec3 shine = normalize(mix(normalize((MODEL_MATRIX * vec4(to_lips, 0.0)).xyz), normalize(vec3(0.3, 0.9, 0.2)), 1.0 - inside));
	float glint = smoothstep(0.91, 0.97, dot(reflect(-eye, facet), shine));
	color = mix(color, vec3(1.0, 0.95, 0.93), glint * wet * 0.8 * mix(0.35, 1.0, reach));
	float edge = pow(1.0 - max(0.0, dot(wn, eye)), 3.0);
	color += vec3(0.3, 0.1, 0.1) * edge * mix(0.4, 1.0, reach) * 0.6;
	ALBEDO = color;
	ALBEDO = K_HAZE(ALBEDO);
}
