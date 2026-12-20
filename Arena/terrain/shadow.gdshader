shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform float opacity = 0.42;

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float distance_from_center = length(pow(p, vec2(1.65)));
	ALPHA = opacity * (1.0 - smoothstep(0.32, 1.0, distance_from_center));
	ALBEDO = COLOR.rgb;
}
