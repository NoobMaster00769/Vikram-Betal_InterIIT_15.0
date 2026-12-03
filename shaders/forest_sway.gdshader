shader_type canvas_item;
uniform float strength = 0.002;
uniform float motion_scale = 1.0;
uniform float phase = 0.0;
uniform float sway_time = 0.0;
uniform float impact_x = 0.0;
uniform float impact_bend = 0.0;
uniform float ritual_tint = 0.0;
varying float world_x;

void vertex() {
	world_x = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
}

void fragment() {
	// Bend upper branches gently while keeping the roots anchored.
	float height = pow(1.0 - UV.y, 2.2);
	float wind = sin(sway_time * 0.65 + world_x * 0.008 + phase);
	wind += 0.28 * sin(sway_time * 1.05 + world_x * 0.013 + phase);
	float distance_from_hit = world_x - impact_x;
	float away = clamp(distance_from_hit / 38.0, -1.0, 1.0);
	float pulse = -away * exp(-abs(distance_from_hit) / 270.0) * impact_bend;
	vec2 sample_uv = vec2(fract(UV.x + (wind * strength + pulse) * height * motion_scale), UV.y);
	vec4 texel = texture(TEXTURE, sample_uv);
	float luminance = dot(texel.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 ritual_red = vec3(1.31, 0.54, 0.57) * luminance;
	COLOR = vec4(mix(texel.rgb, ritual_red, ritual_tint * 0.92), texel.a);
}
