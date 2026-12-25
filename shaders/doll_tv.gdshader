shader_type spatial;
render_mode unshaded, shadows_disabled;

// The small television in the dollhouse.
uniform sampler2D shows : source_color, filter_linear;  // 4 by 3 frames
uniform sampler2D live : source_color, filter_linear;
uniform int mode = 0;  // 0 off, 1 a frame, 2 live, 3 only noise
uniform float frame = 0.0;
uniform float snow = 0.0;  // how much noise lies over it
uniform float ghost = 0.0;  // the face in it

float noise(vec2 p, float t) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + t * 37.7) * 43758.5453);
}

void fragment() {
	// A tube bulges.
	vec2 c = UV - 0.5;
	vec2 uv = 0.5 + c * (0.94 + 0.22 * dot(c, c));
	float t = floor(mod(TIME, 50.0) * 18.0);
	float grain = noise(floor(uv * vec2(96.0, 72.0)), t);
	vec3 color = vec3(0.025, 0.035, 0.04);
	if (mode > 0) {
		if (mode == 1) {
			vec2 cell = vec2(mod(frame, 4.0), floor(frame / 4.0));
			color = texture(shows, (cell + clamp(uv, 0.01, 0.99)) / vec2(4.0, 3.0)).rgb;
		} else if (mode == 2) {
			color = dot(texture(live, uv).rgb, vec3(0.3, 0.55, 0.15)) * vec3(0.65, 1.25, 0.8) + 0.03;
		}
		float dim = texture(shows, (vec2(2.0, 2.0) + clamp(uv, 0.01, 0.99)) / vec2(4.0, 3.0)).r;
		vec3 storm = vec3(mix(grain * 0.75, grain * 0.35 + dim * 0.65, ghost));
		color = mix(color, storm, mode == 3 ? 1.0 : snow);
		color *= 0.86 + 0.14 * sin(uv.y * 420.0);
		color *= 1.0 - 1.1 * dot(c, c);
	}
	ALBEDO = color;
}
