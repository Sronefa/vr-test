shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

// The glow around a small flame, always turned toward you. It fades when you hold the flame
// near your face, so that you can see past it.
uniform vec3 light = vec3(0.0);

varying float v_far;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	v_far = smoothstep(0.35, 1.8, distance(CAMERA_POSITION_WORLD, middle));
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - middle);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to_eye));
	vec3 up = cross(to_eye, side);
	// A little nearer than the lamp, so that the lamp doesn't cut it in half.
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(middle + side * VERTEX.x + up * VERTEX.y + to_eye * length(VERTEX.xy) * 0.35, 1.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float glow = max(0.0, 1.0 - r);
	ALBEDO = light * glow * glow * mix(0.3, 0.9, v_far);
}
