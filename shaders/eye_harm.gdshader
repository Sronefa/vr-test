shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// What has been done to your eyes. It hangs in front of them like vision.gdshader, but it can be
// in one of them only. Nothing here is a real blur, which a headset can't afford: a cloudy film
// takes the contrast away instead.
uniform float mono = 0.0;  // 1 on a screen, where both eyes are the same
uniform int side = -1;  // the hurt eye: 0 left, 1 right
uniform float hurt = 0.0;  // 1 with the needle just out, and about a half for good
uniform float flood = 0.0;  // blood running over it
uniform float print_ = 0.0;  // of her toe, in the middle
uniform float dry = 0.0;  // both eyes, taped open
uniform float press = 0.0;  // both eyes, pressed until there is nothing but colours
uniform sampler2D speckle : filter_linear_mipmap, repeat_enable;

varying vec3 dir;
varying float mine;

void vertex() {
	float eye = float(VIEW_INDEX);
	mine = side < 0 ? 0.0 : mix(eye == float(side) ? 1.0 : 0.0, 0.55, mono);
	dir = VERTEX;
	if (mine <= 0.0 && print_ <= 0.0 && dry <= 0.0 && press <= 0.0) {
		VERTEX = vec3(0.0);  // nothing to draw in this eye
	}
}

void fragment() {
	vec3 at = normalize(dir);
	float angle = acos(clamp(-at.z, -1.0, 1.0));
	vec2 on = at.xy / max(0.0001, length(at.xy)) * angle;
	float cloud = texture(speckle, on * 0.22 + vec2(TIME * 0.004, 0.0)).r;
	float fine = texture(speckle, on * 0.9).r;
	// Premixed: how much light is added, and how much of the world is left.
	vec3 add = vec3(0.0);
	float left = 1.0;
	float h = hurt * mine;
	if (h > 0.0) {
		float film = h * (0.34 + 0.5 * smoothstep(0.35, 0.75, cloud));
		add = mix(add, vec3(0.62, 0.3, 0.29), film);
		left *= 1.0 - film;
		// Red from the edge in, with burst veins that reach further.
		float vein = smoothstep(0.045, 0.0, abs(fine - 0.5)) * smoothstep(0.25, 0.9, angle);
		float edge = smoothstep(0.3, 1.0, angle + 0.25 * (cloud - 0.5)) * h * 1.15;
		float red = clamp(max(edge, vein * h * 1.3), 0.0, 0.97);
		add = mix(add, vec3(0.36, 0.0, 0.015), red);
		left *= 1.0 - red;
		float run = clamp(flood * 1.6 - 0.5 * smoothstep(0.3, 0.7, texture(speckle, vec2(on.x * 0.5, on.y * 0.12 + TIME * 0.05)).r), 0.0, 1.0);
		add = mix(add, vec3(0.3, 0.0, 0.01), run);
		left *= 1.0 - run;
	}
	if (print_ > 0.0) {
		// The ball of her big toe, ridges and all, a little below the middle.
		vec2 p = (on + vec2(0.0, 0.03)) / vec2(0.27, 0.34);
		float in_it = smoothstep(1.0, 0.72, length(p) + 0.12 * (cloud - 0.5));
		float ridge = 0.5 + 0.5 * sin(length(p * vec2(1.0, 0.8) + vec2(0.0, 0.35)) * 34.0 + cloud * 5.0);
		float dark = in_it * print_ * (0.55 + 0.4 * ridge) * 0.92;
		add = mix(add, vec3(0.05, 0.02, 0.05), dark);
		left *= 1.0 - dark;
	}
	if (dry > 0.0) {
		float film = dry * (0.25 + 0.55 * smoothstep(0.3, 0.7, cloud));
		add = mix(add, vec3(0.93, 0.86, 0.82), film);
		left *= 1.0 - film;
		float vein = 0.55 * smoothstep(0.022, 0.0, abs(fine - 0.5)) * smoothstep(0.3, 0.85, angle) + 0.85 * smoothstep(0.55, 1.1, angle);
		float red = clamp(vein * dry * 0.9, 0.0, 0.9);
		add = mix(add, vec3(0.62, 0.07, 0.05), red);
		left *= 1.0 - red;
	}
	if (press > 0.0) {
		// What you see with something pushed into them: slow blots and rings, in no colour there is.
		float a = texture(speckle, on * 0.5 + vec2(TIME * 0.03, -TIME * 0.02)).r;
		float ring = 0.5 + 0.5 * sin(angle * 16.0 - TIME * 2.6 + a * 9.0);
		vec3 blot = mix(vec3(0.02, 0.0, 0.05), mix(vec3(0.1, 0.5, 0.2), vec3(0.6, 0.12, 0.5), a), smoothstep(0.35, 0.8, a * 0.7 + ring * 0.4));
		blot *= 0.8 + 0.25 * sin(TIME * 1.7 + fine * 6.0);
		float much = smoothstep(0.0, 0.75, press + 0.35 * (angle - 0.5) * press);
		much = mix(much, 1.0, smoothstep(0.85, 1.0, press));
		add = mix(add, blot, much);
		left *= 1.0 - much;
	}
	ALPHA = 1.0 - left;
	ALBEDO = ALPHA > 0.001 ? add / ALPHA : vec3(0.0);
}
