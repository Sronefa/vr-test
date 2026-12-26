shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Strips of light in up to two colours: white points shine in the first, black ones in the second.
uniform vec3 one = vec3(0.3);
uniform vec3 two = vec3(0.3);

void fragment() {
	ALBEDO = mix(two, one, COLOR.r);
}
