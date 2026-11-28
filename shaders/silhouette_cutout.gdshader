shader_type canvas_item;
render_mode unshaded;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float threshold_low = 0.15;
uniform float threshold_high = 0.6;
uniform float opacity = 1.0;
uniform float edge_fade = 0.0;
uniform vec2 clip_x = vec2(0.0, 1.0);
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float luminance = dot(tex.rgb, vec3(0.2126, 0.7152, 0.0722));
	float feather = max(edge_fade, 0.00001);
	vec2 mask = smoothstep(vec2(0.0), vec2(feather), UV) * smoothstep(vec2(0.0), vec2(feather), 1.0 - UV);
	float clip_mask = step(clip_x.x, UV.x) * (1.0 - step(clip_x.y, UV.x));
	COLOR = vec4(tint.rgb, smoothstep(threshold_low, threshold_high, 1.0 - luminance) * tex.a * opacity * tint.a * mask.x * mask.y * clip_mask) * COLOR;
}
