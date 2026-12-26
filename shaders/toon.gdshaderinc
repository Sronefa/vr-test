// Two shaders use this: toon.gdshader, and toon_doll.gdshader (K_IN_DOLL) for the dollhouse.
#include "house_light.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform vec3 stripe : source_color = vec3(1.0);
uniform float stripe_size = 0.0;
uniform bool painted = false;  // takes its colour from the points
#ifdef K_PICTURE
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform float developed = 1.0;  // of an instant picture, 0 for a grey sheet
uniform vec4 window = vec4(0.0, 0.0, 1.0, 1.0);  // the part of it that develops
#endif

varying vec3 world_pos;
varying vec3 world_n;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	K_LOOSE_VERTEX(world_pos / house_unit, world_n, world_n)
}

float k_band(float lit) {
	return 0.35 + 0.35 * smoothstep(-0.02, 0.02, lit) + 0.3 * smoothstep(0.5, 0.54, lit);
}

void fragment() {
	vec3 c = painted ? COLOR.rgb : color;
#ifdef K_PICTURE
	c = vec3(0.93, 0.91, 0.86);
	if (FRONT_FACING) {
		c = texture(picture, UV).rgb;
		if (developed < 1.0 && all(greaterThan(UV, window.xy)) && all(lessThan(UV, window.zw))) {
			// The dark parts come first, and the colours last.
			float grey = dot(c, vec3(0.3, 0.6, 0.1));
			vec3 pale = mix(vec3(0.36, 0.38, 0.36), vec3(grey) * vec3(0.95, 1.0, 0.9) * 0.7 + 0.12, smoothstep(0.05, 0.6, developed));
			c = mix(pale, c, smoothstep(0.45, 1.0, developed));
		}
	}
#endif
	if (stripe_size > 0.0) {
		vec3 cell = floor(world_pos / stripe_size + 0.001);
		c = mod(cell.x + cell.z, 2.0) < 1.0 ? color : stripe;
	}
	vec3 p = world_pos / house_unit;
	vec3 n = normalize(world_n);
	if (r_room >= 0.0) {
		ALBEDO = k_calm(c * k_loose(p, n));
	} else {
		// The lamp reaches all of a thing or none of it. Farther away it only gets flatter.
		vec3 to_bulb = house_bulb_at - p;
		float reach = k_bulb_reach(p);
		ALBEDO = c * k_as_seen(house_old_soft + house_old_sun * k_band(dot(n, house_old_way)) + house_bulb * step(0.0001, reach) * k_band(dot(n, normalize(to_bulb)) * reach) + k_den_tv(p, n));
	}
	ALBEDO = K_HAZE(ALBEDO);
}
