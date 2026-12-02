shader_type canvas_item;

varying vec2 lane_position;
varying vec4 brush;

bool matches_ink(vec3 ink, vec3 swatch) {
	return distance(ink, swatch / 255.0) < 0.009;
}

void vertex() {
	lane_position = VERTEX;
	brush = COLOR;
}

void fragment() {
	float from_center = abs(mod(lane_position.x, 140.0) - 70.0);
	bool old_border = matches_ink(brush.rgb, vec3(71, 102, 83))
		|| matches_ink(brush.rgb, vec3(140, 67, 56))
		|| matches_ink(brush.rgb, vec3(136, 87, 35))
		|| matches_ink(brush.rgb, vec3(102, 81, 114));
	bool gold = matches_ink(brush.rgb, vec3(132, 81, 38));
	if (old_border || (gold && from_center > 31.0 && lane_position.y < 27.0)
			|| (gold && from_center > 46.0 && abs(lane_position.y - 350.0) < 3.0)) {
		discard;
	}
	if (matches_ink(brush.rgb, vec3(255, 225, 167))) {
		// The painted plaque stays pinned to the moving glyph. Its side
		// bevels are aligned with the lane centre, including during a miss.
		float bevel = smoothstep(12.0, 18.0, from_center);
		float engraving = 1.0 - smoothstep(0.55, 1.2, abs(from_center - 13.0));
		vec3 ivory = vec3(1.0, 0.916, 0.738);
		vec3 bronze = vec3(0.778, 0.528, 0.269);
		float lane = floor(lane_position.x / 140.0);
		vec3 enamel = lane < 1.0 ? vec3(0.275, 0.380, 0.329)
			: (lane < 2.0 ? vec3(0.529, 0.298, 0.239)
			: (lane < 3.0 ? vec3(0.502, 0.365, 0.173) : vec3(0.298, 0.325, 0.408)));
		vec3 etched_gold = mix(vec3(0.895, 0.698, 0.398), enamel, 0.5);
		COLOR.rgb = mix(mix(ivory, bronze, bevel), etched_gold, engraving * 0.65);
	} else if (gold && from_center < 4.0 && lane_position.y < 347.0
			&& abs(brush.a - 0.48) < 0.01) {
		float knot = smoothstep(3.0, 4.0, abs(mod(lane_position.y, 9.0) - 4.5));
		COLOR.rgb = mix(vec3(0.85, 0.58, 0.31), vec3(1.0, 0.86, 0.55), knot);
	}
}
