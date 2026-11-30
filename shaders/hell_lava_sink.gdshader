shader_type canvas_item;
render_mode unshaded;
uniform float surface_y = 0.0;
varying float world_y;
varying vec4 tint;
void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
	tint = COLOR;
}
void fragment() {
	vec4 pixel = texture(TEXTURE, UV) * tint;
	pixel.a *= 1.0 - smoothstep(surface_y - 0.5, surface_y + 0.5, world_y);
	COLOR = pixel;
}
