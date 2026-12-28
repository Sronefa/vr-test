shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "house_light.gdshaderinc"

// Cloth that gives way to bodies. Bodies are a list of balls. For every point of the cloth
// this works out how far the balls push it along one line, so that the cloth always ends up
// on the right side of them: it hangs over them like a tent and never cuts through.
// The list also holds slower copies of the balls, which let the cloth sink back behind you.
//
// COLOR.rgb is the yarn and COLOR.a is 1 on the lining. UV runs along the cloth in metres.
// MODE 0, a tube along x, worked out in its own space, balls too, so that it can be carried: UV2 is z and height of its middle here.
// MODE 1, a sheet lying on the floor: UV2.x is how far it stays above what is under it.
// MODE 2, hanging: UV2 is the height it hangs from, and how freely it swings.
uniform int mode = 0;
const int MOST = 48;
uniform vec4 balls[MOST];  // in the world, with the radius in w
uniform int count = 0;
uniform bool inside = false;  // else you press it down
uniform bool steep = false;
uniform vec2 hug = vec2(0.0);  // where along a tube somebody lies in it, and how much it closes around them there
uniform vec4 face = vec4(0.0);  // your eyes in a tube, in its space, and how far its wool stays from them, or 0 in w
uniform vec4 face_way = vec4(0.0, 1.0, 0.0, 0.0);  // from them to the wool that lies on your face, and how much it does
uniform float thick = 0.06;
uniform float level = 0.0;  // of the floor below a sheet
// How each part of a sheet has been dragged: x, z, how thick it still lies, and what it lies on.
// `area` is x, z and size of the field in the space of the mesh.
uniform bool moves = false;
uniform sampler2D moved : filter_linear, repeat_disable, hint_default_black;
uniform vec4 area = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 cells = vec2(1.0);
uniform float unit = 2.85;
uniform float sun = 1.0;
uniform float breeze = 1.0;
uniform float knot = 0.0;  // 1 with the opening of a tube tied shut
uniform float ankle = 0.0;  // 1 with the leg of a tube standing up around her leg
uniform vec4 press = vec4(0.0);  // middle of a foot on a tube, and 1 in w
uniform vec4 press_eye = vec4(0.0);  // your eyes under that foot, and 1 in w while you are in there
uniform vec4 press_way = vec4(1.0);  // which way its toes point, then half its width and length
uniform vec4 bands = vec4(-1.0);  // from and to, twice, along UV.x
uniform float check = 0.0;  // size of a checked pattern in metres
uniform vec3 band_color : source_color = vec3(1.0);
uniform sampler2D knit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float stitch = 0.11;  // width of one, in metres
uniform vec3 half_shadow : source_color = vec3(0.85, 0.8, 0.93);
uniform vec3 deep_shadow : source_color = vec3(0.68, 0.6, 0.82);

// A ball leaves the cloth at an angle of 35 degrees.
const float SLOPE_SIN = 0.574;
const float SLOPE_COS = 0.819;

// Metres along a tube where it is as narrow as you, and where it is not any more, and what stays open.
const float HUG_NEAR = 1.4;
const float HUG_FAR = 4.2;
const float HUG_GAP = 0.2;
// Around your eyes the wool lies flat as far as its triangles reach, and beyond that it lets go.
const vec2 FACE_WIDE = vec2(0.3, 0.75);
const vec2 FACE_REACH = vec2(0.35, 0.8);

varying vec3 place;
varying float lift;
varying float layer;
varying vec3 world_n;

float over(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return max(a, b) + h * h * k * 0.25;
}

// How far the cloth over a ball sticks out, `away` from the line through its middle.
float tent(float away, float radius) {
	if (steep) {
		// A heavy heap falls down steeply around you: at 60 degrees.
		return away < radius * 0.866 ? sqrt(radius * radius - away * away) : (radius - away * 0.866) / 0.5;
	}
	return away < radius * SLOPE_SIN ? sqrt(radius * radius - away * away) : (radius - away * SLOPE_SIN) / SLOPE_COS;
}

// In the world, from a point of the mesh.
vec3 dragged(vec3 v, mat4 model) {
	vec3 p = (model * vec4(v, 1.0)).xyz;
	if (moves) {
		vec2 at = clamp((v.xz - area.xy) / area.zw, 0.0, 1.0);
		vec4 m = textureLod(moved, (at * (cells - 1.0) + 0.5) / cells, 0.0);
		p.xz += m.rg;
		p.y = level + 0.02 + m.a + max(0.0, p.y - level - 0.02) * m.b;
	}
	return p;
}

vec3 give(vec3 p, vec2 extra, float lining, out float pushed) {
	pushed = 0.0;
	if (mode == 2) {
		float low = max(0.0, extra.x - p.y);
		float swing = extra.y * low;
		p.x += swing * 0.022 * breeze * sin(TIME * 0.9 + p.z * 0.35);
		p.z += swing * 0.022 * breeze * sin(TIME * 1.15 + p.x * 0.3 + p.y * 0.12);
		for (int i = 0; i < count; i++) {
			// Pushed out of the way, to whichever side it hangs of the ball.
			vec3 d = p - balls[i].xyz;
			float r = balls[i].w + 0.1;
			float away = length(d);
			if (away < r) {
				p += vec3(0.0, 0.0, d.z < 0.0 ? -1.0 : 1.0) * (sqrt(max(0.0, r * r - dot(d.xy, d.xy))) - abs(d.z)) * min(1.0, extra.y * 40.0);
				pushed = max(pushed, r - away);
			}
		}
		return p;
	}
	vec3 from = mode == 0 ? vec3(p.x, extra.y, extra.x) : vec3(p.x, level, p.z);
	float outer = (1.0 - lining) * thick;
	if (mode == 0 && inside) {
		// Look from where the body is, or it could hide from the middle of the tube.
		vec2 sum = vec2(from.z, 1.0) * 0.02;
		for (int i = 0; i < count; i++) {
			float dx = p.x - balls[i].x;
			float w = exp(-dx * dx * 1.5) * step(abs(balls[i].z - from.z), 6.0);
			sum += vec2(balls[i].z, 1.0) * w;
		}
		from.z = sum.x / sum.y;
	}
	vec3 along = p - from;
	float r = length(along);
	if (r < 0.0001) {
		return p;
	}
	along /= r;
	float now = r;
	if (inside) {
		float most = -100.0;
		for (int i = 0; i < count; i++) {
			vec3 to = balls[i].xyz - from;
			float t = dot(to, along);
			float away = sqrt(max(0.0, dot(to, to) - t * t));
			float reach = balls[i].w + outer + (mode == 1 ? extra.x : 0.0);
			most = over(most, t + tent(away, reach), 0.08);
		}
		// Wool is elastic: around you it is no wider than you are, and ahead of you there is only a gap.
		float close = hug.y * (1.0 - smoothstep(HUG_NEAR, HUG_FAR, abs(p.x - hug.x)));
		float wide = mix(r, min(r, max(most, HUG_GAP + outer)), close);
		now = over(wide, most, 0.12);
	} else {
		for (int i = 0; i < count; i++) {
			vec3 to = balls[i].xyz - from;
			float t = dot(to, along);
			if (t > 0.0) {
				float away = sqrt(max(0.0, dot(to, to) - t * t));
				now = -over(-now, tent(away, balls[i].w - outer) - t, 0.1);
			}
		}
		now = max(now, r * (0.3 + 0.03 * outer / thick));
		now = min(now, r);
	}
	pushed = now - r;
	vec3 q = from + along * now;
	// The floor stops whatever is pushed down.
	float ground = min(p.y, level + mix(0.004, 0.03, lining));
	if (q.y < ground && along.y < 0.0) {
		q = from + along * min(now, (from.y - ground) / -along.y);
	}
	return q;
}

const float OPENING = -4.8;  // of the sock, in layout units, see scripts/sock.gd
const float KNOT_AT = 0.75;  // metres of cloth beyond the knot, for a 3 cm player
const float HEEL = 0.75;  // where the sole ends and the leg begins to rise, in layout units
const float TURN = 1.6;  // and how wide it turns there

// Under her foot, tied shut, or up around her ankle.
vec3 worn(vec3 q, vec2 extra) {
	if (press.w > 0.0) {
		vec2 d = q.xz - press.xz;
		vec2 l = abs(vec2(dot(d, vec2(-press_way.y, press_way.x)), dot(d, press_way.xy))) / press_way.zw;
		// Flat well past the box: her real sole sticks out of one side of it.
		float down = max(0.02, press.y) + unit * smoothstep(1.5, 2.1, max(l.x, l.y));
		// Between your eyes and her sole there is always cloth.
		vec3 e = (q - press_eye.xyz) / 1.4;
		down = max(down, (press_eye.y + 0.25) * press_eye.w * (1.0 - smoothstep(0.4, 1.0, length(e.xz))));
		q.y = min(q.y, down);
	}
	if (knot > 0.0) {
		float k = unit / 2.85;
		float off = (q.x - (OPENING * unit + KNOT_AT * k)) / k;
		float tight = knot * exp(-off * off / (off < 0.0 ? 0.35 : 1.1));
		q.yz = mix(q.yz, vec2(0.3 * k, -0.14 * unit) + (q.yz - vec2(extra.y, extra.x)) * 0.1, tight);
	}
	if (ankle > 0.0 && q.x < HEEL * unit) {
		float r = TURN * unit;
		float s = HEEL * unit - q.x;
		float a = min(s / r, 1.5708 * ankle);
		float rest = s - a * r;
		vec2 out_ = vec2(-sin(a), -cos(a));
		q.xy = vec2(HEEL * unit, r) + out_ * (r - q.y) + vec2(-cos(a), sin(a)) * rest;
	}
	return q;
}

// Wool on your face. `eye` is the camera as it is drawn right now, in the space of the tube.
// Only you see it that close: from outside there is a skull in the way.
vec3 on_face(vec3 q, float lining, vec3 eye) {
	if (distance(eye, face.xyz) > 0.3) {
		return q;
	}
	vec3 d = q - eye;
	float a = dot(d, face_way.xyz);
	float h = face.w + (1.0 - lining) * thick;
	if (a <= h) {
		return q;
	}
	float close = (1.0 - smoothstep(FACE_WIDE.x, FACE_WIDE.y, length(d - a * face_way.xyz))) * (1.0 - smoothstep(FACE_REACH.x, FACE_REACH.y, a - h));
	return q - face_way.xyz * (a - h) * close * face_way.w;
}

vec3 shaped(vec3 p, vec2 extra, float lining, vec3 eye, out float pushed) {
	vec3 q = give(p, extra, lining, pushed);
	if (mode != 0) {
		return q;
	}
	if (face.w > 0.0) {
		q = on_face(q, lining, eye);
	}
	return worn(q, extra);
}

void vertex() {
	mat4 model = mode == 0 ? mat4(1.0) : MODEL_MATRIX;
	vec3 p = dragged(VERTEX, model);
	vec3 n = normalize(mat3(model) * NORMAL);
	vec3 t = normalize(mat3(model) * TANGENT);
	vec3 b = cross(n, t);
	layer = COLOR.a;
	vec3 eye = mode == 0 ? (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz : vec3(0.0);
	float unused;
	float pushed;
	vec3 q = shaped(p, UV2, layer, eye, pushed);
	lift = pushed;
	if (count > 0 || mode == 2 || moves || knot > 0.0 || ankle > 0.0) {
		// The new slope, from two neighbours close by.
		vec3 qt = shaped(moves ? dragged(VERTEX + TANGENT * 0.06, model) : p + t * 0.06, UV2, layer, eye, unused);
		vec3 qb = shaped(moves ? dragged(VERTEX + cross(NORMAL, TANGENT) * 0.06, model) : p + b * 0.06, UV2, layer, eye, unused);
		vec3 m = cross(qt - q, qb - q);
		n = length(m) > 0.0000001 ? normalize(m) : n;
	}
	place = mode == 0 ? (MODEL_MATRIX * vec4(q, 1.0)).xyz : q;
	VERTEX = (inverse(model) * vec4(q, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(model)) * n);
	world_n = mode == 0 ? normalize(mat3(MODEL_MATRIX) * n) : n;
	// Seen from behind it faces the other way, as in fragment().
	vec3 seen_n = dot(world_n, CAMERA_POSITION_WORLD - place) < 0.0 ? -world_n : world_n;
	K_LOOSE_VERTEX(place / unit, seen_n, seen_n)
}

vec3 k_band(float turned) {
	float wrap = turned * 0.5 + 0.5;
	return mix(mix(deep_shadow, half_shadow, smoothstep(0.34, 0.46, wrap)), vec3(1.0), smoothstep(0.62, 0.74, wrap));
}

void fragment() {
	vec3 c = COLOR.rgb;
	float row = (floor(UV.x / (stitch * 0.5)) + 0.5) * stitch * 0.5;
	if ((row > bands.x && row < bands.y) || (row > bands.z && row < bands.w)) {
		c = band_color * mix(1.0, 0.72, layer);
	}
	if (check > 0.0) {
		vec2 s = step(0.5, fract(UV / (check * 2.0)));
		c = mix(c, band_color, 0.5 * (s.x + s.y));
	}
	vec2 loops = UV.yx / stitch;
	float yarn = texture(knit, loops).r;
	// Far away the loops melt into one tone.
	float near = 1.0 - smoothstep(0.25, 0.9, max(fwidth(loops.x), fwidth(loops.y)));
	float tight = clamp(lift * 1.2, 0.0, 1.0);
	c *= mix(1.0, mix(0.74, 1.08, smoothstep(0.02, 0.75, yarn)), near);
	c *= 0.94 + 0.12 * texture(noise, UV * 0.11).r;
	// Daylight gets through between the loops where the cloth is stretched thin and high up.
	float up = smoothstep(0.25, 1.1, place.y);
	float through = layer * up * sun * (0.16 + 0.3 * tight * (1.0 - yarn * near));
	c = c * mix(1.0, 0.86, layer) + COLOR.rgb * vec3(1.0, 0.72, 0.5) * through;
	c *= mix(vec3(0.88, 0.83, 0.9), vec3(1.0), smoothstep(0.0, 6.0, place.y / unit));
	vec3 p = place / unit;
	vec3 n = normalize(FRONT_FACING ? world_n : -world_n);
	ALBEDO = r_room >= 0.0 ? k_calm(c * k_loose(p, n)) : c * K_OLD(p, n);
	ALBEDO = K_HAZE(ALBEDO);
}
