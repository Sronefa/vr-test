shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;

#include "sole_print.gdshaderinc"

// A foot that isn't there: her own skin and dirt, almost without light, falling apart into
// smoke at the edges.
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 dirt_area = vec4(0.0, 0.0, 1.0, 1.0);
uniform float form = 1.0;  // 0 nothing, 1 all of it
uniform float seed = 0.0;
uniform float clock = 0.0;
uniform vec3 eyes;

varying vec3 foot;
varying vec3 world_n;
varying vec3 world_at;

float m_hash(vec3 p) {
	p = fract(p * 0.3183 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float m_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(m_hash(i), m_hash(i + vec3(1, 0, 0)), f.x), mix(m_hash(i + vec3(0, 1, 0)), m_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(m_hash(i + vec3(0, 0, 1)), m_hash(i + vec3(1, 0, 1)), f.x), mix(m_hash(i + vec3(0, 1, 1)), m_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	foot = VERTEX;
	on_print = CUSTOM0.xyz;
	world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// Smoke drifts off her heel and ankle, away from you.
	float loose = smoothstep(0.1, 0.45, VERTEX.y) + (1.0 - form) * 0.6;
	VERTEX += vec3(sin(clock * 1.1 + VERTEX.z * 9.0), 1.6, cos(clock * 0.8 + VERTEX.x * 11.0)) * loose * 0.05;
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// In front of everything that is real, your own knees too, but not of itself.
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world_at, 1.0);
	POSITION.z = POSITION.w * (0.99 + 0.009 / (1.0 + distance(world_at, eyes)));
}

void fragment() {
	vec3 seen = normalize(eyes - world_at);
	vec3 n = normalize(world_n);
	vec2 crease = texture(detail, UV2).xy * 2.0 - 1.0;
	float furrow = 0.0;
	if (printed && COLOR.a < 0.4) {
		Print p = k_print(on_print.xy);
		crease = p.slope;
		furrow = max(p.depth, 0.55 * p.groove * p.seen);
	}
	float face = max(dot(n, seen), 0.0);
	// The only light comes from below, the way a face is lit in the dark.
	float light = smoothstep(-0.2, 0.9, dot(n, normalize(seen * 0.8 + vec3(0.0, -0.55, 0.0))));
	light *= 1.0 - 0.75 * clamp(length(crease) * 1.4, 0.0, 1.0);
	float grime = texture(dirt, (UV2 - dirt_area.xy) / dirt_area.zw).r;
	float smear = m_noise(foot * 9.0 + seed) * 0.6 + m_noise(foot * 31.0 + seed) * 0.4;
	grime = clamp(smoothstep(0.2, 1.0, grime) + smoothstep(0.45, 0.8, smear) * 0.6, 0.0, 1.0);
	vec3 skin = texture(albedo, UV).rgb * vec3(0.62, 0.4, 0.46);
	grime = clamp(grime + furrow * 0.5, 0.0, 1.0);
	light *= 1.0 - 0.45 * furrow;
	skin = mix(skin, vec3(0.05, 0.035, 0.03), grime * 0.85);
	ALBEDO = skin * (0.12 + 0.88 * light) + vec3(0.1, 0.02, 0.06) * pow(1.0 - face, 3.0);
	// It comes together out of smoke, and the ankle never quite does.
	float smoke = m_noise(vec3(foot.x * 6.0, foot.y * 6.0 - clock * 0.35, foot.z * 6.0) + seed) * 0.65
		+ m_noise(vec3(foot.xz * 17.0, clock * 0.5 + foot.y * 17.0)) * 0.35;
	float whole = form * 1.5 - 0.25 - smoothstep(0.12, 0.42, foot.y) * 0.9;
	ALPHA = smoothstep(smoke - 0.12, smoke + 0.2, whole) * smoothstep(0.0, 0.1, form);
	if (ALPHA < 0.04) {
		discard;
	}
}
