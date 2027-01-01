shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The way down, seen from inside: folds that pass you by, and a ring of muscle that closes
// again and again. It never comes closer to the middle than `room`.

uniform float gone = 0.0;  // metres that you are down already
uniform float squeeze = 0.0;
uniform float room = 0.13;
uniform float dark = 0.0;
varying float fold;
varying float deep;

void vertex() {
	float y = VERTEX.y;
	vec2 out_ = normalize(VERTEX.xz);
	float a = atan(out_.y, out_.x);
	float ring = sin((y - gone) * 17.0 + 0.9 * sin(a * 2.0 + gone));
	fold = ring * 0.5 + 0.5;
	float wave = 0.5 + 0.5 * sin(y * 2.6 + gone * 5.0 + TIME * 1.1);
	float r = 0.34 + 0.05 * fold + 0.025 * sin(a * 5.0 + y * 3.0) - 0.13 * wave - 0.08 * squeeze;
	r *= mix(1.0, 0.55, smoothstep(0.5, 2.6, abs(y)));
	VERTEX.xz = out_ * max(r, abs(y) < 0.3 ? room : 0.05);
	deep = abs(y);
}

void fragment() {
	float wet = pow(max(0.0, 1.0 - abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), normalize(VERTEX)))), 2.0);
	vec3 c = mix(vec3(0.32, 0.05, 0.08), vec3(0.78, 0.3, 0.32), fold);
	c += vec3(0.3, 0.2, 0.2) * smoothstep(0.55, 0.9, wet) * fold;
	ALBEDO = c * exp(-deep * 1.1) * (1.0 - dark);
}
