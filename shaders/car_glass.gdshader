shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

// The windows of a car. UV is the place on the pane in metres, right and down from its middle.
// What comes out of her sticks to it, and the wipers only spread it.
#include "house_light.gdshaderinc"

const int DENTS = 12;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.05, 0.07, 0.09, 0.22);
uniform vec4 cracks[4];  // where, how far they run, and a number of its own
uniform int crack_count = 0;
uniform float goo = 0.0;  // how much of the pane is covered
uniform float snot = 0.0;  // 0 spit, 1 what she sneezed
uniform float smeared = 0.0;  // what the wipers have made of it
uniform vec3 wiper = vec3(0.0, 0.45, 1.1);  // the foot of the wiper, and how long it is
uniform float gone = 0.0;  // the pane has fallen out, only its edges are left
uniform vec3 half_size = vec3(1.0);
uniform vec4 dents[DENTS];
uniform vec4 ways[DENTS];
uniform int dent_count = 0;
uniform vec3 crush = vec3(0.0);
uniform float floor_y = 0.12;
uniform vec3 pane_at = vec3(0.0);

varying vec3 world_pos;
varying vec3 world_n;

void vertex() {
	vec3 v = VERTEX;
	for (int i = 0; i < dent_count; i++) {
		v += ways[i].xyz * dents[i].w * (1.0 - smoothstep(0.0, ways[i].w, distance(v, dents[i].xyz))) * 0.75;
	}
	if (crush.x > 0.0) {
		float here = crush.x * mix(0.72, 1.0, 1.0 - smoothstep(0.4, 2.4, abs(v.z - crush.y)));
		v.y = min(v.y, floor_y) + max(0.0, v.y - floor_y) * (1.0 - 0.74 * here);
	}
	VERTEX = v;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float k_noise(vec2 p) {
	return textureLod(noise, p, 0.0).r;
}

void fragment() {
	vec2 q = UV;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world_pos);
	vec3 n = normalize(world_n);
	n *= sign(dot(n, to_eye) + 0.0001);
	vec3 r = reflect(-to_eye, n);
	float graze = 1.0 - max(0.0, dot(n, to_eye));
	vec4 c = tint;
	// The room in it: two pale stripes, as glass is drawn.
	float stripe = smoothstep(0.30, 0.33, r.y) * smoothstep(0.52, 0.49, r.y) + 0.6 * smoothstep(0.58, 0.6, r.y) * smoothstep(0.66, 0.64, r.y);
	float mirrored = FRONT_FACING ? stripe * (0.10 + 0.5 * graze * graze) : stripe * 0.05;
	c.rgb = mix(c.rgb, vec3(0.86, 0.92, 1.0), mirrored / max(0.001, mirrored + c.a));
	c.a = c.a + mirrored * (1.0 - c.a);
	float line = 0.0;
	for (int i = 0; i < crack_count; i++) {
		vec2 d = q - cracks[i].xy;
		float far = length(d);
		float turn = atan(d.y, d.x);
		float runs = cracks[i].z * (0.45 + 0.9 * k_noise(vec2(floor(turn * 13.0 / TAU + 0.5) * 0.137 + cracks[i].w, 0.3)));
		float bent = turn * 13.0 / TAU + (k_noise(vec2(far * 0.55 + cracks[i].w, 0.7)) - 0.5) * 1.6;
		float spoke = abs(fract(bent + 0.5) - 0.5) / 13.0 * TAU * far;
		float ring = abs(fract(far / 0.085 + k_noise(vec2(turn * 0.35, cracks[i].w)) * 2.0) - 0.5) * 0.085;
		float wide = 0.0022 + fwidth(far) * 0.6;
		line = max(line, (1.0 - smoothstep(wide * 0.5, wide * 1.5, spoke)) * step(far, runs));
		line = max(line, 0.7 * (1.0 - smoothstep(wide * 0.5, wide * 1.4, ring)) * step(far, runs * 0.45));
		line = max(line, 0.85 * (1.0 - smoothstep(0.012, 0.03, far)));
	}
	c.rgb = mix(c.rgb, vec3(0.92, 0.96, 1.0), line * 0.9);
	c.a = max(c.a, line * 0.8);
	if (goo > 0.0) {
		vec2 from = q - wiper.xy;
		float far = length(from);
		float turn = atan(from.x, -from.y);
		float swept = step(far, wiper.z) * step(0.18, far) * smeared;
		float lump = k_noise(q * vec2(0.33, 0.24)) * 0.62 + k_noise(q * vec2(1.3, 0.8) + 0.4) * 0.38;
		float edge = mix(0.78, 0.36, goo);
		float thick = smoothstep(edge, edge + 0.05, lump);
		// Drops that ran down.
		float run_ = k_noise(vec2(q.x * 2.6, q.y * 0.12 + 0.2));
		thick = max(thick, smoothstep(edge + 0.02, edge + 0.07, run_) * 0.8);
		float film = 0.35 + 0.65 * smoothstep(0.35, 0.65, k_noise(vec2(far * 5.5, turn * 0.10)));
		float over = mix(thick, film * (0.42 + 0.4 * goo), swept);
		float rim = thick * (1.0 - smoothstep(edge + 0.05, edge + 0.14, lump));
		vec3 wet = mix(vec3(0.80, 0.86, 0.85), vec3(0.74, 0.78, 0.42), snot);
		wet *= 0.72 + 0.4 * k_noise(q * 2.3) + 0.3 * smoothstep(0.55, 0.6, r.y + 0.3 * k_noise(q * 3.0));
		wet = mix(wet, wet * 0.62, rim * (1.0 - swept));
		float cover = over * mix(0.62, 0.93, snot) * mix(1.0, 0.8, swept);
		c.rgb = mix(c.rgb, wet, cover);
		c.a = max(c.a, cover);
	}
	if (gone > 0.0) {
		vec2 e = half_size.xy - abs(q);
		float teeth = 0.05 + 0.16 * abs(fract((q.x + q.y) * 6.0) - 0.5) + 0.1 * k_noise(q * 0.9);
		if (min(e.x, e.y) > teeth * gone) {
			discard;
		}
	}
	ALBEDO = K_HAZE(c.rgb);
	ALPHA = clamp(c.a, 0.0, 1.0);
}
