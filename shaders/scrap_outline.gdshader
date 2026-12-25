shader_type spatial;
render_mode unshaded, cull_front;

// A line around a scrap, in a dark tone of its own colour. Hairs and threads get none.
uniform sampler2D colors : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normals : filter_nearest, repeat_disable;
uniform float width = 0.009;

void vertex() {
	vec3 n = textureLod(normals, UV, 0.0).xyz * 2.0 - 1.0;
	// Thinner up close, so that food in your hand doesn't get a thick border.
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float fine = UV.y > 5.0 / 6.0 ? 0.5 : 1.0;  // the tiny ones are in the last row of the picture
	VERTEX += NORMAL * width * fine * clamp(away * 0.6, 0.35, 1.0) * step(0.2, dot(n, n));
}

void fragment() {
	ALBEDO = texture(colors, UV).rgb * vec3(0.3, 0.2, 0.26);
}
