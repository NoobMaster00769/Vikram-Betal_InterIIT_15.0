shader_type canvas_item;
render_mode unshaded;
uniform vec4 mist_color : source_color = vec4(0.16, 0.38, 0.37, 1.0);
uniform float opacity = 0.2;
uniform float elapsed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * vec2(7.0, 2.5) + vec2(elapsed * 0.08, -elapsed * 0.025);
	float clouds = noise(p) * 0.65 + noise(p * 2.2 + 17.0) * 0.35;
	float edge = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.6, 1.0, UV.y));
	edge *= smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));
	COLOR = vec4(mist_color.rgb, clouds * edge * opacity);
}
