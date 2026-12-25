shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

// The same jar from outside: clear in the middle, green and bright at the edges.
void fragment() {
	float edge = 1.0 - max(0.0, dot(NORMAL, VIEW));
	float glint = smoothstep(0.93, 0.97, dot(reflect(-VIEW, NORMAL), normalize(vec3(-0.45, 0.35, 0.82))));
	ALBEDO = mix(mix(vec3(0.62, 0.8, 0.76), vec3(0.4, 0.62, 0.56), smoothstep(0.5, 0.9, edge)), vec3(1.0), glint);
	ALPHA = max(mix(0.14, 0.75, pow(edge, 2.5)), glint * 0.7);
}
