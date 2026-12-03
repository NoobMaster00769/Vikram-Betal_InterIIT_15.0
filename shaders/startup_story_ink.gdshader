shader_type canvas_item;
render_mode unshaded;

uniform vec4 ink_color : source_color = vec4(0.22, 0.17, 0.19, 1.0);
uniform float density = 0.82;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float darkness = 1.0 - dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec2 pixel = UV * vec2(700.0, 394.0);
	float hatch = smoothstep(0.13, 0.38, abs(fract((pixel.x + pixel.y * 1.2) / 4.7) - 0.5));
	float fine = fract(sin(dot(floor(pixel), vec2(127.1, 311.7))) * 43758.5453);
	float print = smoothstep(0.14, 0.65, darkness) * mix(0.56, 1.0, hatch) * (0.88 + 0.12 * fine);
	vec2 feather = smoothstep(vec2(0.0), vec2(0.025), UV) * smoothstep(vec2(0.0), vec2(0.025), 1.0 - UV);
	COLOR = vec4(ink_color.rgb, print * source.a * ink_color.a * density * feather.x * feather.y) * vertex_tint;
}
