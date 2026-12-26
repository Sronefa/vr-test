// Mucus: thin and clear at the edge, cloudy yellow-green where it is thick, with whitish
// clots, bubbles and a wet, hard shine. Used by what flies (slime) and what has landed (splat).
#include "house_light.gdshaderinc"

// Whoever uses this calls K_LOOSE_VERTEX first, in vertex().
vec3 snot_light(vec3 world, vec3 n) {
	if (r_room < 0.0) {
		return vec3(1.0);
	}
	// It stays green under a pink lamp, and doesn't burn out in the sun.
	vec3 light = k_loose(world / house_unit, n);
	light = mix(light, vec3(dot(light, vec3(0.3, 0.5, 0.2))), 0.55);
	return light / max(1.0, max(light.r, max(light.g, light.b)) / 1.1);
}

// `thick` and `clot` go from 0 to 1, `bubble` from 0 beside one to 1 on its skin.
vec4 snot(vec3 n, vec3 eye, float thick, float clot, float bubble_, vec3 light) {
	float face = clamp(dot(n, eye), 0.0, 1.0);
	float bubble = smoothstep(0.1, 0.4, bubble_);
	float skin = smoothstep(0.55, 0.95, bubble_);
	vec3 color = mix(vec3(0.28, 0.42, 0.06), vec3(0.5, 0.66, 0.13), smoothstep(0.05, 0.65, thick));
	color = mix(color, vec3(0.74, 0.78, 0.36), smoothstep(0.0, 1.0, clot) * 0.6);
	color = mix(color, vec3(0.5, 0.45, 0.1), smoothstep(0.75, 1.0, thick) * 0.35);
	// Light goes in at the top and comes out at the thin side.
	color *= mix(0.72, 1.12, smoothstep(-0.5, 0.9, n.y + n.x * 0.35));
	color = mix(color, vec3(0.86, 0.92, 0.55), bubble * 0.3 + skin * 0.4);
	color *= light;
	float grazing = pow(1.0 - face, 3.0);
	color = mix(color, vec3(0.82, 0.9, 0.78) * light, grazing * 0.45);
	vec3 back = reflect(-eye, n);
	float shine = smoothstep(0.9, 0.955, dot(back, normalize(vec3(0.35, 0.85, 0.3))));
	shine = max(shine, 0.7 * smoothstep(0.93, 0.97, dot(back, normalize(vec3(-0.6, 0.6, -0.45)))));
	shine = max(shine, 0.35 * smoothstep(0.6, 0.95, dot(back, vec3(0.0, 1.0, 0.0))));
	float alpha = mix(0.42, 0.95, smoothstep(0.0, 0.6, thick));
	alpha = mix(alpha, alpha * 0.8, bubble * (1.0 - skin));
	alpha = max(alpha, grazing * 0.7);
	vec3 white = mix(vec3(1.0), light, 0.55);
	return vec4(mix(color, white, shine), max(alpha, shine * 0.95));
}
