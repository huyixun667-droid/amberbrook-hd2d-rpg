shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// HD-2D Advanced Water Shader — Compatible with Godot 4 Forward+ & GL Compatibility (WebGL2)
// Features: Dual-layer scrolling ripples, Fresnel reflection, simulated lantern/flora glints,
// animated shoreline foam transition, and optional pixel-art shimmer stylization.

uniform vec4 deep_color : source_color = vec4(0.03, 0.12, 0.18, 0.92);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.34, 0.42, 0.84);
uniform vec4 reflection_tint : source_color = vec4(0.32, 0.78, 0.92, 1.0);
uniform vec4 warm_glint_color : source_color = vec4(1.0, 0.72, 0.34, 1.0);
uniform vec4 bio_glint_color : source_color = vec4(0.28, 0.96, 1.0, 1.0);
uniform vec4 foam_color : source_color = vec4(0.76, 0.95, 0.98, 0.95);

uniform float ripple_scale_a : hint_range(1.0, 40.0) = 10.0;
uniform float ripple_scale_b : hint_range(1.0, 40.0) = 17.0;
uniform vec2 flow_speed_a = vec2(0.08, 0.24);
uniform vec2 flow_speed_b = vec2(-0.06, 0.16);
uniform float normal_strength : hint_range(0.0, 2.0) = 0.65;
uniform float fresnel_power : hint_range(1.0, 8.0) = 3.2;
uniform float roughness_value : hint_range(0.02, 0.6) = 0.09;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.28;

uniform float shore_foam_width : hint_range(0.0, 0.45) = 0.14;
uniform float shore_foam_intensity : hint_range(0.0, 2.0) = 0.95;
uniform float glint_intensity : hint_range(0.0, 3.0) = 1.25;
uniform float wave_height : hint_range(0.0, 0.15) = 0.025;
uniform float pixel_steps : hint_range(0.0, 256.0) = 96.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = p * 2.07 + vec2(13.7, 9.2);
		amp *= 0.48;
	}
	return v;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float w1 = sin(wp.x * 2.4 + TIME * 1.9) * cos(wp.z * 1.8 - TIME * 1.4);
	float w2 = sin((wp.x - wp.z) * 3.6 + TIME * 2.5);
	VERTEX.y += (w1 * 0.65 + w2 * 0.35) * wave_height;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	// Subtle HD-2D pixel stylization on ripple sampling
	vec2 w_xz = world_pos.xz;
	if (pixel_steps > 1.0) {
		w_xz = floor(w_xz * (pixel_steps * 0.18)) / (pixel_steps * 0.18);
	}

	// Dual-layer scrolling ripple height fields
	vec2 p_a = w_xz * (ripple_scale_a * 0.16) + flow_speed_a * TIME;
	vec2 p_b = w_xz * (ripple_scale_b * 0.14) + flow_speed_b * TIME;

	float h_c = fbm(p_a) * 0.58 + fbm(p_b) * 0.42;
	float eps = 0.09;
	float h_x = fbm(p_a + vec2(eps, 0.0)) * 0.58 + fbm(p_b + vec2(eps, 0.0)) * 0.42;
	float h_y = fbm(p_a + vec2(0.0, eps)) * 0.58 + fbm(p_b + vec2(0.0, eps)) * 0.42;

	vec2 grad = vec2(h_c - h_x, h_c - h_y) * (normal_strength * 5.2);
	vec3 ripple_n = normalize(vec3(grad.x, grad.y, 1.0));
	NORMAL_MAP = ripple_n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = normal_strength;

	// Fresnel edge highlight & reflected canopy/sky gradient
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, fresnel_power);

	// Distance from stream banks (UV.y = 0 and UV.y = 1 are banks when stream flows along X)
	float bank_dist = min(uv.y, 1.0 - uv.y);
	float shallow_mask = 1.0 - smoothstep(0.0, shore_foam_width * 2.4, bank_dist);

	vec3 base_water = mix(deep_color.rgb, shallow_color.rgb, clamp(shallow_mask * 0.8 + h_c * 0.28, 0.0, 1.0));

	// Caustic shimmer beneath clear shallow water
	float caustic = pow(clamp(1.0 - abs(h_c - 0.52) * 3.8, 0.0, 1.0), 2.5);
	base_water += bio_glint_color.rgb * caustic * (0.14 + shallow_mask * 0.22);

	// Simulated reflections of overhanging bioluminescent flora & warm bridge lanterns
	// Gives luminous water reflections even in WebGL2 without SSR!
	float dist_bridge_l = abs(world_pos.x + 2.4);
	float dist_bridge_r = abs(world_pos.x - 2.4);
	float warm_band = exp(-dist_bridge_l * dist_bridge_l * 0.22) + exp(-dist_bridge_r * dist_bridge_r * 0.22);
	float ripple_sparkle = smoothstep(0.50, 0.82, h_c + grad.x * 0.30);
	float fine_glint = pow(smoothstep(0.58, 0.88, fbm(p_b * 1.9 - vec2(0.0, TIME * 0.55))), 1.8);

	vec3 refl_col = mix(reflection_tint.rgb, warm_glint_color.rgb, clamp(warm_band * 0.65, 0.0, 0.78));
	vec3 water_col = mix(base_water, refl_col, clamp(fresnel * 0.78 + 0.16, 0.0, 0.88));

	// Shoreline animated foam strip
	float foam_noise = fbm(w_xz * 1.45 + vec2(TIME * 0.18, -TIME * 0.12));
	float shore_edge = 1.0 - smoothstep(0.015, shore_foam_width, bank_dist + (foam_noise - 0.5) * 0.085);
	float foam_line = smoothstep(0.32, 0.72, shore_edge * (0.7 + foam_noise * 0.65));
	water_col = mix(water_col, foam_color.rgb, clamp(foam_line * shore_foam_intensity, 0.0, 0.92));

	// Emissive reflections (warm lantern streaks near bridge + cyan bioluminescent reflection along banks)
	vec3 emissive_refl = vec3(0.0);
	emissive_refl += warm_glint_color.rgb * warm_band * (0.22 + ripple_sparkle * 0.85 + fine_glint * 0.95) * glint_intensity;
	emissive_refl += bio_glint_color.rgb * (0.14 + shallow_mask * 0.52) * (0.35 + ripple_sparkle * 0.75 + fine_glint * 0.45) * glint_intensity * 0.68;
	emissive_refl += foam_color.rgb * foam_line * 0.12;
	emissive_refl += reflection_tint.rgb * fresnel * 0.20;

	ALBEDO = water_col;
	ROUGHNESS = mix(roughness_value, 0.48, foam_line);
	METALLIC = mix(metallic_value, 0.0, foam_line);
	SPECULAR = 0.85;
	EMISSION = emissive_refl;
	ALPHA = clamp(mix(deep_color.a, 0.97, max(fresnel * 0.5, foam_line)), 0.72, 0.98);
}
