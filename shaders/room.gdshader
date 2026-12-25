shader_type spatial;
render_mode specular_disabled;

// Surfaces of the house. One pass, one noise texture, no real-time shadows: the
// floor reads its shadows and sunlight from a small map made when the room is built.
// KIND: 0 paint, 1 wood, 2 tiles, 3 metal, 4 cloth, 5 paper,
// 6 colours from a picture, with a weave where UV2.x is 1.
uniform int kind = 0;
uniform vec3 color : source_color = vec3(1.0);
uniform vec3 second : source_color = vec3(1.0);
uniform float size = 0.0;  // of a tile or stripe, in layout units
uniform float unit = 2.85;  // one layout unit in metres
uniform float grounded = 0.0;  // 1 for the floor itself
uniform vec2 half_room = vec2(40.0, 30.0);  // layout units
uniform vec2 room_middle = vec2(0.0);
uniform float sun = 1.0;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground : filter_linear, repeat_disable;
uniform vec3 half_shadow : source_color = vec3(0.85, 0.8, 0.93);
uniform vec3 deep_shadow : source_color = vec3(0.68, 0.6, 0.82);

varying vec3 place;
varying vec3 facing;
varying float corner;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / unit;
	facing = abs(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
	corner = UV2.x;
}

void fragment() {
	vec3 c = color;
	// Lay the pattern flat on whichever way the surface faces.
	vec2 q = facing.y > 0.7 ? place.xz : (facing.x > facing.z ? place.zy : place.xy);
	float broad = texture(noise, q * 0.02).r;
	float fine = texture(noise, q * 0.31).r;
	float sheen = 0.0;
	if (kind == 1) {
		vec2 along = facing.y > 0.7 ? q : q.yx;
		float grain = texture(noise, along * vec2(0.025, 0.6)).r;
		float lines = texture(noise, along * vec2(0.012, 0.17)).r;
		c = mix(c, second, smoothstep(0.42, 0.62, lines) * 0.4);
		c *= 0.93 + 0.14 * smoothstep(0.35, 0.65, grain);
	} else if (kind == 2) {
		vec2 cell = floor(q / size + 0.001);
		vec2 f = abs(fract(q / size + 0.001) - 0.5) * size;
		float to_edge = size * 0.5 - max(f.x, f.y);
		float blur = max(fwidth(to_edge), 0.004);
		c = mod(cell.x + cell.y, 2.0) < 1.0 ? color : second;
		c *= 0.96 + 0.08 * fract(sin(dot(cell, vec2(12.99, 78.23))) * 437.5);
		// Each tile has a soft bright border before the grout begins.
		c *= 1.0 + 0.07 * (1.0 - smoothstep(0.12, 0.2, to_edge));
		float speck = texture(noise, q * 1.7).r;
		c *= 1.0 - 0.05 * smoothstep(0.62, 0.7, speck) - 0.02 * smoothstep(0.55, 0.65, fine);
		float scratch = texture(noise, vec2(q.x + q.y, q.x - q.y) * vec2(0.045, 1.1)).r;
		c *= 1.0 + 0.07 * smoothstep(0.7, 0.74, scratch);
		c = mix(c * vec3(0.58, 0.5, 0.55), c, smoothstep(0.05 - blur, 0.05 + blur, to_edge));
		sheen = 0.16;
	} else if (kind == 3) {
		vec3 r = reflect(-VIEW, normalize(NORMAL));
		float band = smoothstep(0.05, 0.12, r.y) * smoothstep(0.6, 0.52, r.y) + smoothstep(0.78, 0.84, r.y);
		c *= mix(0.78, 1.12, clamp(band, 0.0, 1.0)) * (0.96 + 0.08 * texture(noise, q * vec2(0.03, 2.0)).r);
	} else if (kind == 4) {
		if (size > 0.0) {
			vec2 s = step(0.5, fract(q / (size * 2.0)));
			c = mix(color, second, 0.5 * (s.x + s.y));
		}
		vec2 thread = sin(q * 60.0);
		float near = 1.0 - smoothstep(0.02, 0.06, max(fwidth(q.x), fwidth(q.y)));
		c *= 1.0 + 0.1 * thread.x * thread.y * near;
	} else if (kind == 5) {
		if (size > 0.0) {
			c = fract((q.x + q.y) / size) < 0.35 ? second : color;
		}
		c *= 0.95 + 0.1 * texture(noise, q * 2.3).r;
	} else if (kind == 6) {
		c = texture(picture, UV).rgb;
		vec2 thread = sin(q * 60.0);
		float near = 1.0 - smoothstep(0.02, 0.06, max(fwidth(q.x), fwidth(q.y)));
		c *= 1.0 + 0.1 * thread.x * thread.y * near * corner;
	}
	c *= 0.98 + 0.04 * broad;
	if (kind != 6) {
		c *= 1.0 + 0.16 * corner;
	}
	if (grounded > 0.5) {
		vec3 map = texture(ground, (place.xz - room_middle + half_room) / (2.0 * half_room)).rgb;
		c *= mix(vec3(0.5, 0.42, 0.66), vec3(1.0), map.r);
		c += c * vec3(0.4, 0.28, 0.08) * smoothstep(0.35, 0.65, map.g) * sun;
	} else {
		// Everything gets a little darker and cooler toward the floor.
		float low = smoothstep(0.0, 9.0, place.y);
		c *= mix(vec3(0.7, 0.63, 0.8), vec3(1.0), low);
	}
	float edge = 1.0 - max(0.0, dot(normalize(NORMAL), VIEW));
	c += sheen * edge * edge * edge * vec3(1.0, 0.96, 0.9) * (0.5 + 0.5 * sun);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}

void light() {
	float wrap = dot(normalize(NORMAL), LIGHT) * 0.5 + 0.5;
	float lit = smoothstep(0.7, 0.74, wrap);
	float mid = smoothstep(0.42, 0.46, wrap);
	vec3 band = mix(mix(deep_shadow, half_shadow, mid), vec3(1.0), lit);
	DIFFUSE_LIGHT += band * LIGHT_COLOR * ATTENUATION / PI;
}
