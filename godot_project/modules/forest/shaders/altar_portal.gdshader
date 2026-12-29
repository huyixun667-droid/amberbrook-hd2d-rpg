shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Ethereal swirling ancient forest spirit gate portal veil
uniform vec4 core_color : source_color = vec4(0.32, 0.94, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.95, 0.78, 0.36, 1.0);
uniform float intensity : hint_range(0.2, 4.0) = 1.65;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.55)) * vec2(2.0, 1.85);
	float r = length(p);
	float ang = atan(p.y, p.x);

	float swirl = vnoise(vec2(ang * 2.5 + TIME * 0.55, r * 4.5 - TIME * 1.1));
	float swirl2 = vnoise(vec2(ang * 4.0 - TIME * 0.8, r * 7.0 - TIME * 1.6));
	float ring = exp(-abs(r - 0.62) * 5.2);
	float center_mist = smoothstep(1.05, 0.12, r);
	float arch_cut = smoothstep(0.0, 0.16, UV.y) * smoothstep(0.0, 0.18, 1.0 - UV.y) * smoothstep(0.0, 0.15, UV.x) * smoothstep(0.0, 0.15, 1.0 - UV.x);

	float pattern = (swirl * 0.6 + swirl2 * 0.4) * center_mist + ring * 0.65;
	vec3 col = mix(core_color.rgb, rim_color.rgb, clamp(ring * 0.85 + swirl2 * 0.25, 0.0, 1.0));
	float alpha = clamp(pattern * arch_cut * 0.72, 0.0, 0.92);

	ALBEDO = col * intensity;
	ALPHA = alpha;
}
