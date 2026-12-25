// Light hanging in the air between the window and the floor. How bright it is depends on
// how far you look through the slanted box, which is a sum and needs no depth texture.
uniform vec3 light = vec3(0.0);
uniform vec2 low;
uniform vec2 high;
uniform vec3 along;
uniform vec4 inward;
uniform vec2 fall;
uniform float reach = 52.0;
global uniform float house_unit;

varying vec3 at;

vec3 unslant(vec3 p, float moves) {
	// How far along the beam in z, and where in the window it came through in x and y.
	float far = dot(p, inward.xyz) + inward.w * moves;
	return vec3(vec2(dot(p, along), p.y) - fall * far, far);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / house_unit;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD / house_unit;
	vec3 o = unslant(eye, 1.0);
	vec3 d = unslant(at - eye, 0.0);
	d += vec3(equal(d, vec3(0.0))) * 0.0001;
	vec3 a = (vec3(low, 0.4) - o) / d;
	vec3 b = (vec3(high, reach) - o) / d;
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
