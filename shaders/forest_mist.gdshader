shader_type canvas_item;
uniform float wind_rate = 1.0;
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
	float drift = TIME * wind_rate;
	float cloud = noise(p + vec2(drift * 0.035, 0.0));
	cloud = cloud * 0.65 + noise(p * 2.0 - vec2(drift * 0.02, 0.0)) * 0.35;
	float x = UV.x * field_size.x;
	float sides = smoothstep(0.0, 48.0, x) * (1.0 - smoothstep(field_size.x - 48.0, field_size.x, x));
	float bank_height = 16.0 * smoothstep(280.0, 360.0, world_left + x);
	float band = exp(-pow((UV.y - 0.58 - bank_height / field_size.y) * 3.8, 2.0));
	float fog = smoothstep(0.25, 0.8, cloud) * sides * band;
	COLOR = vec4(0.52, 0.61, 0.59, fog * 0.23);
}
