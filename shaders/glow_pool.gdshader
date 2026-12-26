shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

// Light of a flame on the ground below it, lying flat.
uniform vec3 light = vec3(0.0);

void fragment() {
	float near = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	ALBEDO = light * near * near;
}
