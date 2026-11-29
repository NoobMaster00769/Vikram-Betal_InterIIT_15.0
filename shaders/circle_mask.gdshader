shader_type canvas_item;
render_mode unshaded;
uniform float openness = 0.0;
uniform float softness = 0.035;
void fragment() {
	float distance_from_center = length(UV - vec2(0.5));
	float mask = 1.0 - smoothstep(openness * 0.5 - softness, openness * 0.5, distance_from_center);
	COLOR = texture(TEXTURE, UV) * vec4(1.0, 1.0, 1.0, mask * step(0.001, openness));
}
