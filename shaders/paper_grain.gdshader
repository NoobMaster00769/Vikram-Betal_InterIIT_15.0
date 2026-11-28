shader_type canvas_item;
render_mode unshaded;
uniform sampler2D grain : repeat_enable, filter_linear;
uniform float opacity = 0.06;
void fragment() {
	float n = texture(grain, UV * vec2(3.75, 2.11)).r;
	COLOR = vec4(vec3(n), opacity);
}
