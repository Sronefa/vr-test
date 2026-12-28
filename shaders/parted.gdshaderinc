// What the shader does to her when she lies with her face at your mouse hole.

// Nothing of her comes further through the wall than `gap_wall`, in metres along x. When a hand
// is in there, `gap_hole` leaves the hole free for it: where along the wall, half its width, its height.
uniform float gap_wall = -1e6;
uniform vec3 gap_hole = vec3(0.0);
// Cheek and hair spread out on the floor, and cuffs lie on it. Only this deep, or her feet would too.
uniform float gap_floor = -1e6;

// Hair and cloth that swing keep out of the space between your eyes and hers, and never through yours.
uniform vec4 view_from = vec4(0.0);  // your eyes, and how wide the way between is
uniform vec3 view_to = vec3(0.0);
uniform float parted_unit = 1.0;  // metres in one unit of her

vec3 k_at_gap(vec3 at) {
	if (view_from.w > 0.0) {
		vec3 line = view_to - view_from.xyz;
		float long = length(line);
		line /= long;
		vec3 off = at - view_from.xyz;
		float deep = dot(off, line);
		// All of a lock goes the same way, back beside her face. Sideways would only stretch it.
		float much = 1.0 - smoothstep(view_from.w * 0.6, view_from.w, length(off - line * deep));
		much *= smoothstep(-view_from.w * 1.5, -view_from.w, deep);
		at += line * max(0.0, long + parted_unit * 0.3 - deep) * much;
	}
	if (at.x < gap_wall && (gap_hole.y == 0.0 || at.y > gap_hole.z || abs(at.z - gap_hole.x) > gap_hole.y)) {
		at.x = gap_wall;
	}
	if (at.y < gap_floor) {
		at.y = gap_floor;
	}
	return at;
}

// Hair that is brushed out of the way of one eye, for when that eye is at a hole in the wall.
// The fringe goes up onto her forehead and the locks beside her face go behind her ear.
uniform vec4 parted = vec4(0.0);  // that eye in the world, and how far it is done
uniform vec3 parted_up = vec3(0.0, 1.0, 0.0);
uniform vec3 parted_out = vec3(1.0, 0.0, 0.0);  // from her nose to that side
uniform vec3 parted_front = vec3(0.0, 0.0, -1.0);

vec3 k_part_hair(vec3 at) {
	vec3 from = (at - parted.xyz) / parted_unit;
	float up = dot(from, parted_up);
	float aside = dot(from, parted_out);
	float ahead = dot(from, parted_front);
	float much = parted.w * smoothstep(-1.6, -0.7, ahead);
	float lock = smoothstep(0.35, 0.75, aside);
	float lifted = up < 1.25 ? 1.25 + (up - 1.25) * 0.06 : up;
	float back = 1.2 * lock * smoothstep(1.6, 0.2, up);
	return at + ((parted_up * (lifted - up) * (1.0 - lock)) + parted_out * back * 0.45 - parted_front * back) * much * parted_unit;
}
