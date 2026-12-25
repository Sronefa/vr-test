shader_type spatial;
render_mode specular_disabled;

#include "house_light.gdshaderinc"

// Food scraps, all from one pair of pictures (tools/scraps.py). The normals are stored as
// directions of the object itself, so the few triangles look like the full sculpture.
uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normals : filter_linear_mipmap, repeat_disable;
uniform vec3 shadow : source_color = vec3(0.8, 0.62, 0.78);

varying float wet;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(colors, UV);
	vec3 n = texture(normals, UV).xyz * 2.0 - 1.0;
	n = dot(n, n) > 0.2 ? normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz) : normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c.rgb;
	wet = c.a;
	vec3 p = world_pos / house_unit;
	int room = k_room(p);
	if (room >= 0) {
		vec3 to_light = house_lamp_level > 0.5 ? normalize(K_LAMP[room].xyz - p) : normalize(-k_way(room, K_FALL[room]));
		vec3 light = k_loose(room, p, n) * 0.82;  // or bread turns white in the sun
		float shine = dot(n, normalize(to_light + normalize(CAMERA_POSITION_WORLD - world_pos)));
		EMISSION = k_calm(c.rgb * light) + smoothstep(0.988, 0.991, shine) * step(0.65, wet) * light * 0.3;
		ALBEDO = vec3(0.0);
		wet = 0.0;
	}
	ROUGHNESS = 1.0;
}

void light() {
	// Light or shade, nothing in between.
	float wrap = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	vec3 band = mix(shadow, vec3(1.0), smoothstep(0.52, 0.545, wrap));
	DIFFUSE_LIGHT += band * LIGHT_COLOR * ATTENUATION / PI;
	// Only what is really wet gets a small, clean spot of light.
	float shine = dot(NORMAL, normalize(LIGHT + VIEW));
	SPECULAR_LIGHT += smoothstep(0.988, 0.991, shine) * step(0.65, wet) * LIGHT_COLOR * ATTENUATION * 0.3;
}
