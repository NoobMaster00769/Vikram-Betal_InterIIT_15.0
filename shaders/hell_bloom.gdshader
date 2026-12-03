shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float glow_strength : hint_range(0.0, 1.5) = 1.0;

vec3 emission(vec3 c) {
	// Warm foliage and orange lava emit; gray masonry stays crisp.
	float warm = smoothstep(0.02, 0.22, c.g - c.b) * smoothstep(0.0, 0.2, c.r - c.g * 0.7);
	float bright = smoothstep(0.42, 0.85, max(c.r, max(c.g, c.b)));
	float runes = smoothstep(0.08, 0.35, max(c.r, c.b) - c.g);
	// Pale cloth and skin are not light sources. In particular, Nachiketa's
	// cream outfit must not leave a luminous halo around every running pose.
	float peak = max(c.r, max(c.g, c.b));
	float saturation = (peak - min(c.r, min(c.g, c.b))) / max(peak, 0.001);
	float emissive_color = smoothstep(0.5, 0.7, saturation);
	return c * max(warm, runes) * bright * emissive_color;
}

void fragment() {
	vec3 original = texture(screen_texture, SCREEN_UV).rgb;
	vec3 glow = vec3(0.0);
	for (int ring = 0; ring < 3; ring++) {
		float radius = 2.0 + float(ring) * 4.5;
		vec2 offset = SCREEN_PIXEL_SIZE * radius;
		float weight = (3.0 - float(ring)) / 24.0;
		glow += emission(texture(screen_texture, SCREEN_UV + vec2(offset.x, 0.0)).rgb) * weight;
		glow += emission(texture(screen_texture, SCREEN_UV - vec2(offset.x, 0.0)).rgb) * weight;
		glow += emission(texture(screen_texture, SCREEN_UV + vec2(0.0, offset.y)).rgb) * weight;
		glow += emission(texture(screen_texture, SCREEN_UV - vec2(0.0, offset.y)).rgb) * weight;
	}
	vec3 color = original + glow * glow_strength + emission(original) * 0.08;
	// Soft corner falloff keeps attention on the playable centre.
	vec2 edge = SCREEN_UV * 2.0 - 1.0;
	color *= 1.0 - smoothstep(0.5, 1.6, dot(edge, edge)) * 0.13;
	COLOR = vec4(color, 1.0);
}
