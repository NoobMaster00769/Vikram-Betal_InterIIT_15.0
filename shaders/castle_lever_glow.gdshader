shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 glow_color : source_color = vec4(1.0, 0.73, 0.35, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.22;

void fragment() {
	// A separate soft halo, independent of atlas UVs and adjacent sprite cells.
	float radius = length((UV - vec2(0.5)) * 2.0);
	float falloff = exp(-4.5 * radius * radius);
	falloff *= 1.0 - smoothstep(0.65, 1.0, radius);
	float breath = 0.88 + 0.12 * sin(TIME * 2.0);
	COLOR = vec4(glow_color.rgb, falloff * strength * breath);
}
