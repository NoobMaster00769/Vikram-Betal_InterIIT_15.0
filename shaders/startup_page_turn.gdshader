shader_type canvas_item;
render_mode unshaded;

uniform sampler2D front_texture : source_color, filter_linear;
uniform sampler2D back_texture : source_color, filter_linear;
uniform vec4 front_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 back_region = vec4(0.0, 0.0, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float front_width = 595.8;
uniform float back_width = 594.0;
uniform float page_height = 748.8;
uniform float leaf_fraction = 1.0;
uniform float lift = 80.0;
uniform vec4 paper_tint : source_color = vec4(0.79, 0.75, 0.7, 1.0);
uniform bool is_cover = false;
// +1 turns forward to the left; -1 opens from the back and turns to the right.
uniform float direction = 1.0;
varying float face_light;
varying float reverse_face;

void vertex() {
	float turn = smoothstep(0.0, 1.0, progress);
	float angle = turn * PI;
	float wave = sin(angle);
	float curl = is_cover ? 0.0 : wave * sin(UV.x * PI) * 0.32;
	float local_angle = angle + curl;
	reverse_face = step(PI * 0.5, angle);
	float width = mix(front_width, back_width, reverse_face);
	VERTEX.x = direction * UV.x * width * cos(local_angle);
	VERTEX.y = UV.y * page_height - wave * sin(UV.x * PI * 0.5) * lift;
	VERTEX.y += wave * UV.x * (UV.y - 0.5) * 52.0;
	face_light = 0.72 + 0.28 * abs(cos(local_angle));
}

void fragment() {
	vec2 front_uv = vec2(direction > 0.0 ? UV.x : 1.0 - UV.x, UV.y);
	vec2 back_uv = vec2(direction > 0.0 ? 1.0 - UV.x : UV.x, UV.y);
	front_uv.y *= leaf_fraction;
	back_uv.y *= leaf_fraction;
	vec4 front = texture(front_texture, front_region.xy + front_uv * front_region.zw);
	vec4 back = texture(back_texture, back_region.xy + back_uv * back_region.zw);
	vec4 ink = mix(front, back, reverse_face);
	vec4 tint = is_cover ? mix(vec4(1.0), paper_tint, reverse_face) : paper_tint;
	COLOR = ink * tint * COLOR;
	COLOR.rgb *= face_light;
}
