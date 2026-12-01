shader_type canvas_item;
uniform float wind_offset = 0.0;
uniform float wind_direction = 1.0;
uniform float motion_time = 0.0;
uniform float guidance_strength = 1.0;
uniform vec2 field_size = vec2(500.0, 145.0);
uniform float world_left = 540.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), t.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), t.x), t.y);
}

void fragment() {
	// Keep wisp size consistent as the mist stretches across the whole forest.
	vec2 grid = field_size * 0.5;
	vec2 uv = floor(UV * grid) / grid;
	vec2 p = uv * field_size / vec2(100.0, 52.0);
	float drift = wind_offset / 100.0;
	float cloud = noise(p - vec2(drift * 0.32, 0.0));
	cloud = cloud * 0.65 + noise(p * 2.0 - vec2(drift * 0.5, 0.0)) * 0.35;
	float x = UV.x * field_size.x;
	float sides = smoothstep(0.0, 48.0, x) * (1.0 - smoothstep(field_size.x - 48.0, field_size.x, x));
	float bank_height = 16.0 * smoothstep(280.0, 360.0, world_left + x);
	float band = exp(-pow((UV.y - 0.58 - bank_height / field_size.y) * 3.8, 2.0));
	float fog = smoothstep(0.25, 0.8, cloud) * sides * band;
	// Sparse, tapered wisps travel with the breeze at walking height.
	vec2 world = uv * field_size;
	float row = floor(world.y / 24.0);
	float seed = hash(vec2(row, 7.0));
	float travel = world.x + world_left - wind_offset + seed * 180.0;
	float along = fract(travel / 180.0);
	float head = wind_direction >= 0.0 ? along : 1.0 - along;
	float taper = smoothstep(0.62, 0.91, head) * (1.0 - smoothstep(0.91, 0.96, head));
	float curl = sin(travel * 0.045 + row * 2.0) * 1.8;
	float line = 1.0 - smoothstep(0.45, 1.2, abs(mod(world.y, 24.0) - 12.0 - curl));
	float pulse = 0.55 + 0.45 * sin(motion_time * 0.8 + seed * 6.28);
	float wisps = line * taper * pulse * sides * guidance_strength;
	COLOR = vec4(mix(vec3(0.52, 0.61, 0.59), vec3(0.76, 0.82, 0.72), wisps), fog * 0.23 + wisps * 0.2);
}
