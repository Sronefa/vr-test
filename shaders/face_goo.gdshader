shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Snot and spit on your face, on a piece of a sphere around your head. Snot hides detail the
// way thick glass jelly does: milky, uneven, with bright rims. Spit has no color of its own,
// it bends `behind`, a tiny picture of the room stretched until it is out
// of focus. It covers all of both eyes, so every look into a picture counts here.
uniform sampler2D snot_map : filter_linear, repeat_disable;  // how thick it is
uniform sampler2D spit_map : filter_linear, repeat_disable;
uniform sampler2D speckle : filter_linear_mipmap, repeat_enable;
uniform sampler2D slime : filter_linear_mipmap, repeat_enable;  // see tools/draw_slime.py
uniform sampler2D behind : source_color, filter_linear, repeat_disable, hint_default_white;
uniform vec2 behind_wide = vec2(1.0);
uniform mat3 behind_turn = mat3(1.0);  // from the world to how you looked when it was taken
uniform float dry = 0.0;
uniform float flow = 0.0;  // seconds it has been running down
uniform vec3 around : source_color = vec3(1.0);  // the light where you are
uniform vec2 span = vec2(1.12, 0.98);

const float CLEAREST = 0.42;  // how much of the spit is left in the middle

varying vec3 way;

void vertex() {
	vec2 a = (UV * 2.0 - 1.0) * vec2(1.0, -1.0) * span;
	VERTEX = vec3(sin(a.x) * cos(a.y), sin(a.y), -cos(a.x) * cos(a.y)) * 0.38;
	way = behind_turn * mat3(MODEL_MATRIX) * VERTEX;
}

// Smooth where the usual filter shows its squares: four looks, each between four dots.
vec3 out_of_focus(vec2 uv) {
	vec2 size = vec2(textureSize(behind, 0));
	vec2 at = uv * size - 0.5;
	vec2 f = fract(at);
	at -= f;
	vec2 a = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 d = f * f * f / 6.0;
	vec2 b = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 c = 1.0 - a - b - d;
	vec2 g = a + b;
	vec2 h = c + d;
	vec2 low = (at - 0.5 + b / g) / size;
	vec2 high = (at + 1.5 + d / h) / size;
	return (texture(behind, low).rgb * g.x + texture(behind, vec2(high.x, low.y)).rgb * h.x) * g.y
			+ (texture(behind, vec2(low.x, high.y)).rgb * g.x + texture(behind, high).rgb * h.x) * h.y;
}

vec4 slimy(vec2 at, float much) {
	// Drops, strings and foam sag slowly. Under them a smeared film runs at its own pace: the
	// same picture once more, but coarse.
	vec4 drops = texture(slime, at * vec2(1.14, 1.0) - vec2(0.0, flow * 0.006));
	vec2 film = texture(slime, at * vec2(1.9, 1.3) - vec2(-0.31, flow * 0.02), 3.5).xy - 0.5;
	vec2 bend = drops.xy - 0.5;
	// Through a drop you see the room upside down.
	vec2 uv = way.xy / max(0.05, -way.z) / behind_wide * vec2(0.5, -0.5) + 0.5;
	vec3 seen = out_of_focus(uv + (bend * 0.62 + film * 0.12) * (1.0 - 0.7 * dry)) * around;
	float light = dot(seen, vec3(0.35, 0.45, 0.2));
	vec3 white = vec3(0.92, 0.97, 1.0) * (0.45 + 0.75 * light) * around;
	float tone = (drops.a - 0.5) * 2.0 * (1.0 - 0.6 * dry);
	vec3 color = mix(seen, white, 0.05 + 0.32 * dry);
	color *= 1.0 + 0.7 * min(tone, 0.0) + 0.25 * film.y;
	color = mix(color, white * 1.15, max(tone, 0.0) * 0.8);
	color = mix(color, white * 1.5, drops.b * 0.92 * (1.0 - dry));
	return vec4(color, smoothstep(0.06, 0.24, much + film.x * 0.2) * 0.97);
}

float height(vec2 uv, vec2 grain) {
	return texture(snot_map, uv).r + (texture(speckle, grain).r - 0.5) * 0.55;
}

// Its color, times how much of it there is, and that.
vec4 jelly(vec2 uv, vec2 grain, float has) {
	float h = height(uv, grain);
	// The slope decides where it shines.
	const float STEP = 0.012;
	float hx = height(uv + vec2(STEP, 0.0), grain + vec2(STEP * 2.6, 0.0)) - h;
	float hy = height(uv + vec2(0.0, STEP), grain + vec2(0.0, STEP * 1.5)) - h;
	vec2 slope = vec2(hx, hy) * 5.0;
	float lump = smoothstep(0.26, 0.42, h);
	float film = smoothstep(0.02, 0.15, has);
	float rim = lump * smoothstep(0.75, 0.3, h);
	vec3 green = mix(vec3(0.42, 0.68, 0.1), vec3(0.72, 0.86, 0.28), smoothstep(0.35, 1.0, h));
	vec3 color = mix(green, green * vec3(0.5, 0.55, 0.3), rim * 0.75);
	color *= 0.88 + 0.35 * clamp(slope.y * 0.5 - slope.x * 0.25, -0.5, 0.5);
	float glint = smoothstep(0.55, 0.8, slope.y - slope.x * 0.6) * lump;
	color = mix(color, vec3(1.0), glint * 0.9);
	float body = 0.72 + 0.16 * smoothstep(0.4, 0.9, h);
	float much = clamp(max(lump * body, film * 0.22) + glint * 0.2, 0.0, 0.93);
	return vec4(color * around * much, much);
}

void fragment() {
	vec2 uv = UV + vec2(sin(UV.y * 9.0 + TIME * 0.4), cos(UV.x * 8.0 + TIME * 0.3)) * 0.006;
	float snot = texture(snot_map, uv).r;
	float spit = texture(spit_map, uv).r;
	vec4 wet = spit > 0.02 ? slimy(UV, spit) : vec4(0.0);
	// Thinner where you look: there the room itself comes through, and it thickens to all sides.
	wet.a *= mix(CLEAREST, 1.0, smoothstep(0.12, 0.78, length((UV * 2.0 - 1.0) * vec2(1.0, 0.9))));
	// Snot on top of the spit.
	vec4 lumps = snot > 0.02 ? jelly(uv, vec2(UV.x * 2.6, UV.y * 1.5 - TIME * 0.006), snot) : vec4(0.0);
	ALPHA = lumps.a + wet.a * (1.0 - lumps.a);
	ALBEDO = (lumps.rgb + wet.rgb * wet.a * (1.0 - lumps.a)) / max(ALPHA, 0.001);
}
