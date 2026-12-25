shader_type spatial;
render_mode unshaded, fog_disabled;

// The street outside, some way behind the glass, so that it moves as you walk past.
uniform sampler2D by_day : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D by_night : source_color, filter_linear_mipmap, repeat_disable;
uniform float night = 0.0;
uniform float dusk = 0.0;
global uniform float kitchen_unit;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / kitchen_unit;
}

void fragment() {
	vec3 look = normalize(at - CAMERA_POSITION_WORLD / kitchen_unit);
	vec2 slope = clamp(look.xy / max(-look.z, 0.15), vec2(-1.6), vec2(1.6));
	vec2 p = at.xy + slope * 16.0 - vec2(-20.0, 33.0);
	vec2 uv = vec2(0.5 + p.x / 80.0, 0.5 - p.y / 50.0);
	vec3 c = texture(by_day, uv).rgb;
	c = mix(c, c * vec3(1.15, 0.62, 0.5) + vec3(0.18, 0.03, 0.08), dusk);
	if (night > 0.0) {
		c = mix(c, texture(by_night, uv).rgb, night);
	}
	ALBEDO = c;
}
