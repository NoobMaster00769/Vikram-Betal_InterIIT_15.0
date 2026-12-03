shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/failure_ink.gdshaderinc"

uniform sampler2D death_source : source_color, filter_linear, repeat_disable;
uniform vec4 death_region;
uniform vec2 subject_uv = vec2(0.5, 0.61);
uniform float reveal = 1.0;
uniform float focus = 1.0;

void fragment() {
	if (band_mark(UV) > reveal * bands) {
		discard;
	}
	vec2 source_uv = death_region.xy + UV * death_region.zw;
	float alpha = focused_ink(death_source, source_uv, 1.45 * death_region.zw / PRINT_GRID,
		UV, subject_uv, death_region.zw, focus);
	COLOR = vec4(ink_color.rgb, alpha * COLOR.a);
}
