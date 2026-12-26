shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, blend_mix;

#include "house_light.gdshaderinc"

// A bead of something wet. Clear in the middle, dark at the rim, with a window in it.
uniform vec3 tint : source_color = vec3(0.56, 0.86, 1.0);
uniform float cloud = 0.25; // how much of what is behind it gets lost

varying vec3 world_pos;

vec3 k_band(float turned) {
	return vec3(mix(0.55, 1.0, smoothstep(-0.05, 0.05, turned)));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	K_LOOSE_VERTEX(world_pos / house_unit, world_n, world_n)
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.62, 0.66, edge);
	float line = smoothstep(0.86, 0.88, edge);
	// The light goes through and comes out bright on the far side.
	float through = smoothstep(0.30, 0.34, dot(n, normalize(vec3(0.45, -0.72, 0.3))));
	vec2 pane = vec2(n.x + 0.36, n.y - 0.42);
	float spot = step(abs(pane.x), 0.17) * step(abs(pane.y), 0.15) * step(0.022, abs(pane.x)) * step(0.02, abs(pane.y));
	spot = max(spot, 1.0 - smoothstep(0.07, 0.085, distance(n.xy, vec2(0.42, -0.5))));
	vec3 c = mix(tint, tint * vec3(0.5, 0.62, 0.8), rim);
	c = mix(c, mix(tint, vec3(1.0), 0.6), through);
	vec3 light = vec3(1.0);
	vec3 p = world_pos / house_unit;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	if (r_room >= 0.0) {
		light = k_loose(p, wn);
		c = k_calm(c * light);
	} else {
		c *= K_OLD(p, wn);
	}
	c = mix(c, vec3(0.07, 0.04, 0.09), line * 0.85);
	c = mix(c, vec3(1.0), spot * 0.95);
	ALBEDO = K_HAZE(c);
	ALPHA = clamp(max(max(cloud, rim * 0.6), max(max(line, spot), through * 0.55)), 0.0, 1.0);
}
