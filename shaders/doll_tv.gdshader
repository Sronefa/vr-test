shader_type spatial;
render_mode unshaded, shadows_disabled;

// The small television in the dollhouse.
uniform sampler2D shows : source_color, filter_linear;  // 4 by 3 frames
uniform sampler2D live : source_color, filter_linear;
uniform sampler2D game : source_color, filter_nearest;
uniform int mode = 0;  // 0 off, 1 a frame, 2 live, 3 only noise, 4 the console, 5 the spiral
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
		} else if (mode == 4) {
			color = texture(game, clamp(uv, 0.005, 0.995)).rgb;
		} else if (mode == 5) {
			// Two arms that run into the middle, slowly.
			vec2 d = c * vec2(1.33, 1.0);
			float r = length(d);
			float arm = sin(2.0 * atan(d.y, d.x) + 34.0 * pow(r, 0.7) - mod(TIME, 62.831853) * 2.2);
			color = mix(vec3(0.05, 0.0, 0.09), mix(vec3(0.95, 0.12, 0.6), vec3(0.42, 0.1, 0.95), smoothstep(0.0, 0.5, r)), smoothstep(-0.25, 0.25, arm));
			color = mix(vec3(0.02, 0.0, 0.03), color, smoothstep(0.015, 0.03, r));
		}
		float dim = texture(shows, (vec2(2.0, 2.0) + clamp(uv, 0.01, 0.99)) / vec2(4.0, 3.0)).r;
		vec3 storm = vec3(mix(grain * 0.75, grain * 0.35 + dim * 0.65, ghost));
		color = mix(color, storm, mode == 3 ? 1.0 : snow);
		color *= 0.86 + 0.14 * sin(uv.y * 420.0);
		color *= 1.0 - 1.1 * dot(c, c);
	}
	ALBEDO = color;
}
