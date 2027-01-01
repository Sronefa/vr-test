shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// What comes up again: thin, lumpy, and never still. `runs` is how fast it comes down.

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float runs = 0.0;
uniform float wobble = 0.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	if (wobble > 0.0) {
		float y = UV.y;
		VERTEX.xz *= 1.0 + wobble * sin(y * 19.0 - TIME * 13.0) + wobble * 0.6 * sin(y * 43.0 - TIME * 21.0);
		VERTEX.x += wobble * 0.9 * sin(y * 9.0 - TIME * 8.0);
	}
}

void fragment() {
	vec2 p = runs > 0.0 ? vec2(UV.x * 2.0, UV.y * 0.9 - TIME * runs) : at.xz * 0.45 + 0.012 * vec2(sin(TIME * 0.9), cos(TIME * 0.7));
	float coarse = texture(noise, p).r;
	float fine = texture(noise, p * 3.7 + 0.3).r;
	float tiny = texture(noise, p * 8.3 + 0.6).r;
	vec3 c = mix(vec3(0.56, 0.5, 0.25), vec3(0.7, 0.64, 0.36), smoothstep(0.25, 0.75, coarse));
	c = mix(c, vec3(0.62, 0.4, 0.26), smoothstep(0.66, 0.74, tiny) * 0.6);
	c = mix(c, vec3(0.42, 0.45, 0.2), smoothstep(0.32, 0.26, tiny) * 0.5);
	c += vec3(0.07) * smoothstep(0.5, 0.7, fine);
	ALBEDO = c;
}
