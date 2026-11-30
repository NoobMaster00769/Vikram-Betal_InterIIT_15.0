shader_type canvas_item;
render_mode unshaded;
uniform vec2 pool_size = vec2(196.0, 43.0);
uniform vec4 deep_color : source_color = vec4(0.282, 0.204, 0.063, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.48, 0.353, 0.15, 1.0);
uniform vec4 foam_color : source_color = vec4(0.78, 0.61, 0.29, 1.0);
uniform float disturbance_x = -1000.0;
uniform float disturbance_age = 8.0;
uniform float motion = 1.0;
void fragment() {
 vec2 p = floor(UV * pool_size);
 float t = TIME * motion;
 float surface = 1.5 + sin(p.x * 0.085 + t * 1.6) * 0.9 + sin(p.x * 0.19 - t) * 0.5;
 float distance_from_ripple = abs(p.x - disturbance_x);
 float ring = exp(-abs(distance_from_ripple - disturbance_age * 42.0) * 0.15) * exp(-disturbance_age * 1.5);
 surface += sin(distance_from_ripple * 0.4 - disturbance_age * 12.0) * ring * 3.5;
 float depth = clamp((p.y - surface) / pool_size.y, 0.0, 1.0);
 vec4 water = mix(shallow_color, deep_color, depth);
 float streak = step(0.86, sin(p.x * 0.13 + sin(p.y * 1.7) * 2.0 + t * 1.2)) * step(0.5, sin(p.y * 1.6 - t));
 water.rgb += streak * 0.045 * (1.0 - depth);
 if (p.y < surface) { water.a = 0.0; }
 else if (p.y < surface + 1.2) { water = foam_color; }
 water.rgb += ring * (1.0 - smoothstep(0.0, 9.0, p.y)) * 0.19;
 COLOR = water;
}
