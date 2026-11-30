shader_type canvas_item;

void fragment() {
	vec3 palette = texture(TEXTURE, UV).rgb;
	// Key out the electricity baked into the original Rajput attack sheet.
	bool cyan = palette.g > 0.92 && palette.b > 0.87 && palette.r < 0.24;
	bool white = palette.r > 0.97 && palette.g > 0.99 && palette.b > 0.99;
	if (cyan || white) {
		COLOR.a = 0.0;
	}
}
