shader_type canvas_item;
render_mode unshaded;
uniform float strength = 0.65;
void fragment() {
	float edge = smoothstep(0.28, 0.72, length((UV - 0.5) * vec2(1.0, 0.85)));
	COLOR = vec4(0.0, 0.0, 0.0, edge * strength);
}
