shader_type canvas_item;
render_mode unshaded;

uniform vec4 dark_color : source_color = vec4(0.12, 0.025, 0.05, 1.0);
uniform vec4 light_color : source_color = vec4(0.38, 0.10, 0.14, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float value = clamp(dot(pixel.rgb, vec3(0.2126, 0.7152, 0.0722)) * 4.0, 0.0, 1.0);
	vec3 red_palette = mix(dark_color.rgb, light_color.rgb, value);
	// Keep distant scenery inside the upper opening; the lower dungeon
	// uses its own quiet red backdrop behind the existing masonry.
	float inside = step(0.0, world_position.x) * step(world_position.x, 736.0);
	inside *= step(-192.0, world_position.y) * (1.0 - smoothstep(128.0, 160.0, world_position.y));
	COLOR = vec4(red_palette, pixel.a * opacity * inside);
}
