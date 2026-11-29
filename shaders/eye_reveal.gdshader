shader_type canvas_item;
render_mode unshaded;
uniform vec2 center = vec2(0.31, 0.28);
uniform float radius = 0.0;
uniform float softness = 0.065;
uniform vec4 edge_color : source_color = vec4(0.247, 0.816, 0.788, 1.0);
void fragment() {
	float distance_from_eye = length((UV-center)*vec2(1.7777778,1.0));
	float mask = smoothstep(radius-softness,radius+softness,distance_from_eye);
	float edge = 1.0-smoothstep(0.0,softness,abs(distance_from_eye-radius));
	COLOR = vec4(edge_color.rgb*edge*.65,mask);
}
