shader_type canvas_item;

// WebGL2 / gl_compatibility friendly HD-2D tilt-shift depth-of-field + atmospheric moonlight vignette
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float focus_center_y : hint_range(0.0, 1.0) = 0.54;
uniform float focus_band : hint_range(0.05, 0.5) = 0.24;
uniform float blur_strength : hint_range(0.0, 4.0) = 1.65;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.34;
uniform vec4 flash_color : source_color = vec4(1.0, 0.95, 0.85, 0.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	float dist_y = abs(uv.y - focus_center_y);
	float dof = smoothstep(focus_band, focus_band + 0.32, dist_y);
	vec2 px = SCREEN_PIXEL_SIZE * (blur_strength * dof * 2.2);

	vec4 col = texture(SCREEN_TEXTURE, uv) * 0.24;
	col += texture(SCREEN_TEXTURE, uv + vec2(px.x, 0.0)) * 0.11;
	col += texture(SCREEN_TEXTURE, uv - vec2(px.x, 0.0)) * 0.11;
	col += texture(SCREEN_TEXTURE, uv + vec2(0.0, px.y)) * 0.11;
	col += texture(SCREEN_TEXTURE, uv - vec2(0.0, px.y)) * 0.11;
	col += texture(SCREEN_TEXTURE, uv + vec2(px.x, px.y) * 0.85) * 0.08;
	col += texture(SCREEN_TEXTURE, uv + vec2(-px.x, px.y) * 0.85) * 0.08;
	col += texture(SCREEN_TEXTURE, uv + vec2(px.x, -px.y) * 0.85) * 0.08;
	col += texture(SCREEN_TEXTURE, uv + vec2(-px.x, -px.y) * 0.85) * 0.08;

	// Subtle cool-indigo shadow depth & warm highlight contrast
	float lum = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	vec3 shadow_tint = vec3(0.92, 0.96, 1.08);
	vec3 hi_tint = vec3(1.05, 1.01, 0.95);
	col.rgb *= mix(shadow_tint, hi_tint, smoothstep(0.22, 0.78, lum));

	// Soft cinematic vignette
	vec2 centered = (uv - vec2(0.5)) * vec2(1.15, 1.0);
	float vig = 1.0 - smoothstep(0.45, 0.92, length(centered)) * vignette_strength;
	col.rgb *= vig;

	// Impact / Break screen flash overlay
	col.rgb = mix(col.rgb, flash_color.rgb, clamp(flash_color.a, 0.0, 0.85));
	COLOR = vec4(col.rgb, 1.0);
}
