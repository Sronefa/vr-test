shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

// A soft glow around a lamp or a screen, always turned toward you.
uniform vec3 light = vec3(0.0);

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - middle);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to_eye));
	vec3 up = cross(to_eye, side);
	// A little nearer than the lamp, so that the lamp doesn't cut it in half.
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(middle + side * VERTEX.x + up * VERTEX.y + to_eye * length(VERTEX.xy) * 0.35, 1.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float glow = max(0.0, 1.0 - r);
	ALBEDO = light * (glow * glow * 0.55 + 0.35 * smoothstep(0.36, 0.3, r) * glow);
}
