// Light hanging in the air between the window and the floor. How bright it is depends on
// how far you look through the slanted box, which is a sum and needs no depth texture.
uniform vec3 light = vec3(0.0);
uniform vec2 low;
uniform vec2 high;
global uniform float kitchen_unit;

varying vec3 at;

vec3 unslant(vec3 p, float moves) {
	// Along the beam in z, and where in the window it came through in x and y.
	float far = p.z + 29.4 * moves;
	return vec3(p.xy - vec2(0.22, -0.8) * far, far);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / kitchen_unit;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD / kitchen_unit;
	vec3 o = unslant(eye, 1.0);
	vec3 d = unslant(at - eye, 0.0);
	d += vec3(equal(d, vec3(0.0))) * 0.0001;
	vec3 a = (vec3(low, 0.4) - o) / d;
	vec3 b = (vec3(high, 52.0) - o) / d;
	vec3 first = min(a, b);
	vec3 last = max(a, b);
	float enter = max(max(first.x, first.y), max(first.z, 0.0));
	float leave = min(min(last.x, last.y), last.z);
	// The floor ends it.
	if (at.y < eye.y) {
		leave = min(leave, eye.y / max(eye.y - at.y, 0.0001));
	}
	float through = max(0.0, leave - enter) * distance(at, eye);
	float middle = o.z + d.z * (enter + leave) * 0.5;
	float glow = 1.0 - exp(-through * 0.09);
	ALBEDO = light * glow * mix(1.0, 0.3, clamp(middle / 45.0, 0.0, 1.0));
}
