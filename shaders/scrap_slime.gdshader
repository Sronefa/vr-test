shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;

#include "house_light.gdshaderinc"

// Spit around a chewed scrap: you see the food through it, and it shines.
uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normals : filter_linear_mipmap, repeat_disable;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(colors, UV);
	vec3 n = texture(normals, UV).xyz * 2.0 - 1.0;
	if (dot(n, n) > 0.2) {
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	}
	// A drawn edge where the surface turns away, instead of an outline.
	float edge = 1.0 - max(0.0, dot(NORMAL, VIEW));
	float rim = smoothstep(0.6, 0.64, edge);
	ALBEDO = mix(c.rgb, vec3(0.42, 0.5, 0.45), rim * 0.75);
	// Hard-edged shine from above, wherever you look from: bright cores in wider pale bands.
	vec3 above = normalize((VIEW_MATRIX * vec4(0.3, 1.0, 0.2, 0.0)).xyz);
	float shine = dot(NORMAL, normalize(above + VIEW));
	float core = smoothstep(0.984, 0.988, shine);
	float band = smoothstep(0.945, 0.95, shine);
	ALBEDO = mix(ALBEDO, vec3(1.0), max(core, band * 0.4));
	ALPHA = max(max(c.a, rim * 0.8), max(core * 0.95, band * 0.6));
	EMISSION = vec3(0.45) * core;
	ROUGHNESS = 1.0;
	vec3 p = world_pos / house_unit;
	int room = k_room(p);
	if (room >= 0) {
		vec3 light = k_loose(room, p, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(0.0, 1.0, 0.0)));
		EMISSION = k_calm(ALBEDO * light) + 0.45 * core * light;
		ALBEDO = vec3(0.0);
	}
}

void light() {
	float wrap = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	DIFFUSE_LIGHT += mix(vec3(0.78, 0.82, 0.84), vec3(1.0), smoothstep(0.55, 0.58, wrap)) * LIGHT_COLOR * ATTENUATION / PI;
}
