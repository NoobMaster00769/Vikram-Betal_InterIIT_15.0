shader_type canvas_item;
render_mode unshaded;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	float depth = smoothstep(150.0, 608.0, world_y);
	vec3 upper = vec3(0.24, 0.045, 0.075);
	vec3 lower = vec3(0.085, 0.018, 0.035);
	COLOR = vec4(mix(upper, lower, depth), 1.0);
}
