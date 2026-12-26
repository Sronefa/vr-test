shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, skip_vertex_transform, fog_disabled;

#include "snot.gdshaderinc"

// Snot in the air: lumps that wobble and drag a tail, and the strands between them.
// A lump is a ball; INSTANCE_CUSTOM holds what makes it different and how long its tail is.
// A strand is a tube from z 0 to 1. It has no transform: the columns of its matrix are where
// it bends to, where it ends, how thick it is at three places, and where it begins.
uniform bool strand = false;
uniform sampler2D shapes : filter_linear_mipmap, repeat_disable;
uniform float fade = 1.0;

varying vec3 world;
varying vec3 world_n;
varying vec3 inner;

void lump(inout vec3 p, inout vec3 n, float seed, float tail) {
	vec3 a = vec3(2.3, 1.1, -1.7);
	vec3 b = vec3(-1.4, 3.1, 2.2);
	vec3 c = vec3(4.3, -2.9, 3.7);
	vec3 at = vec3(dot(a, p) + seed + TIME * 5.0, dot(b, p) + seed * 1.7 - TIME * 4.0, dot(c, p) + seed * 2.3);
	vec3 slope = a * cos(at.x) * 0.2 + b * cos(at.y) * 0.16 + c * cos(at.z) * 0.08;
	float out_by = 1.0 + 0.2 * sin(at.x) + 0.16 * sin(at.y) + 0.08 * sin(at.z);
	n = normalize(n - (slope - n * dot(slope, n)) * 0.8);
	p *= out_by;
	// The tail is behind it, and thin.
	float behind = smoothstep(0.1, -1.0, p.y);
	p.xz *= 1.0 - 0.72 * behind * min(1.0, tail);
	p.y -= behind * behind * tail * 1.6;
	n = normalize(n + vec3(0.0, behind * min(1.0, tail) * 0.5, 0.0));
}

void vertex() {
	if (strand) {
		vec3 from = MODEL_MATRIX[3].xyz;
		vec3 bend = MODEL_MATRIX[0].xyz;
		vec3 to = MODEL_MATRIX[1].xyz;
		vec3 wide = MODEL_MATRIX[2].xyz;
		float s = VERTEX.z;
		vec3 on = mix(mix(from, bend, s), mix(bend, to, s), s);
		vec3 along = normalize(mix(bend - from, to - bend, s) + vec3(0.0, -0.00001, 0.0));
		vec3 side = normalize(cross(along, vec3(0.31, 0.17, 0.93)));
		vec3 out_way = side * VERTEX.x + cross(along, side) * VERTEX.y;
		float r = mix(mix(wide.x, wide.y, smoothstep(0.0, 0.45, s)), wide.z, smoothstep(0.6, 1.0, s));
		// It gathers in beads.
		float bead = sin(s * 17.0 + INSTANCE_CUSTOM.x) * sin(s * 7.3 + INSTANCE_CUSTOM.x * 2.0);
		r *= 1.0 + 0.9 * smoothstep(0.35, 1.0, bead);
		world = on + out_way * r;
		world_n = out_way;
		inner = vec3(s * 1.6, VERTEX.x * 0.2, INSTANCE_CUSTOM.x);
	} else {
		vec3 p = VERTEX;
		vec3 n = NORMAL;
		lump(p, n, INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y);
		inner = VERTEX;
		world = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
		world_n = normalize(mat3(MODEL_MATRIX) * n);
	}
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * world_n;
	K_LOOSE_VERTEX(world / house_unit, world_n, world_n)
}

void fragment() {
	vec3 n = normalize(world_n);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// The middle of one of the landed shapes has clots and bubbles enough for the inside.
	vec4 look = texture(shapes, vec2(0.22, 0.25) + inner.xy * vec2(0.065, 0.07));
	float face = clamp(dot(n, eye), 0.0, 1.0);
	float thick = strand ? 0.22 + 0.25 * face : 0.18 + 0.62 * face * (0.6 + 0.6 * look.r);
	vec4 c = snot(n, eye, thick, look.b, look.a, snot_light(world, n));
	ALBEDO = c.rgb;
	ALPHA = c.a * fade;
	ALBEDO = K_HAZE(ALBEDO);
}
