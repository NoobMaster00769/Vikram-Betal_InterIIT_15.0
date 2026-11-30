shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 ember_color : source_color = vec4(0.78, 0.055, 0.012, 1.0);
uniform vec4 core_color : source_color = vec4(1.2, 0.38, 0.085, 1.0);
uniform float opacity = 0.9;
varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float brightness = max(pixel.r, max(pixel.g, pixel.b));
	// The supplied animation cells include dark pieces of mountains.
	// Keep only their bright electrical strands and glowing orb pixels.
	float effect = smoothstep(0.25, 0.48, brightness);
	vec3 warm = mix(ember_color.rgb, core_color.rgb, smoothstep(0.45, 0.9, brightness));
	float bounds = step(0.0, world_position.x) * step(world_position.x, 736.0);
	bounds *= step(-192.0, world_position.y) * (1.0 - smoothstep(128.0, 160.0, world_position.y));
	COLOR = vec4(warm, pixel.a * effect * opacity * bounds);
}
