shader_type spatial;
render_mode specular_disabled;

// Food scraps, all from one pair of pictures (tools/scraps.py). The normals are stored as
// directions of the object itself, so the few triangles look like the full sculpture.
uniform sampler2D colors : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normals : filter_linear_mipmap, repeat_disable;
uniform vec3 half_shadow : source_color = vec3(0.86, 0.76, 0.86);
uniform vec3 deep_shadow : source_color = vec3(0.62, 0.5, 0.7);

varying float wet;

void fragment() {
	float edge = 1.0 - max(0.0, dot(normalize(NORMAL), VIEW));
	vec4 c = texture(colors, UV);
	vec3 n = texture(normals, UV).xyz * 2.0 - 1.0;
	if (dot(n, n) > 0.2) {
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	}
	// A thin bright rim, as on the characters.
	ALBEDO = c.rgb * (1.0 + 0.22 * smoothstep(0.66, 0.84, edge));
	wet = c.a;
	ROUGHNESS = 1.0;
}

void light() {
	float wrap = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float lit = smoothstep(0.6, 0.7, wrap);
	float mid = smoothstep(0.34, 0.44, wrap);
	vec3 band = mix(mix(deep_shadow, half_shadow, mid), vec3(1.0), lit);
	DIFFUSE_LIGHT += band * LIGHT_COLOR * ATTENUATION / PI;
	// Wet and greasy places shine in hard-edged spots.
	float shine = dot(NORMAL, normalize(LIGHT + VIEW));
	float spot = smoothstep(0.972, 0.982, shine) * 0.7 + smoothstep(0.88, 0.94, shine) * 0.12;
	SPECULAR_LIGHT += spot * smoothstep(0.2, 0.8, wet) * LIGHT_COLOR * ATTENUATION * 0.42;
}
