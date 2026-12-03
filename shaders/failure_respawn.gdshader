shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/failure_ink.gdshaderinc"

uniform sampler2D paper_source : source_color, filter_nearest, repeat_disable;
uniform sampler2D gameplay : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 paper_origin;
uniform vec2 paper_u;
uniform vec2 paper_v;
uniform vec3 paper_tint : source_color;
uniform vec2 destination_subject = vec2(0.5, 0.61);
uniform vec4 opening_crop = vec4(0.0, 0.0, 1.0, 1.0);
uniform float screen_mapping = 1.0;
uniform float draw_progress = 1.0;
uniform float focus = 0.0;
uniform float reveal = 1.0;
uniform float opacity = 1.0;

float grain_cell(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float brush_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(
		mix(grain_cell(cell), grain_cell(cell + vec2(1.0, 0.0)), blend.x),
		mix(grain_cell(cell + vec2(0.0, 1.0)), grain_cell(cell + vec2(1.0)), blend.x),
		blend.y);
}

float brush_stroke(vec2 at, vec2 start, vec2 end, float arc, float width, float variation, float travel, float feather) {
	if (travel <= 0.0) {
		return 0.0;
	}
	vec2 path = end - start;
	float length_of_path = length(path);
	vec2 axis = path / length_of_path;
	vec2 from_start = at - start;
	float along = dot(from_start, axis);
	float t = clamp(along / length_of_path, 0.0, 1.0);
	float across = dot(from_start, vec2(-axis.y, axis.x)) - arc * sin(t * PI);
	float tip = max(along - travel * length_of_path, 0.0);
	float tail = max(-along, 0.0);
	float taper = mix(1.0, 0.46, smoothstep(0.06, 1.0, t));
	float radius = width * taper * (1.0 + 0.09 * sin(t * 5.3 + variation));
	radius *= smoothstep(0.0, 0.10, travel);
	float distance_to_stroke = length(vec2(max(tip * 1.95, tail * 1.55), across)) - radius;
	float edge_margin = 0.04 + feather;
	if (distance_to_stroke < -edge_margin) {
		return 1.0;
	}
	if (distance_to_stroke > edge_margin) {
		return 0.0;
	}
	float bristles = brush_noise(vec2(along * 12.0, across * 170.0)) - 0.5;
	float edge = ((brush_noise(at * 28.0) - 0.5) * 0.052 + bristles * 0.027) * taper;
	return 1.0 - smoothstep(-feather, feather, distance_to_stroke + edge);
}

float corner_sweep(vec2 screen_uv, float progress, float feather) {
	// A curved brush front travels from the lower left to the upper right.
	vec2 direction = vec2(screen_uv.x, 1.0 - screen_uv.y);
	float cross = direction.x - direction.y;
	float distance = (direction.x + direction.y) * 0.5 + 0.13 * cross * cross
		- mix(-0.03, 1.03, progress);
	if (abs(distance) < 0.03) {
		distance += (brush_noise(vec2(cross * 180.0, distance * 15.0)) - 0.5) * 0.012;
	}
	return 1.0 - smoothstep(-feather, feather, distance);
}

float brushed_color(vec2 screen_uv, vec2 screen_pixel, float progress) {
	vec2 extent = vec2(screen_pixel.y / screen_pixel.x, 1.0);
	vec2 at = screen_uv * extent;
	float feather = max(2.0 * screen_pixel.y, 0.006);
	float lower = brush_stroke(at, vec2(1.10, 0.85) * extent, vec2(0.35, 0.63) * extent,
		-0.08, 0.073, 0.40, smoothstep(0.0, 0.22, progress), feather);
	float middle = brush_stroke(at, vec2(-0.10, 0.54) * extent, vec2(0.66, 0.39) * extent,
		-0.17, 0.165, 1.90, smoothstep(0.22, 0.45, progress), feather);
	float upper = brush_stroke(at, vec2(0.71, -0.13) * extent, vec2(1.02, 0.44) * extent,
		0.13, 0.105, -0.75, smoothstep(0.45, 0.65, progress), feather);
	float sweep = corner_sweep(screen_uv, smoothstep(0.65, 1.0, progress), feather * 1.6);
	return max(max(lower, middle), max(upper, sweep));
}

void fragment() {
	// The moving illustration clips a fixed, pixel-aligned gameplay view.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	if (draw_progress < 1.0 && band_mark(UV) > draw_progress * bands) {
		discard;
	}
	vec2 texel = vec2(length(vec2(dx.x, dy.x)), length(vec2(dx.y, dy.y)));
	vec2 span = mix(opening_crop.zw, SCREEN_PIXEL_SIZE / max(texel, vec2(0.000001)), screen_mapping);
	vec2 sample_uv = mix(opening_crop.xy + UV * opening_crop.zw, SCREEN_UV, screen_mapping);
	vec3 color = textureLod(gameplay, sample_uv, 0.0).rgb;
	if (reveal > 0.0) {
		float drawn = 1.0 - brushed_color(SCREEN_UV, SCREEN_PIXEL_SIZE, 1.0 - reveal);
		if (drawn > 0.0) {
			vec3 paper = texture(paper_source, paper_origin + UV.x * paper_u + UV.y * paper_v).rgb * paper_tint;
			vec2 step_uv = max(SCREEN_PIXEL_SIZE, 1.45 * span / PRINT_GRID);
			vec2 focal = UV + (destination_subject - sample_uv) / span;
			float alpha = focused_ink(gameplay, sample_uv, step_uv, UV, focal, span, focus);
			color = mix(color, mix(paper, ink_color.rgb, alpha), drawn);
		}
	}
	COLOR = vec4(color, opacity);
}
