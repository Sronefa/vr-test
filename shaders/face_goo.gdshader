shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Snot and spit on your face, on a piece of a sphere around your head. There is no picture
// of the room to blur on the headset, so it hides detail the way thick glass jelly does:
// milky, uneven, with bright rims.
uniform sampler2D thick : filter_linear, repeat_disable;  // snot and spit
uniform sampler2D speckle : filter_linear_mipmap, repeat_enable;
uniform vec3 around : source_color = vec3(1.0);  // the light where you are
uniform vec2 span = vec2(1.12, 0.98);

void vertex() {
	vec2 a = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * span;
	VERTEX = vec3(sin(a.x) * cos(a.y), sin(a.y), -cos(a.x) * cos(a.y)) * 0.38;
}

float height(vec2 uv, float bumps) {
	return dot(texture(thick, uv).rg, vec2(1.0, 0.8)) + bumps;
}

void fragment() {
	vec2 wander = vec2(sin(UV.y * 9.0 + TIME * 0.4), cos(UV.x * 8.0 + TIME * 0.3)) * 0.006;
	vec2 uv = UV + wander;
	vec2 grain = vec2(UV.x * 2.6, UV.y * 1.5 - TIME * 0.006);
	float a = texture(speckle, grain).r - 0.5;
	vec2 has = texture(thick, uv).rg;
	float h = height(uv, a * 0.55);
	// The slope decides where it shines.
	float e = 0.012;
	float hx = height(uv + vec2(e, 0.0), (texture(speckle, grain + vec2(e * 2.6, 0.0)).r - 0.5) * 0.55) - h;
	float hy = height(uv + vec2(0.0, e), (texture(speckle, grain + vec2(0.0, e * 1.5)).r - 0.5) * 0.55) - h;
	vec2 slope = vec2(hx, hy) * 5.0;
	float green = has.r / max(has.r + has.g, 0.001);
	float lump = smoothstep(0.26, 0.42, h) * step(0.02, has.r + has.g);
	float film = smoothstep(0.02, 0.15, has.r + has.g);
	float rim = lump * smoothstep(0.75, 0.3, h);
	vec3 jelly = mix(vec3(0.8, 0.88, 0.92), mix(vec3(0.42, 0.68, 0.1), vec3(0.72, 0.86, 0.28), smoothstep(0.35, 1.0, h)), green);
	vec3 color = mix(jelly, jelly * mix(vec3(0.62, 0.7, 0.78), vec3(0.5, 0.55, 0.3), green), rim * 0.75);
	color *= 0.88 + 0.35 * clamp(slope.y * 0.5 - slope.x * 0.25, -0.5, 0.5);
	float glint = smoothstep(0.55, 0.8, slope.y - slope.x * 0.6) * lump;
	color = mix(color, vec3(1.0), glint * 0.9);
	float body = mix(0.2, 0.72, green) + 0.16 * smoothstep(0.4, 0.9, h);
	ALBEDO = color * around;
	ALPHA = clamp(max(lump * body, film * mix(0.07, 0.22, green)) + glint * mix(0.55, 0.2, green), 0.0, 0.93);
}
