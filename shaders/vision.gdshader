shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Drawn on a sphere around the head, so it lines up in both eyes. The sphere is only
// closed when everything goes dark: otherwise it leaves out the clear middle of the view,
// which would cost as much to draw as the dark edges.
uniform vec3 tint = vec3(0.0);
uniform float narrow = 0.0;
uniform float blackout = 0.0;
// 0 is open, 1 is almost closed eyes: a wide, low opening with soft edges.
uniform float slit = 0.0;
const float SOFT = 2.6; // how far the edge fades, in heights of the opening

varying vec3 dir;

// How far `way` from the middle of the view is, next to where the opening ends that way.
float shut(vec2 way) {
	return length(way / vec2(2.2 * pow(0.33, slit), 1.4 * pow(0.045, slit)));
}

void vertex() {
	float clear = blackout > 0.0 ? 0.0 : max(0.0, mix(1.3, 0.0, narrow) - 0.03);
	float around = UV.x * TAU;
	if (slit > 0.0) {
		clear = min(clear, max(0.0, 1.0 / shut(vec2(cos(around), sin(around))) - 0.01));
	}
	float from_middle = mix(clear, PI, UV.y);
	dir = vec3(sin(from_middle) * cos(around), sin(from_middle) * sin(around), -cos(from_middle));
	VERTEX = dir * 0.4;
}

void fragment() {
	vec3 at = normalize(dir);
	float angle = acos(clamp(-at.z, -1.0, 1.0));
	float inner = mix(1.3, 0.0, narrow);
	float edge = smoothstep(inner, inner + 0.45, angle) * smoothstep(0.0, 0.05, narrow);
	if (slit > 0.0) {
		float closed = smoothstep(1.0, SOFT, shut(at.xy / max(length(at.xy), 0.0001) * angle)) * smoothstep(0.0, 0.1, slit);
		edge = 1.0 - (1.0 - edge) * (1.0 - closed);
	}
	ALBEDO = mix(tint, vec3(0.0), max(max(blackout, edge * narrow), slit));
	ALPHA = max(edge, blackout);
}
