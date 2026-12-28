shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

#include "house_light.gdshaderinc"
#include "sole_give.gdshaderinc"
#include "parted.gdshaderinc"

// Ink lines tinted by the surface they surround. They get thinner up close, so a
// foot next to your face doesn't grow a thick black border.
uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 ink : source_color = vec3(0.32, 0.2, 0.26);
uniform float width = 0.0016;
uniform float full_at = 60.0;

varying vec3 dim;

void vertex() {
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (parted.w > 0.0) {
		vec3 aside = k_part_hair(place);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * (aside - place) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
		place = aside;
	}
	if (gap_wall > -1e5 || gap_floor > -1e5 || view_from.w > 0.0) {
		vec3 kept = k_at_gap(place);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * (kept - place) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
		place = kept;
	}
	if (give_on) {
		vec3 to = k_give(place, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz), CAMERA_POSITION_WORLD);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * (to - place) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
		place = to;
	}
	place /= house_unit;
	dim = vec3(1.0);
	bool as_shadow = CAMERA_VISIBLE_LAYERS == 4u;  // needs no ink
	int room = k_room(place);
	if (!as_shadow && room >= 0) {
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 q;
		int doll = k_doll_at(place, up, q);
		if (doll >= 0) {
			vec3 to_lamp;
			vec3 lamp = k_doll_lamp(doll, q, to_lamp);
			dim = k_doll_soft(doll, q, up) + lamp * (0.6 + 0.4 * step(0.5, normalize(to_lamp).y));
		} else {
			dim = k_soft_at(room, place, up) * 1.2;
		}
		dim = min(dim, vec3(1.0));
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
	ALBEDO = K_HAZE(ALBEDO);
}
