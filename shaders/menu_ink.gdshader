shader_type canvas_item;
render_mode unshaded;
uniform vec4 tint : source_color = vec4(0.04, 0.06, 0.07, 1.0);
uniform float edge_fade = 0.0;
varying vec4 vertex_color;
void vertex() {
	vertex_color = COLOR;
}
void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float ink = 1.0 - dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	float feather = max(edge_fade, 0.0001);
	vec2 edge = smoothstep(vec2(0.0), vec2(feather), UV) * smoothstep(vec2(0.0), vec2(feather), 1.0 - UV);
	COLOR = vec4(tint.rgb, smoothstep(0.15, 0.6, ink) * source.a * tint.a * edge.x * edge.y) * vertex_color;
}
