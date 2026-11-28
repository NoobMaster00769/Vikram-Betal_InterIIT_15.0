shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float scroll = 0.0;
uniform float opacity = 0.3;
uniform vec4 tint : source_color = vec4(0.788, 0.827, 0.839, 1.0);
void fragment() {
	float n = texture(TEXTURE, vec2(UV.x + scroll, UV.y)).r;
	float mask = pow(max(0.0, sin(UV.y * 3.14159265)), 2.0);
	COLOR = vec4(tint.rgb, smoothstep(0.38, 0.78, n) * mask * opacity);
}
