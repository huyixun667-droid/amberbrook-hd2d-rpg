shader_type canvas_item;

// HD-2D Tilt-Shift Miniature DOF + Highlight Bloom Lift + Warm/Cool Color Grading + Vignette
// Designed to work identically on Desktop (Forward+) and WebGL2 (GL Compatibility).

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

// Tilt-Shift Miniature Focus Band
uniform float focus_center : hint_range(0.15, 0.85) = 0.52;
uniform float focus_width : hint_range(0.05, 0.45) = 0.19;
uniform float focus_falloff : hint_range(0.05, 0.45) = 0.24;
uniform float blur_strength : hint_range(0.0, 6.0) = 2.6;

// Subtle Screen-Space Bloom Lift (ensures radiant bioluminescence on WebGL2 too!)
uniform float bloom_threshold : hint_range(0.4, 1.5) = 0.72;
uniform float bloom_intensity : hint_range(0.0, 1.2) = 0.32;
uniform float bloom_radius : hint_range(1.0, 8.0) = 3.5;

// Warm/Cool Split Toning & Color Grading
uniform vec4 shadow_tint : source_color = vec4(0.84, 0.94, 1.08, 1.0);
uniform vec4 highlight_tint : source_color = vec4(1.06, 1.01, 0.92, 1.0);
uniform float saturation : hint_range(0.6, 1.6) = 1.14;
uniform float contrast : hint_range(0.7, 1.4) = 1.05;
uniform float exposure : hint_range(0.6, 1.6) = 1.04;

// Cinematic Vignette
uniform vec4 vignette_color : source_color = vec4(0.04, 0.07, 0.11, 1.0);
uniform float vignette_intensity : hint_range(0.0, 1.0) = 0.36;
uniform float vignette_softness : hint_range(0.15, 0.95) = 0.55;

vec3 sample_screen(vec2 uv) {
	return texture(screen_texture, clamp(uv, vec2(0.001), vec2(0.999))).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	// Tilt-shift depth blur factor (crisp midground band, softly blurred top & bottom)
	float dist_focus = max(0.0, abs(uv.y - focus_center) - focus_width);
	float blur_mask = smoothstep(0.0, focus_falloff, dist_focus);
	// Slightly stronger upper-distance miniature bokeh, softer near-foreground
	float top_bias = mix(0.82, 1.15, step(uv.y, focus_center));
	float rad = blur_mask * blur_strength * top_bias;

	vec3 col = sample_screen(uv);
	if (rad > 0.08) {
		// 12-tap smooth bokeh disk kernel
		vec3 acc = col * 0.16;
		float w_sum = 0.16;
		vec2 offs[12] = vec2[](
			vec2( 1.00,  0.00), vec2(-1.00,  0.00),
			vec2( 0.00,  1.00), vec2( 0.00, -1.00),
			vec2( 0.71,  0.71), vec2(-0.71,  0.71),
			vec2( 0.71, -0.71), vec2(-0.71, -0.71),
			vec2( 1.45,  0.55), vec2(-1.45,  0.55),
			vec2( 0.55, -1.45), vec2(-0.55, -1.45)
		);
		for (int i = 0; i < 12; i++) {
			float w = (i < 8) ? 0.08 : 0.05;
			acc += sample_screen(uv + offs[i] * px * rad) * w;
			w_sum += w;
		}
		col = acc / w_sum;
	}

	// Soft luminous bloom lift around bright emissive flowers, runes & warm lanterns
	if (bloom_intensity > 0.001) {
		vec3 bloom_acc = vec3(0.0);
		vec2 b_offs[8] = vec2[](
			vec2( 1.0,  0.0), vec2(-1.0,  0.0),
			vec2( 0.0,  1.0), vec2( 0.0, -1.0),
			vec2( 0.75, 0.75), vec2(-0.75, 0.75),
			vec2( 0.75,-0.75), vec2(-0.75,-0.75)
		);
		for (int i = 0; i < 8; i++) {
			vec3 s1 = sample_screen(uv + b_offs[i] * px * bloom_radius);
			vec3 s2 = sample_screen(uv + b_offs[i] * px * (bloom_radius * 2.1));
			vec3 b1 = max(s1 - vec3(bloom_threshold), vec3(0.0));
			vec3 b2 = max(s2 - vec3(bloom_threshold), vec3(0.0));
			bloom_acc += b1 * 0.65 + b2 * 0.35;
		}
		col += (bloom_acc / 8.0) * bloom_intensity;
	}

	// Exposure & Warm/Cool split-tone grading (preserves deep HD-2D twilight shadows!)
	col *= exposure;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	vec3 split_tint = mix(shadow_tint.rgb, highlight_tint.rgb, smoothstep(0.15, 0.80, luma));
	col *= split_tint;

	// Saturation & Contrast
	float luma2 = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma2), col, saturation);
	col = (col - vec3(0.5)) * contrast + vec3(0.5);
	col = max(col, vec3(0.0));

	// Cinematic Vignette
	vec2 v_uv = uv - vec2(0.5);
	v_uv.x *= 1.18;
	float v_dist = length(v_uv);
	float vig = smoothstep(0.42, 0.42 + vignette_softness, v_dist);
	col = mix(col, vignette_color.rgb, clamp(vig * vignette_intensity, 0.0, 0.85));

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), 1.0);
}
