shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D past_texture : filter_nearest, repeat_disable;
uniform sampler2D future_texture : filter_nearest, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float elapsed = 0.0;
uniform bool unstable = false;
uniform vec2 launch_origin = vec2(0.378, 0.748);
uniform vec2 logical_size = vec2(1672.0, 941.0);

float hash(float value) {
	return fract(sin(value * 83.17 + 14.37) * 43758.5453);
}

vec2 turn(vec2 p, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void fragment() {
	vec2 uv = floor(UV * logical_size / 4.0) * 4.0 / logical_size;
	float torn_band = 0.0;
	float shift = 0.0;
	if (unstable) {
		float band = floor(uv.y * 24.0);
		float tick = floor(elapsed * 12.0);
		torn_band = step(0.70, hash(band + tick * 13.0)) * (1.0 - smoothstep(0.78, 0.96, progress));
		shift = (hash(band + tick * 7.0) - 0.5) * 0.17 * torn_band;
		uv.x = clamp(uv.x + shift, 0.0, 1.0);
	}
	vec2 vanishing_point = vec2(0.50, 0.47);
	vec2 p = (uv - vanishing_point) * vec2(logical_size.x / logical_size.y, 1.0);
	float radial_distance = length(p);
	float travel = clamp((progress - 0.12) / 0.68, 0.0, 1.0);
	float pull = smoothstep(0.0, 0.13, progress);
	vec2 charge_uv = launch_origin + (SCREEN_UV - launch_origin) / (1.0 + pull * 0.24) + vec2(shift, 0.0);
	vec3 live_scene = texture(screen_texture, clamp(charge_uv, vec2(0.001), vec2(0.999))).rgb;
	vec3 corridor = mix(vec3(0.018, 0.028, 0.055), vec3(0.12, 0.22, 0.28), exp(-radial_distance * 5.0));
	float clock = elapsed * 1.05 + travel * 0.65;
	// Fragments of actual environments move from the distance past the camera.
	for (int i = 0; i < 8; i++) {
		float layer = float(i);
		float depth = fract(clock + layer / 8.0);
		float scale = 0.035 + pow(depth, 2.1) * 2.6;
		vec2 offset = vec2(sin(layer * 2.1), cos(layer * 1.8)) * 0.045 * scale;
		vec2 q = turn((p - offset) / scale, sin(layer * 1.7) * 0.14 + sin(elapsed * 0.6) * 0.04);
		float frame_distance = max(abs(q.x) / 0.80, abs(q.y) / 0.46);
		float surface = step(0.62, frame_distance) * step(frame_distance, 1.0);
		float split_a = step(0.12, abs(q.x + q.y * 0.65 + (hash(layer) - 0.5) * 0.5));
		float split_b = step(0.08, abs(q.y - q.x * 0.33));
		surface *= split_a * split_b;
		float fade = smoothstep(0.02, 0.13, depth) * (1.0 - smoothstep(0.86, 1.0, depth));
		vec2 image_uv = clamp(q / vec2(1.60, 0.92) + 0.5, vec2(0.002), vec2(0.998));
		vec3 forest = texture(past_texture, image_uv).rgb;
		vec3 buildings = texture(future_texture, image_uv).rgb;
		float era = mod(layer, 2.0);
		vec3 picture = mix(forest, buildings, era);
		vec3 edge_color = mix(vec3(0.42, 0.78, 0.81), vec3(0.79, 0.64, 0.37), era);
		float border = 1.0 - step(0.025, min(abs(frame_distance - 0.62), abs(frame_distance - 1.0)));
		picture = mix(picture, edge_color, border * 0.88);
		corridor = mix(corridor, picture, surface * fade * 0.86);
	}
	// Sparse streaks describe forward speed without covering the image fragments.
	float angle = atan(p.y, p.x);
	float sector = floor((angle + 3.14159265) / 6.2831853 * 36.0);
	float angular_cell = fract((angle + 3.14159265) / 6.2831853 * 36.0);
	float thin = 1.0 - step(0.018, abs(angular_cell - 0.5));
	float moving_line = step(0.78, fract(radial_distance * 2.4 - elapsed * 3.5 + hash(sector)));
	float streak = thin * moving_line * smoothstep(0.08, 0.28, radial_distance) * 0.42;
	corridor = mix(corridor, vec3(0.55, 0.75, 0.82), streak);
	float center_light = exp(-radial_distance * 24.0) * (0.10 + travel * 0.20);
	corridor += vec3(0.50, 0.69, 0.80) * center_light;
	float enter = smoothstep(0.13, 0.20, progress);
	vec3 color = mix(live_scene, corridor, enter);
	// The destination grows into the same framing used by the actual level.
	float arrival = smoothstep(0.73, 0.95, progress);
	float destination_zoom = mix(1.27, 1.045, arrival);
	vec2 focus = vec2(840.0, 660.0) / logical_size;
	vec2 destination_uv = clamp(focus + (uv - focus) / destination_zoom, vec2(0.001), vec2(0.999));
	vec3 destination = texture(future_texture, destination_uv).rgb;
	color = mix(color, destination, arrival);
	float first_flash = smoothstep(0.07, 0.11, progress) * (1.0 - smoothstep(0.15, 0.21, progress));
	float landing_flash = smoothstep(0.88, 0.96, progress);
	color = mix(color, vec3(0.87, 0.93, 0.92), max(first_flash * 0.92, landing_flash));
	color = mix(color, vec3(0.43, 0.23, 0.54), torn_band * 0.14);
	COLOR = vec4(color, 1.0);
}
