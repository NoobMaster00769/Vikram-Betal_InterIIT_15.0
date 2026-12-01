shader_type canvas_item;
uniform float flash = 0.0;
uniform bool hide_spearhead = false;
void fragment() {
 // Fragment COLOR already includes the sprite texture and its modulation.
 vec4 tex = COLOR;
 if (hide_spearhead) {
  vec3 original = texture(TEXTURE, UV).rgb;
  bool metal = distance(original, vec3(85.0, 91.0, 96.0) / 255.0) < 0.002
   || distance(original, vec3(190.0, 192.0, 187.0) / 255.0) < 0.002
   || distance(original, vec3(225.0, 221.0, 208.0) / 255.0) < 0.002;
  if (metal) {
   tex.a = 0.0;
  }
 }
 tex.rgb = mix(tex.rgb, vec3(1.0, 0.88, 0.65), flash);
 COLOR = tex;
}
