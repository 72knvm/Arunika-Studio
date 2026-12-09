shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D other_era : filter_nearest, repeat_disable;
uniform vec2 logical_size = vec2(1672.0, 941.0);
uniform float elapsed = 0.0;
uniform vec2 cue_center = vec2(1040.0, 610.0);
uniform float glimpse : hint_range(0.0, 1.0) = 0.0;
uniform float jump : hint_range(0.0, 1.0) = 0.0;
uniform vec2 origin = vec2(648.0, 706.0);

float cross2(vec2 a, vec2 b) {
	return a.x * b.y - a.y * b.x;
}

float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 span = b - a;
	float progress = clamp(dot(p - a, span) / dot(span, span), 0.0, 1.0);
	return length(p - a - span * progress);
}

float triangle(vec2 p, vec2 a, vec2 b, vec2 c) {
	float ca = cross2(b - a, p - a);
	float cb = cross2(c - b, p - b);
	float cc = cross2(a - c, p - c);
	bool inside = (ca >= 0.0 && cb >= 0.0 && cc >= 0.0) || (ca <= 0.0 && cb <= 0.0 && cc <= 0.0);
	float edge = min(segment_distance(p, a, b), min(segment_distance(p, b, c), segment_distance(p, c, a)));
	return inside ? -edge : edge;
}

float quad(vec2 p, vec2 a, vec2 b, vec2 c, vec2 d) {
	float ca = cross2(b - a, p - a);
	float cb = cross2(c - b, p - b);
	float cc = cross2(d - c, p - c);
	float cd = cross2(a - d, p - d);
	bool inside = (min(min(ca, cb), min(cc, cd)) >= 0.0) || (max(max(ca, cb), max(cc, cd)) <= 0.0);
	float edge = min(min(segment_distance(p, a, b), segment_distance(p, b, c)), min(segment_distance(p, c, d), segment_distance(p, d, a)));
	return inside ? -edge : edge;
}

float hexagon(vec2 p, vec2 a, vec2 b, vec2 c, vec2 d, vec2 e, vec2 f) {
	float ca = cross2(b - a, p - a);
	float cb = cross2(c - b, p - b);
	float cc = cross2(d - c, p - c);
	float cd = cross2(e - d, p - d);
	float ce = cross2(f - e, p - e);
	float cf = cross2(a - f, p - f);
	bool inside = min(min(min(ca, cb), min(cc, cd)), min(ce, cf)) >= 0.0 || max(max(max(ca, cb), max(cc, cd)), max(ce, cf)) <= 0.0;
	float edge = min(min(segment_distance(p, a, b), segment_distance(p, b, c)), min(segment_distance(p, c, d), segment_distance(p, d, e)));
	edge = min(edge, min(segment_distance(p, e, f), segment_distance(p, f, a)));
	return inside ? -edge : edge;
}

vec2 drift(float seed, vec2 outward) {
	vec2 breathing = vec2(sin(elapsed * 1.35 + seed), cos(elapsed * 1.05 + seed * 1.7)) * 4.0;
	vec2 movement = breathing + outward * jump * 30.0;
	return floor(movement / 4.0) * 4.0;
}

void fragment() {
	vec2 p = floor(UV * logical_size / 4.0) * 4.0;
	vec3 present = texture(screen_texture, SCREEN_UV).rgb;
	float radius = jump * 1800.0;
	float distance_from_belt = length(p - origin);
	float wave = (1.0 - smoothstep(radius - 54.0, radius + 36.0, distance_from_belt)) * step(0.001, jump);
	vec3 other = texture(other_era, UV).rgb;
	vec3 color = mix(present, other, wave);
	float enabled = smoothstep(0.0, 0.10, glimpse) * (1.0 - smoothstep(0.55, 0.95, jump));
	vec2 center = cue_center;
	vec2 local = p - center;
	if (enabled > 0.001 && abs(local.x) < 238.0 && abs(local.y) < 254.0) {
		float growth = max(0.12, smoothstep(0.0, 0.20, glimpse));
		vec2 q = floor(local / growth / 4.0) * 4.0;
		vec2 a = q - drift(0.4, vec2(0.5, -1.0));
		float main_piece = hexagon(a, vec2(-20, -34), vec2(16, -132), vec2(80, -170), vec2(126, -130), vec2(94, -38), vec2(24, 28));
		vec2 b = q - drift(1.5, vec2(-0.3, 1.0));
		float bottom = quad(b, vec2(-30, 36), vec2(36, 48), vec2(16, 146), vec2(-36, 196));
		vec2 c = q - drift(2.3, vec2(-1.0, -0.5));
		float left = quad(c, vec2(-38, -12), vec2(-110, -90), vec2(-152, -50), vec2(-122, -6));
		vec2 d = q - drift(3.1, vec2(1.0, 0.6));
		float right = quad(d, vec2(52, 54), vec2(136, 56), vec2(166, 130), vec2(98, 112));
		vec2 e = q - drift(4.2, vec2(-1.0, 0.6));
		float low_left = triangle(e, vec2(-32, 62), vec2(-106, 94), vec2(-76, 54));
		vec2 f = q - drift(5.1, vec2(-0.2, -1.0));
		float top = triangle(f, vec2(-16, -88), vec2(-20, -152), vec2(-40, -124));
		float pane_distance = min(min(main_piece, bottom), min(min(left, right), min(low_left, top)));
		// Detached edge fragments remain separated by visible gaps.
		vec2 g = q - drift(6.4, vec2(1.0, -0.3));
		float chip_a = triangle(g, vec2(160, -52), vec2(184, -72), vec2(180, -28));
		vec2 h = q - drift(7.7, vec2(-1.0, -0.1));
		float chip_b = triangle(h, vec2(-168, -20), vec2(-192, -32), vec2(-180, 0));
		vec2 i = q - drift(8.8, vec2(-0.8, 0.8));
		float chip_c = triangle(i, vec2(-80, 132), vec2(-108, 152), vec2(-96, 116));
		vec2 j = q - drift(9.4, vec2(0.7, -1.0));
		float chip_d = triangle(j, vec2(124, -184), vec2(148, -208), vec2(152, -184));
		float chips = min(min(chip_a, chip_b), min(chip_c, chip_d));
		float shape = min(pane_distance, chips);
		float fill = 1.0 - step(0.01, shape);
		float inner_edge = fill * (1.0 - step(4.1, abs(shape)));
		float outer_edge = (1.0 - step(4.1, shape)) * (1.0 - fill);
		float glow = max(0.0, 1.0 - max(0.0, shape) / 16.0) * (1.0 - fill) * 0.18;
		vec2 future_uv = clamp(UV + vec2(sin(elapsed * 0.8) * 4.0, 0.0) / logical_size, vec2(0.001), vec2(0.999));
		vec3 era_image = texture(other_era, future_uv).rgb;
		vec3 tint = mix(vec3(0.40, 0.69, 0.79), vec3(0.67, 0.46, 0.85), clamp((q.y + 180.0) / 380.0, 0.0, 1.0));
		vec3 glass = mix(era_image, tint, 0.10);
		float body_opacity = mix(0.55, 0.94, 1.0 - step(0.01, pane_distance));
		color = mix(color, glass, fill * enabled * body_opacity);
		vec3 edge_color = mix(vec3(0.61, 0.91, 0.90), vec3(0.68, 0.47, 0.90), clamp((q.y + 80.0) / 300.0, 0.0, 1.0));
		color = mix(color, edge_color, clamp((inner_edge * 0.92 + outer_edge * 0.64 + glow) * enabled, 0.0, 1.0));
		float internal_crack = min(segment_distance(a, vec2(34, -130), vec2(58, -86)), segment_distance(a, vec2(58, -86), vec2(28, -42)));
		float line = (1.0 - step(2.2, internal_crack)) * (1.0 - step(0.01, main_piece));
		color = mix(color, edge_color, line * 0.45 * enabled);
		float core = max(0.0, 1.0 - length(q / vec2(18.0, 14.0)));
		float flare = (1.0 - step(3.0, abs(q.y))) * (1.0 - smoothstep(20.0, 58.0, abs(q.x)));
		float heartbeat = 0.52 + 0.18 * sin(elapsed * 3.2);
		color = mix(color, vec3(0.94, 0.91, 0.76), (core * 0.9 + flare * 0.35) * heartbeat * enabled);
	}
	float wave_edge = (1.0 - smoothstep(6.0, 42.0, abs(distance_from_belt - radius))) * step(0.001, jump) * (1.0 - jump);
	color = mix(color, vec3(0.78, 0.86, 0.86), wave_edge * 0.36);
	COLOR = vec4(color, 1.0);
}

