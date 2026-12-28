// The skin under a foot: smooth, with a soft blush where it carries her, hardly a fold, and from
// close up fine ridges in loops and whorls like a fingerprint. The two maps lie flat under the foot as it stands (painted once for
// each model), so a point on her sole is found by where it was over the floor.
uniform bool printed = false;
uniform sampler2D ridges : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D creases : filter_linear_mipmap_anisotropic, repeat_disable;  // slope across, slope along, depth, redness
varying vec3 on_print;  // place on the maps, and whether this belongs to a foot at all

struct Print {
	float groove;  // 0 on top of a ridge, 1 in between
	float seen;  // how far the ridges are still apart from here
	float depth;  // of the folds
	float red;
	vec2 slope;
};

Print k_print(vec2 at) {
	Print p;
	vec4 c = texture(creases, at);
	p.depth = c.b;
	p.red = c.a;
	p.slope = (c.rg * 2.0 - 1.0) * vec2(1.0, 1.0);
	vec2 texel = 1.0 / vec2(textureSize(ridges, 0));
	vec2 wide = fwidth(at) / texel;
	p.seen = smoothstep(4.2, 1.6, max(wide.x, wide.y));
	p.groove = 0.0;
	if (p.seen > 0.0) {
		float h = texture(ridges, at).r;
		p.groove = smoothstep(0.62, 0.2, h);
		vec2 up = vec2(texture(ridges, at + vec2(texel.x, 0.0)).r, texture(ridges, at + vec2(0.0, texel.y)).r) - h;
		// Folds run over the ridges.
		p.slope += up * 0.34 * p.seen * (1.0 - 0.7 * p.depth);
	}
	return p;
}
