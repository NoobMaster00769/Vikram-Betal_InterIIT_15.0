shader_type canvas_item;
render_mode unshaded;

uniform float elapsed = 0.0;
uniform float surface_y = 0.0;
uniform float depth = 24.0;
uniform bool muddy_water = false;
uniform vec4 ripples[8]; // world x, surface y, start time, strength
uniform float boat_x = -10000.0;
uniform float boat_strength = 0.0;
uniform float boat_direction = -1.0;
uniform float boat_impact = 0.0;
uniform float boat_idle = 0.0;
varying vec2 world_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1,0)), f.x), mix(hash(cell + vec2(0,1)), hash(cell + vec2(1,1)), f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = world_position;
	float wave = sin(p.x * 0.12 + elapsed * 1.6) * 0.65;
	wave += sin(p.x * 0.25 - elapsed * 1.1) * 0.35;
	for (int i = 0; i < 8; i++) {
		float age = elapsed - ripples[i].z;
		float distance_x = abs(p.x - ripples[i].x);
		float same_pool = 1.0 - step(4.0, abs(surface_y - ripples[i].y));
		float envelope = exp(-distance_x * 0.045 - max(age, 0.0) * 2.5);
		wave += sin(distance_x * 0.27 - age * 18.0) * envelope * ripples[i].w * same_pool * 3.0;
	}
	float hull_x = p.x - boat_x;
	float hull_edge = abs(abs(hull_x) - 22.0);
	float hull_envelope = exp(-hull_edge * 0.085);
	float behind = -hull_x * boat_direction - 22.0;
	float wake_envelope = smoothstep(0.0, 9.0, behind) * exp(-max(behind, 0.0) * 0.025);
	wave += sin(hull_edge * 0.3 - elapsed * 6.5) * hull_envelope * (boat_idle + boat_strength * 2.3 + boat_impact * 3.0);
	wave += sin(behind * 0.22 - elapsed * 7.0) * wake_envelope * boat_strength * 1.6;
	float below = p.y - surface_y - wave;
	float alpha = step(0.0, below);
	vec2 pixel = floor(p);
	vec2 flow_uv = pixel * vec2(0.07, 0.13) + vec2(elapsed * 0.12, elapsed * 0.06);
	float flow = noise(flow_uv) * 0.7 + noise(flow_uv * 2.1) * 0.3;
	float cracks = 1.0 - smoothstep(0.035, 0.095, abs(flow - 0.5));
	float crust = smoothstep(0.25, 0.7, flow);
	vec3 color = mix(vec3(0.23, 0.018, 0.007), vec3(0.84, 0.14, 0.012), crust);
	color = mix(color, vec3(1.35, 0.56, 0.06), cracks);
	float rim = 1.0 - smoothstep(0.5, 2.2, below);
	color = mix(color, vec3(1.5, 0.77, 0.16), rim * 0.85);
	color *= mix(1.0, 0.65, clamp(below / max(depth, 1.0), 0.0, 1.0));
	if (muddy_water) {
		float silt = noise(pixel * vec2(0.045, 0.18) + vec2(elapsed * 0.15, 0.0));
		color = mix(vec3(0.055, 0.12, 0.085), vec3(0.19, 0.27, 0.15), silt);
		float ripple = pow(max(0.0, sin(pixel.x * 0.19 + elapsed * 1.2 + noise(pixel * 0.06) * 5.0)), 18.0);
		color += vec3(0.09, 0.12, 0.075) * ripple * exp(-below * 0.07);
		color = mix(color, vec3(0.31, 0.40, 0.28), rim * 0.55);
		// Silt and broken foam follow the hull and spread behind the stern.
		float churn = hull_envelope * (boat_strength * 0.75 + boat_impact) + wake_envelope * boat_strength;
		float foam = smoothstep(0.42, 0.74, noise(pixel * vec2(0.32, 0.45) + vec2(-elapsed * boat_direction * 1.8, elapsed * 0.6)));
		float surface_band = exp(-max(below, 0.0) * 0.32);
		color = mix(color, vec3(0.49, 0.57, 0.33), clamp(churn * foam * surface_band, 0.0, 0.8));
	}
	COLOR = vec4(color, alpha);
}
