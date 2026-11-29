shader_type canvas_item;
render_mode unshaded;
uniform vec4 frame_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform float elapsed = 0.0;
uniform float world_left = 0.0;
uniform float world_width = 64.0;
varying vec4 sprite_modulate;

void vertex() {
	sprite_modulate = COLOR;
}

void fragment() {
	vec2 local = (UV - frame_uv.xy) / frame_uv.zw;
	float world_x = world_left + local.x * world_width;
	float wave = sin(world_x * 0.075 + elapsed * 1.9) * 0.009;
	wave += sin(world_x * 0.13 - elapsed * 1.25) * 0.004;
	local.y += wave * (1.0 - smoothstep(0.35, 0.95, local.y));
	// Clamp inside this animation cell so neighbouring frames never bleed in.
	vec2 padding = TEXTURE_PIXEL_SIZE / frame_uv.zw * 0.5;
	local = clamp(local, padding, vec2(1.0) - padding);
	COLOR = texture(TEXTURE, frame_uv.xy + local * frame_uv.zw) * sprite_modulate;
}
