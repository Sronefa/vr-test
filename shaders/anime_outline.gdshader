shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

#include "house_light.gdshaderinc"

// Ink lines tinted by the surface they surround. They get thinner up close, so a
// foot next to your face doesn't grow a thick black border.
uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 ink : source_color = vec3(0.32, 0.2, 0.26);
uniform float width = 0.0016;
uniform float full_at = 60.0;

varying vec3 dim;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / house_unit;
	dim = vec3(1.0);
	bool as_shadow = CAMERA_VISIBLE_LAYERS == 4u;  // needs no ink
	int room = k_room(place);
	if (!as_shadow && room >= 0) {
		vec4 seen;
		vec3 in_doll;
		dim = min(k_doll(place, vec3(0.0, 1.0, 0.0), in_doll) ? in_doll : k_soft(room, place, vec3(0.0, 1.0, 0.0), seen) * 1.2, vec3(1.0));
	}
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float away = -seen.z;
	float w = width * clamp(away / full_at, 0.04, 1.6);
	// Sit slightly behind the surface, so thin cloth doesn't show its own ink.
	// The transpose turns the view direction back into model space. Inverting the matrix for every point is far slower.
	vec3 outward = normalize(transpose(mat3(MODELVIEW_MATRIX)) * seen);
	VERTEX += normalize(NORMAL) * w + outward * w * 3.0;
	if (as_shadow) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = texture(albedo, UV).rgb * ink * dim;
}
