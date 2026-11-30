shader_type canvas_item;
render_mode unshaded;
uniform vec4 outline_color : source_color = vec4(0.94,0.70,0.31,0.9);
void fragment() {
 vec4 own = COLOR;
 if (own.a < 0.05) {
  vec2 step_uv = TEXTURE_PIXEL_SIZE;
  float edge = 0.0;
  edge = max(edge,texture(TEXTURE,UV+vec2(step_uv.x,0.0)).a);
  edge = max(edge,texture(TEXTURE,UV-vec2(step_uv.x,0.0)).a);
  edge = max(edge,texture(TEXTURE,UV+vec2(0.0,step_uv.y)).a);
  edge = max(edge,texture(TEXTURE,UV-vec2(0.0,step_uv.y)).a);
  edge = max(edge,texture(TEXTURE,UV+step_uv).a);
  edge = max(edge,texture(TEXTURE,UV-step_uv).a);
  COLOR = vec4(outline_color.rgb,edge*outline_color.a);
 } else {
  COLOR = vec4(min(own.rgb*1.35,vec3(1.0)),own.a);
 }
}
