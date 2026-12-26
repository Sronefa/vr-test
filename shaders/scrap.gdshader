shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

#include "house_light.gdshaderinc"

// Food scraps, all from one pair of pictures (tools/scraps.py). The normals are stored as
// directions of the object itself, so the few triangles look like the full sculpture.
uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normals : filter_linear_mipmap, repeat_disable;
uniform vec3 shadow : source_color = vec3(0.8, 0.62, 0.78);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	K_LOOSE_VERTEX(world_pos / house_unit, world_n, world_n)
}

// Light or shade, nothing in between.
vec3 k_band(float turned) {
	return mix(shadow, vec3(1.0), smoothstep(0.52, 0.545, turned * 0.5 + 0.5));
}

void fragment() {
	vec4 c = texture(colors, UV);
	vec3 n = texture(normals, UV).xyz * 2.0 - 1.0;
	n = dot(n, n) > 0.2 ? normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz) : normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 p = world_pos / house_unit;
	// Only what is really wet gets a small, clean spot of light.
	vec3 to_light = r_room < 0.0 ? house_old_way : (house_lamp_level > 0.5 ? normalize(r_lamp.xyz - p) : -r_way);
	float shine = dot(n, normalize(to_light + normalize(CAMERA_POSITION_WORLD - world_pos)));
	float spot = smoothstep(0.988, 0.991, shine) * step(0.65, c.a) * 0.3;
	if (r_room >= 0.0) {
		vec3 light = k_loose(p, n) * 0.82;  // or bread turns white in the sun
		ALBEDO = k_calm(c.rgb * light) + spot * light;
	} else {
		ALBEDO = c.rgb * K_OLD(p, n) + spot * k_as_seen(house_old_sun);
	}
	ALBEDO = K_HAZE(ALBEDO);
}
