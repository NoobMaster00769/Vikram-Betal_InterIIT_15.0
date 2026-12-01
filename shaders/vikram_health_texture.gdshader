shader_type canvas_item;
render_mode unshaded;

uniform float health_ratio : hint_range(0.0, 1.0) = 1.0;
uniform float trail_ratio : hint_range(0.0, 1.0) = 1.0;
// UV bounds of the generated liquid channel; all frame/crest pixels stay intact.
uniform vec4 channel = vec4(0.2, 0.45, 0.94, 0.6);
uniform bool low_health = false;
varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

void fragment() {
	vec4 sprite = texture(TEXTURE, UV);
	if (UV.x >= channel.x && UV.x <= channel.z && UV.y >= channel.y && UV.y <= channel.w) {
		float along = (UV.x - channel.x) / (channel.z - channel.x);
		float luminance = dot(sprite.rgb, vec3(0.299, 0.587, 0.114));
		if (along > health_ratio) {
			if (along <= trail_ratio) {
				sprite.rgb = vec3(0.52, 0.38, 0.23) * (0.45 + luminance * 0.55);
			} else {
				sprite.rgb = vec3(0.055, 0.045, 0.045) + sprite.rgb * 0.07;
			}
		} else if (low_health) {
			sprite.rgb = mix(sprite.rgb, vec3(luminance * 0.85, luminance * 0.35, luminance * 0.26), 0.65);
		}
	}
	COLOR = sprite * canvas_tint;
}
