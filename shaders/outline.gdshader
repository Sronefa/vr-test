shader_type spatial;
render_mode unshaded, cull_front;

uniform float width = 0.08;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = vec3(0.07, 0.04, 0.09);
}
