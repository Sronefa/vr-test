shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Drawn on a sphere around the head, so it lines up in both eyes.
uniform vec3 tint = vec3(0.0);
uniform float narrow = 0.0;
uniform float blackout = 0.0;

varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	float angle = acos(clamp(-normalize(dir).z, -1.0, 1.0));
	float inner = mix(1.3, 0.0, narrow);
	float edge = smoothstep(inner, inner + 0.45, angle) * smoothstep(0.0, 0.05, narrow);
	ALBEDO = mix(tint, vec3(0.0), max(blackout, edge * narrow));
	ALPHA = max(edge, blackout);
}
