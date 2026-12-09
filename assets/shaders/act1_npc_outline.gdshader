shader_type canvas_item;

uniform float width_pixels;
uniform sampler2D art : filter_nearest, repeat_disable;
uniform vec4 cloth_tint : source_color = vec4(0.0);

vec4 sample_sprite(vec2 point) {
	if (any(lessThan(point, vec2(0.0))) || any(greaterThan(point, vec2(1.0)))) {
		return vec4(0.0);
	}
	return texture(art, point);
}

void vertex() {
	VERTEX += sign(UV - vec2(0.5)) * width_pixels;
}

void fragment() {
	vec2 pad = TEXTURE_PIXEL_SIZE * width_pixels;
	vec2 point = UV * (vec2(1.0) + pad * 2.0) - pad;
	vec4 base = sample_sprite(point);
	if (base.a >= 0.5) {
		if (base.g > base.r * 1.06 && base.g > base.b * 1.08) {
			float shade = dot(base.rgb, vec3(0.2126, 0.7152, 0.0722));
			base.rgb = mix(base.rgb, clamp(cloth_tint.rgb * shade / 0.33, vec3(0.0), vec3(1.0)), cloth_tint.a);
		}
		COLOR = vec4(base.rgb, 1.0);
	} else {
		float edge = 0.0;
		for (int index = 0; index < 8; index++) {
			float angle = float(index) * TAU / 8.0;
			vec2 direction = vec2(cos(angle), sin(angle));
			edge = max(edge, sample_sprite(point + direction * pad).a);
		}
		if (edge < 0.5) {
			discard;
		}
		COLOR = vec4(0.067, 0.055, 0.071, 1.0);
	}
}
