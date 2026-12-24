shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

// Ink lines tinted by the surface they surround. They get thinner up close, so a
// foot next to your face doesn't grow a thick black border.
uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 ink : source_color = vec3(0.32, 0.2, 0.26);
uniform float width = 0.0016;
uniform float full_at = 60.0;

void vertex() {
	float away = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float w = width * clamp(away / full_at, 0.04, 1.6);
	// Sit slightly behind the surface, so thin cloth doesn't show its own ink.
	vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX += normalize(NORMAL) * w + normalize(VERTEX - eye) * w * 3.0;
}

void fragment() {
	ALBEDO = texture(albedo, UV).rgb * ink;
}
