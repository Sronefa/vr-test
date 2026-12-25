shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Snot and spit on your face, on a piece of a sphere around your head. Snot hides detail the
// way thick glass jelly does: milky, uneven, with bright rims. Through spit you see `behind`,
// a tiny picture of the room stretched until it is out of focus: that is the blur.
uniform sampler2D thick : filter_linear, repeat_disable;  // snot and spit
uniform sampler2D speckle : filter_linear_mipmap, repeat_enable;
uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;
uniform sampler2D behind : source_color, filter_linear, repeat_disable, hint_default_white;
uniform vec2 behind_wide = vec2(1.0);
uniform mat3 behind_turn = mat3(1.0);  // from the world to how you looked when it was taken
uniform float dry = 0.0;
uniform vec3 around : source_color = vec3(1.0);  // the light where you are
uniform vec2 span = vec2(1.12, 0.98);

varying vec3 way;

void vertex() {
	vec2 a = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * span;
	VERTEX = vec3(sin(a.x) * cos(a.y), sin(a.y), -cos(a.x) * cos(a.y)) * 0.38;
	way = behind_turn * mat3(MODEL_MATRIX) * VERTEX;
}

float height(vec2 uv, float bumps) {
	return texture(thick, uv).r + bumps;
}

vec3 out_of_focus(vec2 bend, float wide) {
	vec2 uv = way.xy / max(0.05, -way.z) / behind_wide * vec2(0.5, -0.5) + 0.5 + bend;
	vec3 sum = texture(behind, uv).rgb * 0.2;
	for (int i = 0; i < 4; i++) {
		vec2 a = vec2(cos(float(i) * 1.571 + 0.4), sin(float(i) * 1.571 + 0.4));
		sum += texture(behind, uv + a * wide).rgb * 0.12 + texture(behind, uv + a.yx * wide * 2.0).rgb * 0.08;
	}
	return sum;
}

// Spit: thick, stringy and full of small bubbles. Dry it is a dull, whitish crust.
vec4 spit(vec2 at, float much, vec2 grain) {
	vec2 e = vec2(0.012, 0.0);
	float n = texture(speckle, grain * 0.8).r;
	float sx = texture(speckle, grain * 0.8 + e.xy).r - n;
	float sy = texture(speckle, grain * 0.8 + e.yx).r - n;
	vec2 slope = vec2(sx, sy) * 5.0;
	// Threads that hang down through it.
	float thread = texture(speckle, vec2(at.x * 4.5, at.y * 0.35) + vec2(0.0, grain.y * 0.2)).r;
	float strings = smoothstep(0.11, 0.0, abs(thread - 0.5)) * smoothstep(0.4, 0.75, much);
	vec4 froth = texture(shapes, vec2(0.13, 0.15) + fract(at * vec2(2.3, 2.0) + slope * 0.02) * 0.2);
	float skin = (0.35 * smoothstep(0.1, 0.4, froth.a) + 0.3 * smoothstep(0.5, 1.0, froth.a)) * smoothstep(0.5, 0.9, much) * (1.0 - dry);
	vec3 seen = out_of_focus(slope * 0.022, mix(0.03, 0.055, much)) * around;
	float light = dot(seen, vec3(0.35, 0.45, 0.2));
	vec3 milk = vec3(0.86, 0.92, 0.95) * (0.25 + 0.9 * light) * around;
	vec3 color = mix(seen, milk, mix(0.1, 0.22, smoothstep(0.5, 1.0, much)) + 0.2 * dry * n);
	color *= 1.0 + 0.24 * clamp(slope.y * 0.6 - slope.x * 0.3, -0.5, 0.5);
	color = mix(color, milk * 1.25, max(strings * 0.16, skin * 0.5));
	float glint = smoothstep(0.42, 0.62, slope.y - slope.x * 0.6) * smoothstep(0.4, 0.8, much) * (1.0 - dry);
	color = mix(color, vec3(1.0) * around, glint * 0.7);
	// Cracks as it dries.
	float crack = smoothstep(0.02, 0.0, abs(texture(speckle, grain * 2.3).r - 0.5)) * dry;
	color = mix(color, milk * 1.3, crack * 0.3);
	return vec4(color, smoothstep(0.03, 0.3, much + (n - 0.5) * 0.12) * 0.97);
}

void fragment() {
	vec2 wander = vec2(sin(UV.y * 9.0 + TIME * 0.4), cos(UV.x * 8.0 + TIME * 0.3)) * 0.006;
	vec2 uv = UV + wander;
	vec2 grain = vec2(UV.x * 2.6, UV.y * 1.5 - TIME * 0.006);
	float a = texture(speckle, grain).r - 0.5;
	vec2 has = texture(thick, uv).rg;
	vec4 wet = has.g > 0.02 ? spit(UV, has.g, grain) : vec4(0.0);
	float h = height(uv, a * 0.55);
	// The slope decides where it shines.
	float e = 0.012;
	float hx = height(uv + vec2(e, 0.0), (texture(speckle, grain + vec2(e * 2.6, 0.0)).r - 0.5) * 0.55) - h;
	float hy = height(uv + vec2(0.0, e), (texture(speckle, grain + vec2(0.0, e * 1.5)).r - 0.5) * 0.55) - h;
	vec2 slope = vec2(hx, hy) * 5.0;
	float lump = smoothstep(0.26, 0.42, h) * step(0.02, has.r);
	float film = smoothstep(0.02, 0.15, has.r);
	float rim = lump * smoothstep(0.75, 0.3, h);
	vec3 jelly = mix(vec3(0.42, 0.68, 0.1), vec3(0.72, 0.86, 0.28), smoothstep(0.35, 1.0, h));
	vec3 color = mix(jelly, jelly * vec3(0.5, 0.55, 0.3), rim * 0.75);
	color *= 0.88 + 0.35 * clamp(slope.y * 0.5 - slope.x * 0.25, -0.5, 0.5);
	float glint = smoothstep(0.55, 0.8, slope.y - slope.x * 0.6) * lump;
	color = mix(color, vec3(1.0), glint * 0.9);
	float body = 0.72 + 0.16 * smoothstep(0.4, 0.9, h);
	float snot = clamp(max(lump * body, film * 0.22) + glint * 0.2, 0.0, 0.93);
	// Snot on top of the spit.
	float all = snot + wet.a * (1.0 - snot);
	ALBEDO = (color * around * snot + wet.rgb * wet.a * (1.0 - snot)) / max(all, 0.001);
	ALPHA = all;
}
