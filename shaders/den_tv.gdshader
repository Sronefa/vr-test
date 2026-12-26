shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// The flat television in the mouse hole. A clean picture, unlike the one in the dollhouse.
uniform sampler2D picture : source_color, filter_linear;
uniform float power = 0.0;  // 0 off, 1 on; in between it opens from a line
uniform float weak = 0.0;  // the battery is nearly empty
uniform float snow = 0.0;

float grain(vec2 p, float t) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + t * 37.7) * 43758.5453);
}

void fragment() {
	vec3 dark = mix(vec3(0.02, 0.02, 0.032), vec3(0.06, 0.06, 0.09), smoothstep(0.45, 0.55, UV.x * 0.5 + UV.y * 0.6));
	vec3 c = dark;
	if (power > 0.0) {
		vec2 uv = UV;
		float t = floor(mod(TIME, 40.0) * 20.0);
		// Rows slip sideways when there is too little current.
		float slip = step(0.93 - 0.2 * weak, grain(vec2(floor(uv.y * 24.0), 1.0), floor(t / 3.0))) * weak;
		uv.x = clamp(uv.x + slip * 0.05, 0.002, 0.998);
		c = texture(picture, uv).rgb;
		c = mix(c, vec3(grain(floor(UV * vec2(320.0, 180.0)), t)) * 0.7, snow);
		c *= 1.0 - weak * 0.5 * step(0.6, grain(vec2(2.0, 3.0), floor(t / 2.0)));
		float open = smoothstep(0.0, 1.0, power);
		float line = step(abs(UV.y - 0.5), 0.5 * open + 0.004);
		c = mix(dark, mix(vec3(0.9, 0.95, 1.0), c, smoothstep(0.2, 1.0, power)), line);
	}
	ALBEDO = c;
}
