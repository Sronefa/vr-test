// Hair that is brushed out of the way of one eye, for when that eye is at a hole in the wall.
// The fringe goes up onto her forehead and the locks beside her face go behind her ear.
uniform vec4 parted = vec4(0.0);  // that eye in the world, and how far it is done
uniform vec3 parted_up = vec3(0.0, 1.0, 0.0);
uniform vec3 parted_out = vec3(1.0, 0.0, 0.0);  // from her nose to that side
uniform vec3 parted_front = vec3(0.0, 0.0, -1.0);
uniform float parted_unit = 1.0;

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
