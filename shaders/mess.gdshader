shader_type spatial;
render_mode specular_disabled, cull_back, depth_draw_never;

// What sticks to your own skin and clothes, drawn as a second coat over the model.
// The model says where every point sits when standing at rest, in metres:
// UV2 is across and up, CUSTOM0.x is front to back. CUSTOM0.y is -1 on the left arm
// and 1 on the right one, CUSTOM0.z the same for the legs.
uniform vec4 blood_limbs = vec4(0.0);  // left arm, right arm, left leg, right leg
uniform float blood_trunk = 0.0;
uniform float saliva = 0.0;
uniform float snot = 0.0;
uniform float dirt = 0.0;

varying vec3 rest;
varying vec2 limb;

void vertex() {
	rest = vec3(UV2.x, UV2.y, CUSTOM0.x);
	limb = CUSTOM0.yz;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float cloud(vec3 p) {
	return noise(p) * 0.6 + noise(p * 2.3 + 7.0) * 0.28 + noise(p * 5.1 + 3.0) * 0.12;
}

void fragment() {
	vec3 ground = vec3(0.0);
	float cover = 0.0;
	float shine = 0.0;
	vec3 n = normalize(NORMAL);

	if (dirt > 0.0) {
		float grime = cloud(rest * vec3(9.0, 6.0, 9.0) + 11.0);
		float a = smoothstep(0.75 - 0.6 * dirt, 1.05 - 0.6 * dirt, grime) * 0.75;
		a = max(a, 0.22 * dirt * smoothstep(0.35, 0.6, grime));
		ground = vec3(0.2, 0.155, 0.12);
		cover = a;
	}
	float wound = blood_trunk * (1.0 - clamp(abs(limb.x) + abs(limb.y), 0.0, 1.0));
	wound += blood_limbs.x * max(-limb.x, 0.0) + blood_limbs.y * max(limb.x, 0.0);
	wound += blood_limbs.z * max(-limb.y, 0.0) + blood_limbs.w * max(limb.y, 0.0);
	if (wound > 0.0) {
		float soak = cloud(rest * vec3(14.0, 9.0, 14.0));
		float a = smoothstep(0.78 - 0.55 * wound, 0.86 - 0.52 * wound, soak);
		ground = mix(ground, mix(vec3(0.42, 0.012, 0.03), vec3(0.24, 0.0, 0.02), smoothstep(0.45, 0.7, soak)), a);
		cover = max(cover, a * 0.92);
		shine = max(shine, a * 0.5);
	}
	// Wet things run down, so their pattern is stretched along the body.
	float slime = max(saliva, snot);
	if (slime > 0.0) {
		vec3 p = rest * vec3(16.0, 5.5, 16.0) + 23.0;
		float h = cloud(p);
		float edge = 0.74 - 0.42 * slime;
		float a = smoothstep(edge, edge + 0.05, h);
		// Thick at the rim, like something that clings.
		float e = 0.05;
		vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		vec3 right = normalize(cross(up, n) + vec3(0.0001));
		float hy = cloud(p + vec3(0.0, e * 5.0, 0.0)) - h;
		float hx = cloud(p + vec3(e * 5.0, 0.0, e * 5.0)) - h;
		n = normalize(n - (up * hy + right * hx) * 2.2 * a);
		float thick = snot / max(slime, 0.001);
		vec3 goo = mix(vec3(0.86, 0.92, 0.96), vec3(0.72, 0.8, 0.32), thick);
		float body = mix(0.34, 0.5, thick) + 0.25 * smoothstep(edge + 0.12, edge, h);
		float over = a * body;
		ground = mix(ground, goo, cover > 0.0 ? over : 1.0);
		cover = max(cover, over);
		// Painted highlights, because the game's look has no reflections.
		vec3 r = reflect(-VIEW, n);
		float glint = smoothstep(0.82, 0.9, dot(r, normalize(up + vec3(0.35, 0.0, 0.7))));
		ground = mix(ground, vec3(1.0), glint * a);
		cover = max(cover, glint * a * 0.9);
	}
	if (shine > 0.0) {
		vec3 r = reflect(-VIEW, n);
		float glint = smoothstep(0.93, 0.97, dot(r, normalize(vec3(0.3, 0.7, 0.6))));
		ground = mix(ground, vec3(0.85, 0.5, 0.5), glint * shine);
	}
	if (cover < 0.01) {
		discard;
	}
	NORMAL = n;
	ALBEDO = ground;
	ALPHA = cover;
	ROUGHNESS = 1.0;
}

void light() {
	float lit = smoothstep(0.3, 0.55, dot(NORMAL, LIGHT) * 0.5 + 0.5);
	DIFFUSE_LIGHT += mix(vec3(0.6, 0.56, 0.7), vec3(1.0), lit) * LIGHT_COLOR * ATTENUATION / PI;
}
