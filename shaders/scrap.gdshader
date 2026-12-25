shader_type spatial;
render_mode specular_disabled;

// Food scraps, all from one pair of pictures (tools/scraps.py). The normals are stored as
// directions of the object itself, so the few triangles look like the full sculpture.
uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normals : filter_linear_mipmap, repeat_disable;
uniform vec3 shadow : source_color = vec3(0.8, 0.62, 0.78);

varying float wet;

void fragment() {
	vec4 c = texture(colors, UV);
	vec3 n = texture(normals, UV).xyz * 2.0 - 1.0;
	if (dot(n, n) > 0.2) {
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	}
	ALBEDO = c.rgb;
	wet = c.a;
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
