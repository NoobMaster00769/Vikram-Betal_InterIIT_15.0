shader_type canvas_item;
render_mode unshaded;

void fragment() {
	// Lift the dark wood and metal midtones while preserving the sprite detail.
	COLOR.rgb = clamp(pow(COLOR.rgb, vec3(0.6)) * 1.35, vec3(0.0), vec3(1.0));
}
