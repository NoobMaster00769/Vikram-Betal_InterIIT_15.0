shader_type canvas_item;
render_mode unshaded;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float threshold_low = 0.15;
uniform float threshold_high = 0.6;
uniform float opacity = 1.0;
uniform float edge_fade = 0.0;
uniform vec2 clip_x = vec2(0.0, 1.0);
uniform float dissolve_progress = 0.0;
uniform sampler2D dissolve_noise : repeat_enable;
uniform vec4 dissolve_edge_color : source_color = vec4(0.769, 0.169, 0.169, 1.0);
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float luminance = dot(tex.rgb, vec3(0.2126, 0.7152, 0.0722));
	float feather = max(edge_fade, 0.00001);
	vec2 mask = smoothstep(vec2(0.0), vec2(feather), UV) * smoothstep(vec2(0.0), vec2(feather), 1.0 - UV);
	float clip_mask = step(clip_x.x, UV.x) * (1.0 - step(clip_x.y, UV.x));
	COLOR = vec4(tint.rgb, smoothstep(threshold_low, threshold_high, 1.0 - luminance) * tex.a * opacity * tint.a * mask.x * mask.y * clip_mask) * COLOR;
	if (dissolve_progress > 0.0) {
		float n = texture(dissolve_noise, UV * 3.0).r;
		float keep = step(dissolve_progress, n) * (1.0 - step(0.999, dissolve_progress));
		float edge = (1.0 - smoothstep(dissolve_progress, dissolve_progress + 0.045, n)) * keep;
		COLOR.rgb = mix(COLOR.rgb, dissolve_edge_color.rgb * 1.6, edge);
		COLOR.a *= keep;
	}
}
