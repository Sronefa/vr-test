shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

// What a strip of light throws on the wall behind it. Colours as in strip.gdshader.
uniform vec3 one = vec3(0.0);
uniform vec3 two = vec3(0.0);

void fragment() {
	ALBEDO = mix(two, one, COLOR.r) * COLOR.a * COLOR.a;
}
