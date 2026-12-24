shader_type spatial;
render_mode unshaded, cull_back, blend_mix, shadows_disabled;
// A shiny surface. Only the one closest to you has a picture in it (scripts/mirror.gd);
// the picture belongs to a window, a part of the surface around where you stand.

uniform sampler2D picture : source_color, filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 0.0;
uniform float ripple = 0.0;  // water
uniform float bulge = 0.0;  // a bent surface squeezes the edges
uniform bool oval = false;
uniform vec3 window_at;
uniform vec3 window_right;  // divided by the width squared, so a dot product gives -0.5 to 0.5
uniform vec3 window_up;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 by = world - window_at;
	vec2 at = vec2(dot(by, window_right), dot(by, window_up));
	vec2 mid = UV - 0.5;
	at += mid * dot(mid, mid) * bulge;
	at += ripple * 0.006 * vec2(sin(world.x * 7.0 + TIME * 1.3), sin(world.z * 9.0 - TIME * 1.1));
	float edge = smoothstep(0.5, 0.36, max(abs(at.x), abs(at.y)));
	if (oval) {
		edge *= smoothstep(0.5, 0.46, length(mid));
	}
	// Seen from behind the glass, left and right are swapped.
	ALBEDO = texture(picture, vec2(0.5 - at.x, 0.5 - at.y)).rgb * tint;
	ALPHA = strength * edge;
}
