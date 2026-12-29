shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// HD-2D Layered Drifting Mist Shader — Compatible with Forward+ & GL Compatibility (WebGL2)
// Soft FBM cloud ribbons with radial/edge feathering & view-angle fade so there are zero hard cuts.

uniform vec4 mist_color : source_color = vec4(0.32, 0.66, 0.74, 1.0);
uniform vec4 mist_highlight : source_color = vec4(0.68, 0.94, 0.96, 1.0);
uniform float density : hint_range(0.0, 1.0) = 0.28;
uniform float noise_scale : hint_range(0.5, 10.0) = 2.6;
uniform vec2 drift_velocity_a = vec2(0.032, 0.014);
uniform vec2 drift_velocity_b = vec2(-0.021, 0.025);
uniform float edge_softness : hint_range(0.05, 0.5) = 0.32;
uniform float view_fade_power : hint_range(0.1, 3.0) = 0.85;
uniform float glow_boost : hint_range(0.5, 2.5) = 1.15;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(7.1, 11.4);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// Dual counter-drifting FBM wisps
	vec2 uv_a = UV * noise_scale + drift_velocity_a * TIME;
	vec2 uv_b = UV * (noise_scale * 1.45) + drift_velocity_b * TIME;
	float n1 = fbm(uv_a);
	float n2 = fbm(uv_b + vec2(n1 * 0.45, -n1 * 0.35));
	float wisp = smoothstep(0.26, 0.82, n1 * 0.55 + n2 * 0.45);

	// Smooth elliptical + border feathering (prevents rectangular quad edges!)
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float radial = 1.0 - smoothstep(1.0 - edge_softness * 1.6, 1.0, length(centered));
	float box_x = smoothstep(0.0, edge_softness, UV.x) * smoothstep(0.0, edge_softness, 1.0 - UV.x);
	float box_y = smoothstep(0.0, edge_softness, UV.y) * smoothstep(0.0, edge_softness, 1.0 - UV.y);
	float shape_mask = radial * box_x * box_y;

	// Grazing-angle fade to avoid harsh plane-slice look while keeping low-angle mist visible
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float angle_fade = pow(smoothstep(0.02, 0.24, ndotv), view_fade_power);

	float alpha = clamp(wisp * shape_mask * angle_fade * density, 0.0, 0.72);
	vec3 col = mix(mist_color.rgb, mist_highlight.rgb, smoothstep(0.35, 0.85, n2)) * glow_boost;

	ALBEDO = col;
	ALPHA = alpha;
}
