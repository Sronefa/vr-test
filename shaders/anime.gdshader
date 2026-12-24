shader_type spatial;
render_mode specular_disabled, cull_disabled;

// The look of recent anime games in one cheap pass: three flat tones with coloured
// shadows, a clean face, a ring of light on the hair, painted metal and a bright rim.
// KIND: 0 cloth, 1 skin, 2 face, 3 hair, 4 metal, 5 eyes.
uniform int kind = 0;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 half_shadow : source_color = vec3(0.8, 0.78, 0.88);
uniform vec3 deep_shadow : source_color = vec3(0.62, 0.58, 0.74);
uniform vec3 edge_glow : source_color = vec3(0.0);
uniform float rim = 0.35;
// Fine creases on the soles and toes, on the second UV map. Vertex alpha says where.
uniform sampler2D detail : hint_normal, filter_linear_mipmap_anisotropic;
uniform float detail_strength = 0.0;
// In world space, set every frame by AnimeLook.
uniform vec3 head_centre;
uniform vec3 head_forward = vec3(0.0, 0.0, -1.0);
uniform vec3 head_up = vec3(0.0, 1.0, 0.0);
uniform float head_size = 1.0;

varying vec3 world_pos;
varying vec3 ball;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ball = (world_pos - head_centre) / head_size;
}

void fragment() {
	vec4 tex = texture(albedo, UV);
	vec3 c = tex.rgb * tint * COLOR.rgb;
	vec3 n = normalize(NORMAL);
	vec3 up_view = normalize((VIEW_MATRIX * vec4(head_up, 0.0)).xyz);
	if (kind == 2) {
		// Shade the face as a smooth egg, so the nose and lips cast no blotches.
		vec3 egg = ball - head_up * dot(ball, head_up) * 0.75;
		vec3 smooth_n = normalize((VIEW_MATRIX * vec4(egg, 0.0)).xyz);
		n = normalize(mix(n, smooth_n, 0.92));
	} else if (kind == 3) {
		vec3 round_n = normalize((VIEW_MATRIX * vec4(ball, 0.0)).xyz);
		n = normalize(mix(n, round_n, 0.45));
		// The ring of light follows the head and breaks up along the strands.
		float height = dot(normalize(ball), head_up);
		float strand = (sin(UV.x * 190.0) + sin(UV.x * 433.0) + sin(UV.x * 1010.0)) * 0.012;
		float facing = max(0.0, dot(n, VIEW));
		float ring = smoothstep(0.05, 0.035, abs(height - 0.5 - strand + 0.12 * facing));
		c += c * ring * smoothstep(0.35, 0.75, facing) * 0.4;
	} else if (kind == 4) {
		vec3 r = reflect(-VIEW, n);
		float sheen = smoothstep(0.1, 0.16, r.y) * smoothstep(0.62, 0.56, r.y) + smoothstep(0.8, 0.84, r.y);
		c *= mix(0.62, 1.55, clamp(sheen, 0.0, 1.0));
	} else if (kind == 1 && detail_strength > 0.0) {
		vec3 dp1 = dFdx(VERTEX);
		vec3 dp2 = dFdy(VERTEX);
		vec2 du1 = dFdx(UV2);
		vec2 du2 = dFdy(UV2);
		vec3 a = cross(dp2, n);
		vec3 b = cross(n, dp1);
		vec3 t = a * du1.x + b * du2.x;
		vec3 s = a * du1.y + b * du2.y;
		float size = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-20));
		vec3 m = texture(detail, UV2).xyz * 2.0 - 1.0;
		m.xy *= detail_strength * (1.0 - COLOR.a);
		n = normalize(t * size * m.x + s * size * m.y + n * max(m.z, 0.3));
		c *= 1.0 - 0.35 * clamp(length(m.xy), 0.0, 1.0);
	}
	NORMAL = n;
	ALBEDO = c;
	ROUGHNESS = 1.0;
}

void light() {
	float wrap = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	vec3 band;
	if (kind == 5) {
		band = vec3(1.0);
	} else {
		float soft = kind == 2 ? 0.012 : 0.02;
		float lit = smoothstep(0.52 - soft, 0.52 + soft, wrap);
		float mid = smoothstep(0.34 - soft, 0.34 + soft, wrap);
		band = mix(mix(deep_shadow, half_shadow, mid), vec3(1.0), lit);
		// A thin warm line where light turns to shadow.
		band += edge_glow * smoothstep(0.42, 0.52, wrap) * (1.0 - lit);
		float edge = 1.0 - max(0.0, dot(NORMAL, VIEW));
		band += rim * smoothstep(0.68, 0.74, edge) * smoothstep(0.45, 0.65, wrap);
	}
	DIFFUSE_LIGHT += band * LIGHT_COLOR * ATTENUATION / PI;
}
