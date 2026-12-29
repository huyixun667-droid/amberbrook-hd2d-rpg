shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void fragment() {
	vec2 uv = UV;
	float t = TIME * 6.5;
	float sway = sin(uv.y * 9.0 - t) * 0.08 * (1.0 - uv.y);
	vec2 p = vec2((uv.x - 0.5 + sway) * 2.1, uv.y);
	float shape = 1.0 - smoothstep(0.12, 0.85, length(vec2(p.x, p.y * 1.15 - 0.15)));
	float flicker = 0.82 + 0.18 * sin(t * 2.3 + uv.x * 12.0);
	float core = 1.0 - smoothstep(0.05, 0.45, length(vec2(p.x * 1.2, p.y - 0.2)));
	vec3 outer_col = vec3(1.0, 0.38, 0.08);
	vec3 inner_col = vec3(1.0, 0.88, 0.45);
	vec3 col = mix(outer_col, inner_col, core) * (2.6 * flicker);
	float alpha = smoothstep(0.18, 0.45, shape * flicker);
	if (alpha < 0.05) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
