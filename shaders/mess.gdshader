shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, fog_disabled;

#include "house_light.gdshaderinc"

// What sticks to your own skin and clothes, drawn as a second coat over the model.
// The model says where every point sits when standing at rest, in metres:
// UV2 is across and up, CUSTOM0.x is front to back. CUSTOM0.y is -1 on the left arm
// and 1 on the right one, CUSTOM0.z the same for the legs.
// The lists hold chest, stomach, left arm, right arm, left leg, right leg.
uniform float on_skin = 0.0;
uniform float blood[6];
uniform float old_blood[6];  // dried, and there for good
uniform float bruise[6];
uniform float sick[6];  // infected
uniform float scars[6];
uniform float wrapped[6];  // 1 bandaged, 2 tied off with thread, 3 both
uniform float wear = 0.0;  // days on the clothes
uniform float pale = 0.0;
uniform float saliva = 0.0;
uniform float snot = 0.0;
uniform float dirt = 0.0;

varying vec3 rest;
varying vec2 limb;
varying vec3 place;

void vertex() {
	rest = vec3(UV2.x, UV2.y, CUSTOM0.x);
	limb = CUSTOM0.yz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / house_unit;
	vec3 world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	K_LOOSE_VERTEX(place, world_n, world_n)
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

// How much of a list applies here.
float here(float list[6]) {
	float trunk = 1.0 - clamp(abs(limb.x) + abs(limb.y), 0.0, 1.0);
	float chest = smoothstep(1.03, 1.09, rest.y);
	return trunk * mix(list[1], list[0], chest)
		+ list[2] * max(-limb.x, 0.0) + list[3] * max(limb.x, 0.0)
		+ list[4] * max(-limb.y, 0.0) + list[5] * max(limb.y, 0.0);
}

// Lays one more colour over what is already there.
void lay(inout vec3 ground, inout float cover, vec3 color, float amount) {
	ground = mix(ground, color, cover > 0.001 ? amount / max(amount + cover * (1.0 - amount), 0.001) : 1.0);
	cover = amount + cover * (1.0 - amount);
}

vec3 k_band(float turned) {
	return mix(vec3(0.6, 0.56, 0.7), vec3(1.0), smoothstep(0.3, 0.55, turned * 0.5 + 0.5));
}

void fragment() {
	vec3 ground = vec3(0.0);
	float cover = 0.0;
	float shine = 0.0;
	vec3 n = normalize(NORMAL);
	// Every pattern costs a lot on the headset, so only what is needed gets worked out.
	float coarse = 0.0;
	if (dirt > 0.0 || (on_skin > 0.5 ? here(bruise) + here(sick) + here(scars) > 0.02 : wear > 0.0)) {
		coarse = cloud(rest * vec3(9.0, 6.0, 9.0) + 11.0);
	}
	float fine = 0.0;
	if (dirt > 0.0 || (on_skin > 0.5 && here(sick) > 0.02)) {
		fine = cloud(rest * vec3(34.0, 34.0, 34.0) + 5.0);
	}

	if (on_skin > 0.5) {
		if (pale > 0.0) {
			lay(ground, cover, vec3(0.62, 0.68, 0.78), 0.4 * pale);
		}
		float hurt = here(bruise);
		if (hurt > 0.02) {
			float a = smoothstep(0.8 - 0.5 * hurt, 1.0 - 0.45 * hurt, coarse);
			lay(ground, cover, mix(vec3(0.55, 0.5, 0.16), vec3(0.24, 0.1, 0.33), smoothstep(0.1, 0.55, a)), a * 0.62);
		}
		float ill = here(sick);
		if (ill > 0.02) {
			float a = smoothstep(0.72 - 0.35 * ill, 0.8 - 0.3 * ill, cloud(rest * 14.0));
			float vein = smoothstep(0.045, 0.01, abs(noise(rest * 30.0) - 0.5)) * smoothstep(0.75 - 0.6 * ill, 0.9 - 0.4 * ill, coarse);
			lay(ground, cover, vec3(0.3, 0.07, 0.09), a * 0.55);
			lay(ground, cover, vec3(0.12, 0.1, 0.05), max(a * smoothstep(0.55, 0.7, fine), vein * 0.8) * 0.8);
		}
		float marks = here(scars);
		if (marks > 0.02) {
			float line_ = abs(noise(rest * vec3(11.0, 23.0, 11.0) + 40.0) - 0.5);
			float a = smoothstep(0.022, 0.008, line_) * smoothstep(0.7 - 0.4 * marks, 0.78 - 0.4 * marks, coarse);
			lay(ground, cover, vec3(0.62, 0.27, 0.26), a * 0.75);
		}
	} else if (wear > 0.0) {
		// Greyer and stained from below, with threads coming loose.
		lay(ground, cover, vec3(0.34, 0.3, 0.27), wear * (0.12 + 0.4 * smoothstep(0.62, 0.42, coarse) + 0.25 * smoothstep(0.6, 0.1, rest.y)));
		float tear = smoothstep(0.03, 0.01, abs(noise(rest * vec3(26.0, 9.0, 26.0) + 9.0) - 0.5)) * smoothstep(0.86 - 0.45 * wear, 0.9 - 0.45 * wear, cloud(rest * 7.0 + 31.0));
		lay(ground, cover, vec3(0.09, 0.07, 0.09), tear * 0.85);
	}
	if (dirt > 0.0) {
		float a = smoothstep(0.75 - 0.45 * dirt, 0.98 - 0.45 * dirt, mix(coarse, fine, 0.25)) * 0.78;
		lay(ground, cover, vec3(0.2, 0.155, 0.12), max(a, 0.22 * dirt * smoothstep(0.35, 0.6, coarse)));
	}
	float dried = here(old_blood) * (1.0 - 0.7 * on_skin);
	if (dried > 0.02) {
		// Dried stains are brown and thin, with a darker line where the wet edge once was.
		float d = cloud(rest * vec3(12.0, 8.0, 12.0) + 60.0) - (0.8 - 0.4 * dried);
		float a = smoothstep(0.0, 0.05, d);
		lay(ground, cover, vec3(0.19, 0.07, 0.05), a * (0.42 + 0.35 * smoothstep(0.07, 0.03, d)));
	}
	float wound = here(blood);
	float cloth = here(wrapped);
	float soak = 0.0;
	if (wound > 0.0 || cloth > 0.5) {
		// Runs down, and creeps along the threads at its edge.
		soak = cloud(rest * vec3(13.0, 6.5, 13.0)) * 0.86 + noise(rest * vec3(70.0, 48.0, 70.0)) * 0.14;
	}
	if (wound > 0.0) {
		float d = soak - (0.76 - 0.3 * wound);
		// A pale damp edge in the cloth, then red, and nearly black where it is soaked through.
		float damp = smoothstep(-0.05, 0.0, d) * (1.0 - on_skin);
		float a = smoothstep(0.0, mix(0.045, 0.015, on_skin), d);
		float deep = smoothstep(0.03, 0.22, d);
		float drops = smoothstep(0.80, 0.83, noise(rest * vec3(46.0, 40.0, 46.0) + 17.0)) * smoothstep(-0.22, -0.05, d);
		lay(ground, cover, vec3(0.42, 0.10, 0.09), damp * 0.4);
		lay(ground, cover, mix(vec3(0.36, 0.02, 0.028), vec3(0.2, 0.004, 0.012), deep), max(a, drops) * mix(0.8, 0.95, deep));
		shine = a * mix(0.15, 0.7, deep);
	}
	if (cloth > 0.5) {
		// Above the elbow, above the knee, around the waist.
		float arm = abs(limb.x);
		float leg = abs(limb.y);
		float along = arm > 0.5 ? (abs(rest.x) - 0.185) / 0.04 : (leg > 0.5 ? (rest.y - 0.64) / 0.07 : (rest.y - 1.0) / 0.06);
		float has = arm > 0.5 ? wrapped[limb.x < 0.0 ? 2 : 3] : (leg > 0.5 ? wrapped[limb.y < 0.0 ? 4 : 5] : wrapped[1]);
		if (mod(has, 2.0) > 0.5 && abs(along) < 1.0) {
			float turns = along * 2.6 + (rest.x + rest.z) * 6.0;
			float fold = smoothstep(0.0, 0.12, abs(fract(turns) - 0.5));
			vec3 gauze = mix(vec3(0.5, 0.45, 0.42), vec3(0.88, 0.85, 0.79), fold) * (0.93 + 0.07 * sin(rest.y * 900.0));
			gauze = mix(gauze, vec3(0.45, 0.04, 0.05), smoothstep(0.5, 0.68, soak) * 0.7);
			lay(ground, cover, gauze, 0.97);
			shine = 0.0;
		}
		if (has > 1.5 && abs(along - 1.35) < 0.13) {
			lay(ground, cover, vec3(0.75, 0.06, 0.13) * (0.75 + 0.25 * sin((rest.x + rest.z + rest.y) * 700.0)), 1.0);
		}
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
		vec3 goo = mix(vec3(0.86, 0.92, 0.96), mix(vec3(0.62, 0.82, 0.24), vec3(0.4, 0.62, 0.08), smoothstep(edge + 0.16, edge, h)), thick);
		float body = mix(0.34, 0.62, thick) + 0.25 * smoothstep(edge + 0.12, edge, h);
		float over = a * body;
		lay(ground, cover, goo, over);
		// Painted highlights, because the game's look has no reflections.
		vec3 r = reflect(-VIEW, n);
		float glint = smoothstep(0.82, 0.9, dot(r, normalize(up + vec3(0.35, 0.0, 0.7))));
		lay(ground, cover, vec3(1.0), glint * a * 0.9);
	}
	if (shine > 0.0) {
		vec3 r = reflect(-VIEW, n);
		float glint = smoothstep(0.93, 0.97, dot(r, normalize(vec3(0.3, 0.7, 0.6))));
		ground = mix(ground, vec3(0.85, 0.5, 0.5), glint * shine);
	}
	if (cover < 0.01) {
		discard;
	}
	n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = r_room >= 0.0 ? ground * k_loose(place, n) : ground * K_OLD(place, n);
	ALPHA = cover;
	ALBEDO = K_HAZE(ALBEDO);
}
