shader_type canvas_item;
render_mode unshaded;

uniform float strength : hint_range(0.0, 1.0) = 0.46;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r2 = dot(p, p);
	COLOR = vec4(0.04, 0.025, 0.03, strength * smoothstep(0.42, 1.95, r2));
}
