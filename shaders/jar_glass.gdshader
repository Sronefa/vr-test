shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;

// The wall of a thick glass jar, seen from inside. The headset is too slow to bend its own
// picture, so the room comes from four small pictures taken from the middle of the jar. Every
// look goes into the glass, through it and out again, by how glass bends light, and what it
// meets outside is found in one of them. Old glass: its outside is wavy, and it is a bit green.
uniform sampler2D view_0 : source_color, filter_linear, repeat_disable, hint_default_black;  // +Z
uniform sampler2D view_1 : source_color, filter_linear, repeat_disable, hint_default_black;  // +X
uniform sampler2D view_2 : source_color, filter_linear, repeat_disable, hint_default_black;  // -Z
uniform sampler2D view_3 : source_color, filter_linear, repeat_disable, hint_default_black;  // -X
uniform sampler2D waves : filter_linear_mipmap, repeat_enable;
uniform float inner = 1.9;
uniform float outer = 2.3;
uniform float tall = 4.2;
uniform float middle = 1.4;  // how high the pictures were taken from
uniform float steep = 1.732;  // tangent of half their height
uniform float room = 14.0;  // about how far away what matters is
uniform float wavy = 0.045;
uniform float breath = 0.0;  // how fogged it is

varying vec3 at;
varying vec3 look;

void vertex() {
	at = VERTEX;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	look = VERTEX - eye;
}

// How the wavy glass leans at `turn` radians around and `high` metres up: aside, and up.
vec2 lean(float turn, float high) {
	vec2 a = vec2(3.0, 2.1);
	vec2 b = vec2(-7.0, 1.3);
	vec2 c = vec2(11.0, 4.6);
	vec2 p = vec2(turn, high);
	return a * cos(dot(a, p) + 1.0) * 0.4 + b * cos(dot(b, p) + 2.2 + 0.8 * sin(high * 1.7)) * 0.16 + c * cos(dot(c, p)) * 0.07;
}

vec3 seen(vec3 d) {
	float s = 1.0 / steep;
	if (abs(d.z) >= abs(d.x)) {
		vec2 p = vec2(d.x, d.y * s) / abs(d.z);
		return d.z > 0.0 ? textureLod(view_0, vec2(-p.x, -p.y) * 0.5 + 0.5, 0.0).rgb : textureLod(view_2, vec2(p.x, -p.y) * 0.5 + 0.5, 0.0).rgb;
	}
	vec2 p = vec2(d.z, d.y * s) / abs(d.x);
	return d.x > 0.0 ? textureLod(view_1, vec2(p.x, -p.y) * 0.5 + 0.5, 0.0).rgb : textureLod(view_3, vec2(-p.x, -p.y) * 0.5 + 0.5, 0.0).rgb;
}

// What lies that way, for somebody at `from`: the counter the jar stands on, or the room.
vec3 outside(vec3 from, vec3 d) {
	vec3 o = from - vec3(0.0, middle, 0.0);
	float b = dot(o, d);
	float far = -b + sqrt(max(0.0, b * b - dot(o, o) + room * room));
	if (d.y < -0.001) {
		far = min(far, -from.y / d.y);
	}
	return seen(o + d * far);
}

void fragment() {
	vec3 d = normalize(look);
	vec3 n = normalize(vec3(-at.x, 0.0, -at.z));
	float turn = atan(at.x, at.z) / TAU;
	vec2 uv = vec2(turn * 6.0, at.y * 0.32);
	float w = texture(waves, uv).r;
	vec2 slope = lean(turn * TAU * 2.0 + 0.7, at.y);
	vec3 side = vec3(-n.z, 0.0, n.x);
	vec3 in_n = normalize(n + (side * slope.x + vec3(0.0, slope.y, 0.0)) * 0.006);
	vec3 g = refract(d, in_n, 1.0 / 1.5);
	// To the outer wall.
	float a = dot(g.xz, g.xz);
	float b = dot(at.xz, g.xz);
	float far = (-b + sqrt(max(0.0, b * b - a * (dot(at.xz, at.xz) - outer * outer)))) / max(a, 0.0001);
	vec3 q = at + g * far;
	vec3 out_n = normalize(vec3(q.x, 0.0, q.z));
	vec2 bend = lean(atan(q.x, q.z), q.y);
	// The foot of the jar is thick and round, and so is its shoulder.
	float foot = smoothstep(0.75, 0.0, q.y);
	float shoulder = smoothstep(tall - 0.7, tall, q.y);
	vec3 side2 = vec3(out_n.z, 0.0, -out_n.x);
	out_n = normalize(out_n + side2 * bend.x * wavy + vec3(0.0, bend.y * wavy - foot * 0.55 + shoulder * 0.6, 0.0));
	vec3 through = refract(g, -out_n, 1.5);
	vec3 color;
	if (dot(through, through) < 0.5) {
		// It stays in the glass, and comes out somewhere else.
		vec3 back = reflect(g, -out_n);
		color = outside(q, normalize(vec3(back.x, back.y * 0.5, back.z))) * vec3(0.5, 0.62, 0.56);
	} else {
		// Red bends less than blue.
		vec3 drift = normalize(through + (through - g) * 0.03);
		vec3 c = outside(q, normalize(through));
		color = vec3(c.r, c.g, outside(q, drift).b);
	}
	color *= exp(-vec3(0.5, 0.16, 0.24) * min(far, 2.5));
	// What is behind you, in the glass.
	float grazing = pow(1.0 - clamp(-dot(d, in_n), 0.0, 1.0), 5.0);
	vec3 mirrored = outside(at, reflect(d, in_n));
	color = mix(color, mirrored * 0.9, 0.05 + 0.55 * grazing);
	// Light caught in the foot and along the seam of the mould.
	float seam = smoothstep(0.012, 0.0, abs(abs(turn) - 0.21));
	color += vec3(0.5, 0.62, 0.58) * (seam * 0.12 + 0.16 * smoothstep(0.09, 0.0, abs(q.y - 0.62 - 0.06 * w)) + 0.18 * foot * w);
	// Finger marks and grime, and your own breath.
	float grime = smoothstep(0.52, 0.8, texture(waves, uv * 1.7 + 0.3).r) * 0.16 + smoothstep(1.0, 0.1, at.y) * 0.2 * w;
	color = mix(color, vec3(0.62, 0.64, 0.56) * (0.4 + 0.6 * dot(color, vec3(0.33))), grime);
	float cloud = breath * smoothstep(0.25, 0.75, w + 0.25 - 0.3 * abs(at.y - 1.3));
	color = mix(color, vec3(dot(color, vec3(0.33))) * 0.7 + 0.25, cloud * 0.55);
	// The pictures have been through the exposure of the world once already.
	ALBEDO = pow(color, vec3(1.2)) * 0.9;
}
