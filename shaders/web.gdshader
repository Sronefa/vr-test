shader_type spatial;
render_mode unshaded, shadows_disabled;

// A web page on a screen. Below the bar that the computer draws itself, or alone.
uniform samplerExternalOES page;  // on anything but Android this is an ordinary texture
uniform sampler2D bar : source_color, filter_linear;
uniform vec4 reading = vec4(1.0, -1.0, 0.0, 1.0);  // scale and shift, as Android gives them
uniform float bar_height = 0.0;  // share of the screen
uniform float bulge = 0.0;  // 1 for a tube
uniform float lit = 1.0;
uniform bool pages = false;  // there is one
uniform vec2 arrow = vec2(-1.0);
uniform float aspect = 1.333;

vec3 linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

float side(vec2 p, vec2 a, vec2 b) {
	return (p.x - a.x) * (b.y - a.y) - (p.y - a.y) * (b.x - a.x);
}

float pointer(vec2 p, float size) {
	vec2 a = vec2(0.0);
	vec2 b = vec2(0.0, 1.0) * size;
	vec2 c = vec2(0.72, 0.72) * size;
	return step(0.0, min(min(side(p, a, b), side(p, b, c)), side(p, c, a)));
}

void fragment() {
	vec2 c = UV - 0.5;
	vec2 uv = mix(UV, clamp(0.5 + c * (0.94 + 0.22 * dot(c, c)), 0.002, 0.998), bulge);
	vec3 color = vec3(0.01);
	if (uv.y < bar_height || !pages) {
		vec2 grid = vec2(textureSize(bar, 0));
		color = texture(bar, mix(uv, (floor(uv * grid) + 0.5) / grid, bulge)).rgb;  // a tube shows its dots
	} else {
		vec2 at = vec2(uv.x, 1.0 - (uv.y - bar_height) / (1.0 - bar_height));
		color = linear(texture(page, at * reading.xy + reading.zw).rgb);
	}
	vec2 p = (uv - arrow) * vec2(aspect, 1.0);
	color = mix(color, vec3(0.0), pointer(p + vec2(0.006, 0.012), 0.085));
	color = mix(color, vec3(1.0), pointer(p, 0.062));
	ALBEDO = color * lit * (1.0 - 0.6 * bulge * dot(c, c));
}
