// Skin under her feet that gives way to you. What it holds down or closes around makes a dent
// in it, exactly as deep as it has to be, so nothing of her ever comes through your eyes.
// scripts/sole_press.gd fills this in, and has the same sums for the tests.
uniform bool give_on = false;
uniform vec4 give_at[8];  // what is in the way: where, and how far her skin stays from it
uniform vec4 give_way[8];  // which way her skin goes for that, and how far it may be past it
uniform vec4 sag_at = vec4(0.0);  // where her sole bulges out toward you, and how far
uniform vec4 sag_way = vec4(0.0, 1.0, 0.0, 1.0);  // into her foot, and how wide the bulge is
uniform vec4 pinch_at = vec4(0.0);  // between two toes that close: where, and how far each of them comes, or goes if it is negative
uniform vec4 pinch_way = vec4(1.0, 0.0, 0.0, 1.0);  // from one to the other, and how far it reaches
uniform vec4 give_glow = vec4(0.0);  // a light right under her sole, such as the display of a scale, and how far it reaches
uniform vec3 give_glow_light = vec3(0.62, 0.5, 0.45);

const float GIVE_FLAT = 0.22;  // metres, as wide as the triangles are, or their middles would cut the corner
const float GIVE_SLOPE = 1.5;
const float GIVE_ROUND = 0.12;
const float GIVE_SOFT = 0.1;
// Whatever keeps less than this from her skin is your eyes. There the dent is flat as far as her
// longest triangles reach, and sharp, or its rim would hold the rest of it off.
const float GIVE_EYES = 0.08;
const float GIVE_SKULL = 0.15;  // and seen from outside there is a head around them
const float GIVE_EYES_FLAT = 0.46;
const float GIVE_EYES_SOFT = 0.008;
// Her flesh closes over your face, whatever else of you holds it off: how far around your eyes,
// and from which distance it begins to and has done so.
const float GIVE_CLOSE = 1.0;
const vec2 GIVE_REACH = vec2(0.45, 0.95);

// `eye` is the camera as it is drawn right now: your head has moved on since the script looked,
// and at one centimetre that matters.
vec3 k_give(vec3 p, vec3 eye) {
	if (pinch_at.w != 0.0) {
		vec3 d = p - pinch_at.xyz;
		float u = dot(d, pinch_way.xyz);
		p -= pinch_way.xyz * sign(u) * min(abs(u) * 0.96, pinch_at.w) * (1.0 - smoothstep(0.4 * pinch_way.w, pinch_way.w, length(d)));
	}
	if (sag_at.w != 0.0) {
		vec3 d = p - sag_at.xyz;
		float a = dot(d, sag_way.xyz);
		p -= sag_way.xyz * sag_at.w * (1.0 - smoothstep(0.0, sag_way.w, length(d - a * sag_way.xyz))) * (1.0 - smoothstep(0.3 * sag_way.w, sag_way.w, a));
	}
	for (int i = 0; i < 8; i++) {
		if (give_at[i].w <= 0.0) {
			continue;
		}
		bool eyes = give_at[i].w < GIVE_EYES;
		bool yours = eyes && distance(eye, give_at[i].xyz) < 0.3;
		vec3 d = p - (yours ? eye : give_at[i].xyz);
		float a = dot(d, give_way[i].xyz);
		if (a < -give_way[i].w) {
			continue;
		}
		float aside = length(d - a * give_way[i].xyz);
		float s = max(0.0, aside - (eyes ? GIVE_EYES_FLAT : GIVE_FLAT));
		float h = (eyes && !yours ? GIVE_SKULL : give_at[i].w) - GIVE_SLOPE * (sqrt(s * s + GIVE_ROUND * GIVE_ROUND) - GIVE_ROUND);
		if (yours && a > h) {
			float close = (1.0 - smoothstep(GIVE_EYES_FLAT, GIVE_CLOSE, aside)) * (1.0 - smoothstep(GIVE_REACH.x, GIVE_REACH.y, a - h));
			p -= give_way[i].xyz * (a - h) * close;
			a -= (a - h) * close;
		}
		float soft = eyes ? GIVE_EYES_SOFT : GIVE_SOFT;
		float x = max(0.0, soft - abs(a - h)) / soft;
		p += give_way[i].xyz * (max(a, h) + x * x * soft * 0.25 - a);
	}
	return p;
}

// Moves a point of her skin, and turns its normal along with the dent. Both in the world.
void k_give_vertex(inout vec3 p, inout vec3 n, vec3 eye) {
	const float FINE = 0.03;
	vec3 u = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0)));
	vec3 v = cross(n, u);
	vec3 to = k_give(p, eye);
	if (distance(to, p) > 0.001) {
		vec3 turned = cross(k_give(p + u * FINE, eye) - to, k_give(p + v * FINE, eye) - to);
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
