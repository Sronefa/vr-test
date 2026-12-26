shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

#include "snot.gdshaderinc"

// Snot that has landed: a square that rises into the shape in the picture (props/snot.png,
// made by tools/draw_snot.py). It bursts outward, and then runs down for as long as it takes.
// INSTANCE_CUSTOM: which of the four shapes, when it landed, how high it stands, and how
// much of it is left. A splat that is not one of many has the same in `alone`.
uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;
uniform bool many = true;
uniform vec4 alone = vec4(0.0, 0.0, 0.1, 1.0);
uniform float now = 0.0;
uniform float fade = 1.0;

varying vec3 world;
varying flat vec4 what;
varying flat mat3 turn;

vec2 cell(vec2 uv) {
	return (clamp(uv, 0.004, 0.996) + vec2(mod(what.x, 2.0), floor(what.x / 2.0))) * 0.5;
}

float height(vec4 shape) {
	float age = now - what.y;
	float front = 0.36 * clamp(age / 0.22, 0.0, 1.0) + 0.7 * clamp((age - 0.3) / 9.0, 0.0, 1.0);
	float there = smoothstep(shape.g - 0.05, shape.g + 0.01, front);
	return max(0.0, shape.r * there - (1.0 - what.w) * 0.75);
}

void vertex() {
	what = many ? INSTANCE_CUSTOM : alone;
	turn = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	VERTEX.y += height(textureLod(shapes, cell(UV), 1.5)) * what.z;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	K_LOOSE_VERTEX(world / house_unit, turn[1], turn[1])
}

void fragment() {
	vec2 at = cell(UV);
	vec4 shape = texture(shapes, at);
	float h = height(shape);
	float e = 0.0022;
	float hx = height(texture(shapes, cell(UV + vec2(e * 2.0, 0.0)))) - height(texture(shapes, cell(UV - vec2(e * 2.0, 0.0))));
	float hy = height(texture(shapes, cell(UV + vec2(0.0, e * 2.0)))) - height(texture(shapes, cell(UV - vec2(0.0, e * 2.0))));
	vec3 n = normalize(turn * vec3(-hx * 5.0, 1.0, -hy * 5.0));
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec4 c = snot(n, eye, h, shape.b, shape.a, snot_light(world, n));
	// Dark where it meets the floor: its own small shadow.
	float edge = smoothstep(0.02, 0.09, h);
	ALBEDO = c.rgb * mix(0.55, 1.0, smoothstep(0.03, 0.26, h));
	ALPHA = c.a * edge * fade;
	ALBEDO = K_HAZE(ALBEDO);
}
