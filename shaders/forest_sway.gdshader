shader_type canvas_item;
uniform float strength = 0.002;
uniform float motion_scale = 1.0;
uniform float phase = 0.0;
varying float world_x;

void vertex() {
	world_x = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
}

void fragment() {
	// Bend upper branches gently while keeping the roots anchored.
	float height = pow(1.0 - UV.y, 2.2);
	float wind = sin(TIME * 0.65 + world_x * 0.008 + phase);
	wind += 0.28 * sin(TIME * 1.05 + world_x * 0.013 + phase);
	vec2 sample_uv = vec2(fract(UV.x + wind * strength * height * motion_scale), UV.y);
	COLOR = texture(TEXTURE, sample_uv);
}
