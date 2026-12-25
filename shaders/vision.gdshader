shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Drawn on a sphere around the head, so it lines up in both eyes. The sphere is only
// closed when everything goes dark: otherwise it leaves out the clear middle of the view,
// which would cost as much to draw as the dark edges.
uniform vec3 tint = vec3(0.0);
uniform float narrow = 0.0;
uniform float blackout = 0.0;

varying vec3 dir;

void vertex() {
	float clear = blackout > 0.0 ? 0.0 : max(0.0, mix(1.3, 0.0, narrow) - 0.03);
	float from_middle = mix(clear, PI, UV.y);
	float around = UV.x * TAU;
	dir = vec3(sin(from_middle) * cos(around), sin(from_middle) * sin(around), -cos(from_middle));
	VERTEX = dir * 0.4;
}

void fragment() {
	float angle = acos(clamp(-normalize(dir).z, -1.0, 1.0));
	float inner = mix(1.3, 0.0, narrow);
	float edge = smoothstep(inner, inner + 0.45, angle) * smoothstep(0.0, 0.05, narrow);
	ALBEDO = mix(tint, vec3(0.0), max(blackout, edge * narrow));
	ALPHA = max(edge, blackout);
}
