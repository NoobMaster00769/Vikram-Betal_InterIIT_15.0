shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
void fragment() {
 vec4 scene = texture(screen_texture, SCREEN_UV);
 vec2 p = SCREEN_UV * 2.0 - 1.0;
 float vignette = smoothstep(0.35,1.5,length(p));
 vec3 toned = scene.rgb * vec3(1.03,1.01,1.045);
 toned = mix(toned,toned*vec3(0.72,0.76,0.88),vignette*0.42);
 COLOR = vec4(toned,1.0);
}
