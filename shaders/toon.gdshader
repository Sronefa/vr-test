shader_type spatial;
render_mode specular_disabled;

#include "house_light.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform vec3 stripe : source_color = vec3(1.0);
uniform float stripe_size = 0.0;
uniform bool painted = false;  // takes its colour from the points

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = painted ? COLOR.rgb : color;
	if (stripe_size > 0.0) {
		vec3 cell = floor(world_pos / stripe_size + 0.001);
		c = mod(cell.x + cell.z, 2.0) < 1.0 ? color : stripe;
	}
	vec3 p = world_pos / house_unit;
	int room = k_room(p);
	if (room >= 0) {
		EMISSION = k_calm(c * k_loose(room, p, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)));
		c = vec3(0.0);
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}

void light() {
	float lit = dot(normalize(NORMAL), LIGHT) * ATTENUATION;
	float band = 0.35 + 0.35 * smoothstep(-0.02, 0.02, lit) + 0.3 * smoothstep(0.5, 0.54, lit);
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
}
