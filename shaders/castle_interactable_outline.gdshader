shader_type canvas_item;
render_mode unshaded;

uniform vec4 atlas_rect = vec4(0.0, 0.0, 32.0, 32.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.85, 0.43, 1.0);
varying vec2 frame_uv;
varying float aura_alpha;

void vertex() {
	aura_alpha = COLOR.a;
	vec2 local_uv = (UV / TEXTURE_PIXEL_SIZE - atlas_rect.xy) / atlas_rect.zw;
	// A fine one-pixel rim with a restrained glow just outside it.
	VERTEX += (local_uv * 2.0 - 1.0) * 2.0;
	frame_uv = (local_uv - 0.5) * (atlas_rect.zw + 4.0) + atlas_rect.zw * 0.5;
}

bool inside_frame(vec2 pixel) {
	return pixel.x >= 0.0 && pixel.y >= 0.0 && pixel.x < atlas_rect.z && pixel.y < atlas_rect.w;
}

void fragment() {
	float rim = 0.0;
	float halo = 0.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			vec2 pixel = frame_uv + vec2(float(x), float(y));
			float neighbor = inside_frame(pixel) ? texture(TEXTURE, (atlas_rect.xy + pixel) * TEXTURE_PIXEL_SIZE).a : 0.0;
			float distance_squared = float(x * x + y * y);
			if (distance_squared <= 1.0) {
				rim = max(rim, neighbor);
			}
			halo = max(halo, neighbor * exp(-distance_squared * 0.2));
		}
	}
	float center_alpha = inside_frame(frame_uv) ? texture(TEXTURE, (atlas_rect.xy + frame_uv) * TEXTURE_PIXEL_SIZE).a : 0.0;
	float outside = 1.0 - center_alpha;
	COLOR = vec4(glow_color.rgb, outside * max(rim * 0.70, halo * 0.24) * aura_alpha);
}
