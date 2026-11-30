shader_type canvas_item;
uniform float flash = 0.0;
void fragment() {
 // Fragment COLOR already includes the sprite texture and its modulation.
 vec4 tex = COLOR;
 tex.rgb = mix(tex.rgb, vec3(1.0, 0.88, 0.65), flash);
 COLOR = tex;
}
