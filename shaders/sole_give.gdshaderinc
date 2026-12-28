// Her feet are firm and you are not. scripts/sole_press.gd moves her whole foot off your eyes
// and says how much room is left for the rest of you; this presses your body flat in there.
// Of her own skin only the soft part of a sole gives, and that very little, and two toes can
// spread as if they had bones. The script has the same sums for the tests.
uniform bool give_on = false;
uniform vec4 follow_at[2];  // the middle of each foot, and 1 if it lies on your face
uniform vec4 follow_way[2];  // which way it goes off it
uniform vec3 follow_eye = vec3(0.0);  // where your eyes were when the script looked
uniform vec4 sag_at = vec4(0.0);  // where her sole gives toward you, and how far
uniform vec4 sag_way = vec4(0.0, 1.0, 0.0, 1.0);  // into her foot, and how wide that is
uniform vec4 toe_at = vec4(0.0);  // where two toes part, and how far ahead of it they have moved all the way
uniform vec3 toe_out = vec3(1.0, 0.0, 0.0);  // to the big one
uniform vec3 toe_ahead = vec3(0.0, 0.0, -1.0);
uniform vec2 toe_by = vec2(0.0);  // how far the big one goes, and the others
uniform vec4 give_glow = vec4(0.0);  // a light right under her sole, such as the display of a scale, and how far it reaches
uniform vec3 give_glow_light = vec3(0.62, 0.5, 0.45);

// You, in slices from your head to your feet, between a floor and her sole.
uniform bool slab_on = false;
uniform vec3 slab_base = vec3(0.0);
uniform vec3 slab_to = vec3(0.0, 1.0, 0.0);  // from the floor to her
uniform vec3 slab_axis = vec3(0.0, 0.0, 1.0);  // from your head to your feet
uniform vec2 slab_along = vec2(0.0, 1.0);
uniform float slab_turn = 0.0;  // radians you have been rolled around that
uniform float slab_high[8];  // where her sole is
uniform float slab_low[8];  // and the floor, or her other one

const float TOE_NEAR = 0.16;  // metres
const float FLAT_THICK = 0.17;  // metres, half of you
const float FLAT_WIDER = 0.45;  // how much broader you get for it

// Squeezed between 0 and `room`: what is close to her goes most.
float k_squeeze(float a, float room) {
	float bend = room * 0.55;
	return a <= bend ? a : bend + (room - bend) * (1.0 - exp(-(a - bend) / (room - bend)));
}

vec3 k_flatten(vec3 p) {
	vec3 d = p - slab_base;
	vec3 side = cross(slab_to, slab_axis);
	if (slab_turn != 0.0) {
		vec3 up = slab_to * FLAT_THICK * float(slab_low[0] > -0.001);
		vec3 r = d - up;
		float c = cos(slab_turn);
		float e = sin(slab_turn);
		vec2 q = vec2(dot(r, side), dot(r, slab_to));
		d = up + slab_axis * dot(r, slab_axis) + side * (c * q.x + e * q.y) + slab_to * (c * q.y - e * q.x);
		p = slab_base + d;
	}
	float a = dot(d, slab_to);
	float s = dot(d, slab_axis);
	float n = clamp((s - slab_along.x) / (slab_along.y - slab_along.x), 0.0, 1.0) * 7.0;
	int i = min(int(n), 6);
	float high = mix(slab_high[i], slab_high[i + 1], n - float(i));
	float low = mix(slab_low[i], slab_low[i + 1], n - float(i));
	// Between two soles you are squeezed from both sides, on the floor only from above.
	bool both = low < -0.001;
	float to = a;
	if (a > 0.0) {
		to = k_squeeze(a, max(high - 0.006, 0.01));
	} else if (both) {
		to = -k_squeeze(-a, max(-low - 0.006, 0.01));
	}
	float room = both ? min(high, -low) : high * 0.5;
	float wider = FLAT_WIDER * clamp(1.0 - room / FLAT_THICK, 0.0, 1.0);
	return p + slab_to * (to - a) + side * dot(d, side) * wider;
}

// `eye` is the camera as it is drawn right now: your head has moved on since the script looked,
// and at one centimetre that matters. The whole foot goes along with it.
vec3 k_give(vec3 p, vec3 n, vec3 eye) {
	if (slab_on) {
		return k_flatten(p);
	}
	if (toe_at.w > 0.0) {
		vec3 d = p - toe_at.xyz;
		float share = clamp(dot(d, toe_ahead) / toe_at.w, 0.0, 1.4) * step(length(d), 4.0);
		// The two touch, and a little of each is past the middle. There it counts which way it faces.
		float of_big = dot(d, toe_out) / TOE_NEAR - dot(n, toe_out);
		p += toe_out * share * (of_big > 0.0 ? toe_by.x : -toe_by.y);
	}
	if (sag_at.w != 0.0) {
		vec3 d = p - sag_at.xyz;
		float a = dot(d, sag_way.xyz);
		p -= sag_way.xyz * sag_at.w * (1.0 - smoothstep(0.0, sag_way.w, length(d - a * sag_way.xyz))) * (1.0 - smoothstep(0.3 * sag_way.w, sag_way.w, a));
	}
	vec3 moved = eye - follow_eye;
	if (dot(moved, moved) < 0.09) {
		for (int i = 0; i < 2; i++) {
			if (follow_at[i].w > 0.0) {
				p += follow_way[i].xyz * max(0.0, dot(moved, follow_way[i].xyz)) * (1.0 - smoothstep(6.0, 9.0, distance(p, follow_at[i].xyz)));
			}
		}
	}
	return p;
}

// Moves a point of her skin or of you, and turns its normal along. Both in the world.
void k_give_vertex(inout vec3 p, inout vec3 n, vec3 eye) {
	const float FINE = 0.03;
	vec3 u = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0)));
	vec3 v = cross(n, u);
	vec3 to = k_give(p, n, eye);
	if (distance(to, p) > 0.001) {
		vec3 turned = cross(k_give(p + u * FINE, n, eye) - to, k_give(p + v * FINE, n, eye) - to);
		if (dot(turned, turned) > 1e-9) {
			n = normalize(turned);
		}
	}
	p = to;
}

// What that light adds to a place on her skin.
vec3 k_give_glow(vec3 p, vec3 n) {
	if (!give_on || give_glow.w <= 0.0) {
		return vec3(0.0);
	}
	vec3 to = give_glow.xyz - p;
	return give_glow_light * smoothstep(-0.1, 0.55, dot(n, normalize(to))) * (1.0 - smoothstep(0.25, 1.0, length(to) / give_glow.w));
}
