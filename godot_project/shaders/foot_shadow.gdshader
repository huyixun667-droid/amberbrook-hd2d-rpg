shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

uniform float opacity : hint_range(0.0, 1.0) = 0.62;

void fragment() {
	float dist = distance(UV, vec2(0.5, 0.5));
	ALBEDO = vec3(0.02, 0.012, 0.01);
	ALPHA = opacity * (1.0 - smoothstep(0.16, 0.48, dist));
}
