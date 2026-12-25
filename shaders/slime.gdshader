shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;

#include "house_light.gdshaderinc"

// Thick green slime in the air and where it lands: see-through in the middle, darker at
// the edge, with a hard highlight.
uniform float thin = 0.0;  // 1 for the fine strings
uniform float fade = 1.0;

varying vec3 world;
varying vec3 world_n;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_n);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float face = max(0.0, dot(n, eye));
	vec3 color = mix(vec3(0.3, 0.5, 0.06), vec3(0.66, 0.85, 0.24), smoothstep(0.1, 0.8, face));
	color = mix(color, vec3(0.82, 0.93, 0.5), smoothstep(0.2, 0.9, n.y) * 0.45);
	int room = k_room(world / house_unit);
	if (room >= 0) {
		color *= k_loose(room, world / house_unit, n);
	}
	float glint = smoothstep(0.88, 0.94, dot(reflect(-eye, n), normalize(vec3(0.3, 0.85, 0.35))));
	ALBEDO = mix(color, vec3(1.0), glint);
	ALPHA = max(mix(0.92, 0.72, smoothstep(0.3, 1.0, face)) * mix(1.0, 0.8, thin), glint) * fade;
}
