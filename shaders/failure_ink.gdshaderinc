uniform vec4 ink_color : source_color = vec4(0.25, 0.127, 0.062, 1.0);
uniform float contour_strength = 1.57;
uniform float shadow_threshold = 0.52;
uniform float hatching_density = 0.28;
uniform float grain = 0.13;
uniform float bands = 14.0;
uniform vec2 sketch_direction = vec2(1.0);
uniform vec2 sketch_wave = vec2(0.0, 0.014);

const vec2 PRINT_GRID = vec2(560.0, 420.0);

float band_mark(vec2 paper_uv) {
	vec2 draw_uv = vec2(0.5) + (paper_uv - vec2(0.5)) * sketch_direction;
	float row = min(floor(draw_uv.y * bands), bands - 1.0);
	float travel = mix(draw_uv.x, 1.0 - draw_uv.x, mod(row, 2.0));
	float stagger = sin(draw_uv.y * 210.0 + row * 2.5 + sketch_wave.x) * sketch_wave.y;
	return row + clamp(travel + stagger, 0.0, 0.999);
}

float luminance(vec3 rgb) {
	return sqrt(dot(rgb * rgb, vec3(0.299, 0.587, 0.114)));
}

float ink_opacity(sampler2D source, vec2 sample_uv, vec2 p, vec2 paper_uv, vec2 subject_uv) {
	float center = luminance(texture(source, sample_uv).rgb);
	float west = luminance(texture(source, sample_uv - vec2(p.x, 0.0)).rgb);
	float east = luminance(texture(source, sample_uv + vec2(p.x, 0.0)).rgb);
	float north = luminance(texture(source, sample_uv - vec2(0.0, p.y)).rgb);
	float south = luminance(texture(source, sample_uv + vec2(0.0, p.y)).rgb);
	float blur = (center * 2.0 + west + east + north + south) / 6.0;
	float nw = luminance(texture(source, sample_uv - p).rgb);
	float ne = luminance(texture(source, sample_uv + vec2(p.x, -p.y)).rgb);
	float sw = luminance(texture(source, sample_uv + vec2(-p.x, p.y)).rgb);
	float se = luminance(texture(source, sample_uv + p).rgb);
	vec2 gradient = vec2(2.0 * (east - west) + ne + se - nw - sw,
		2.0 * (south - north) + sw + se - nw - ne) * 0.25;
	float edge = length(gradient);
	float focal = 1.0 - smoothstep(0.10, 0.58, length((paper_uv - subject_uv) * vec2(1.0, 0.77)));
	float contour = smoothstep(mix(0.067, 0.026, focal), 0.22, edge * contour_strength);
	float shade = 1.0 - smoothstep(0.03, shadow_threshold, blur);
	vec2 px = paper_uv * PRINT_GRID;
	float hatch = 1.0 - smoothstep(0.12, 0.32, abs(fract((px.x + px.y * 1.5) / 6.0) - 0.5));
	float noise = fract(sin(dot(floor(px), vec2(127.1, 311.7))) * 43758.5453);
	float fine = smoothstep(0.014, 0.09, abs(center - blur)) * (1.0 - contour);
	float cross = 1.0 - smoothstep(0.09, 0.25, abs(fract((px.x - px.y * 1.2) / 8.0) - 0.5));
	float cross_shade = smoothstep(0.68, 0.98, shade) * cross * 0.09 * focal;
	float mark = mix(0.54, 0.91, focal) * contour + fine * focal * 0.23
		+ shade * (0.04 + hatch * hatching_density * mix(0.42, 0.95, focal)) + cross_shade;
	float border = smoothstep(0.0, 0.03 + noise * 0.01,
		min(min(paper_uv.x, 1.0 - paper_uv.x), min(paper_uv.y, 1.0 - paper_uv.y)));
	return clamp(mark, 0.0, 1.0) * (1.0 - grain * noise) * border * ink_color.a;
}

float focused_ink(sampler2D source, vec2 sample_uv, vec2 p, vec2 paper_uv,
		vec2 subject_uv, vec2 span, float focus) {
	if (focus <= 0.0) {
		return 0.0;
	}
	float ink = ink_opacity(source, sample_uv, p, paper_uv, subject_uv);
	if (focus < 0.99) {
		vec2 streak = (paper_uv - vec2(0.5)) * span * (1.0 - focus) * 0.19;
		ink = ink * 0.42 + ink_opacity(source, sample_uv - streak, p, paper_uv, subject_uv) * 0.34
			+ ink_opacity(source, sample_uv + streak, p, paper_uv, subject_uv) * 0.24;
	}
	return ink * focus;
}
