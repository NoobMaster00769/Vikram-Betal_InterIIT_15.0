shader_type canvas_item;
render_mode unshaded;
uniform vec2 center = vec2(0.3, 0.4);
uniform float radius = 0.0;
uniform float softness = 0.075;
uniform vec4 edge_color : source_color = vec4(1.0, 0.416, 0.169, 1.0);
void fragment() {
	float d = length((UV - center) * vec2(1.7777778, 1.0));
	float mask = smoothstep(radius - softness, radius + softness, d);
	float edge = 1.0 - smoothstep(0.0, softness, abs(d - radius));
	COLOR = vec4(edge_color.rgb * edge * 0.6, mask);
}
