shader_type canvas_item;
render_mode unshaded, blend_add;
uniform float surface_uv = 0.4;
uniform vec4 glow_color : source_color = vec4(1.0, 0.2, 0.025, 1.0);
uniform float glow_strength = 0.2;
void fragment() {
	float horizontal = smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));
	float halo = exp(-abs(UV.y - surface_uv) * 5.5) * horizontal;
	COLOR = vec4(glow_color.rgb, halo * glow_strength);
}
