shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D water_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.02, 0.14, 0.24);
uniform vec3 shallow_color : source_color = vec3(0.06, 0.29, 0.38);
uniform vec3 sky_reflect_color : source_color = vec3(0.45, 0.38, 0.42);
uniform vec3 warm_light_color : source_color = vec3(1.0, 0.76, 0.32);
uniform vec3 foam_color : source_color = vec3(0.76, 0.88, 0.90);
uniform float flow_speed : hint_range(0.0, 3.0) = 0.85;
uniform float pixel_grid : hint_range(12.0, 64.0) = 28.0;

// World XZ positions of warm lamps / windows reflected on the canal & basin
uniform vec2 reflect_lamp_1 = vec2(-3.3, 0.1);
uniform vec2 reflect_lamp_2 = vec2(-0.1, 0.1);
uniform vec2 reflect_lamp_3 = vec2(-3.3, 2.7);
uniform vec2 reflect_lamp_4 = vec2(-0.1, 2.7);
uniform vec2 reflect_lamp_5 = vec2(1.4, -3.5);
uniform vec2 reflect_lamp_6 = vec2(-5.4, 4.4);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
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

float lantern_column(vec2 wp, vec2 lamp_xz, float wave, float width_x, float len_z) {
	vec2 d = wp - lamp_xz;
	// Reflections stretch south (+Z) toward the camera and shimmer horizontally with waves
	float z_stretch = max(0.0, d.y + 0.45);
	float x_wobble = d.x + wave * 0.24;
	float gx = exp(-(x_wobble * x_wobble) / (width_x * width_x));
	float gz = exp(-(z_stretch * z_stretch) / (len_z * len_z)) * smoothstep(-0.7, 0.25, d.y);
	return gx * gz;
}

float canal_edge_distance(vec2 wp) {
	// Main north-south canal: X in [-3.2, -0.2], connecting to south reflecting basin: Z in [4.3, 8.6], X in [-9.0, 8.5]
	float d_canal_x = min(abs(wp.x + 3.2), abs(wp.x + 0.2));
	float in_basin = step(4.25, wp.y);
	float d_basin_n = abs(wp.y - 4.3);
	float d_basin_s = abs(wp.y - 8.6);
	float d_basin_x = min(abs(wp.x + 9.0), abs(wp.x - 8.5));
	float d_canal = (wp.y < 4.3) ? d_canal_x : min(d_basin_s, d_basin_x);
	// Corner transition along northern edge of basin outside canal opening
	if (wp.y >= 4.2 && (wp.x < -3.2 || wp.x > -0.2)) {
		d_canal = min(d_canal, d_basin_n);
	}
	return mix(d_canal_x, d_canal, in_basin);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = floor(v_world_pos.xz * pixel_grid) / pixel_grid;
	float t = TIME * flow_speed;

	float n1 = vnoise(wp * vec2(0.8, 1.2) + vec2(0.08 * t, -0.22 * t));
	float n2 = vnoise(wp * vec2(2.4, 5.2) + vec2(-0.18 * t, 0.34 * t) + n1 * 0.8);
	float n3 = vnoise(wp * vec2(6.5, 16.0) + vec2(0.28 * t, 0.62 * t));

	vec2 uv_a = wp * 0.24 + vec2(0.018 * t, 0.055 * t) + vec2(n2 - 0.5, n1 - 0.5) * 0.05;
	vec2 uv_b = wp * 0.17 + vec2(-0.022 * t, 0.038 * t) + vec2(n3 - 0.5, n2 - 0.5) * 0.04;
	vec3 tex_col = mix(texture(water_tex, uv_a).rgb, texture(water_tex, uv_b).rgb, 0.45);
	vec3 nrm_a = texture(normal_tex, uv_a).rgb * 2.0 - 1.0;
	vec3 nrm_b = texture(normal_tex, uv_b).rgb * 2.0 - 1.0;

	float wave_x = sin(wp.x * 6.5 + wp.y * 13.0 - t * 2.6 + n2 * 2.5) * 0.5 + cos(wp.y * 18.0 + t * 3.0) * 0.5;
	float wave_y = cos(wp.x * 5.2 - wp.y * 15.0 - t * 2.3 + n1 * 2.2) * 0.5;
	vec2 slope = vec2(wave_x, wave_y) * 0.065 + (nrm_a.xy + nrm_b.xy) * 0.11;

	// Fresnel reflection of warm golden dusk sky & reflected town glow
	vec3 view_n = normalize(vec3(slope.x, 1.0, slope.y));
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.2);
	float sky_band = smoothstep(0.18, 0.85, n1 * 0.55 + n2 * 0.45 + 0.15 * wave_y);

	// Shoreline shallows & soft pixel foam along stone embankments
	float bank_d = max(0.0, canal_edge_distance(wp) + (n2 - 0.5) * 0.22);
	float shallow = 1.0 - smoothstep(0.0, 1.35, bank_d);
	float foam_edge = (1.0 - smoothstep(0.02, 0.24, bank_d)) * 0.68;
	float foam_ripple = smoothstep(0.28, 0.36, bank_d) * (1.0 - smoothstep(0.36, 0.48, bank_d)) * smoothstep(0.42, 0.72, n3) * 0.38;
	float foam = clamp(foam_edge + foam_ripple, 0.0, 0.82);

	// Shimmering warm lantern & building reflections stretched across ripples
	float scan = 0.35 + 0.65 * smoothstep(0.32, 0.82, 0.5 + 0.5 * sin(wp.y * 15.0 - t * 3.8 + n2 * 4.5));
	float r_lights = 0.0;
	r_lights += lantern_column(wp, reflect_lamp_1, wave_x, 0.75, 2.6) * 1.15;
	r_lights += lantern_column(wp, reflect_lamp_2, wave_x, 0.75, 2.6) * 1.15;
	r_lights += lantern_column(wp, reflect_lamp_3, wave_x, 0.85, 3.0) * 1.25;
	r_lights += lantern_column(wp, reflect_lamp_4, wave_x, 0.85, 3.0) * 1.25;
	r_lights += lantern_column(wp, reflect_lamp_5, wave_x, 1.45, 3.8) * 0.90;
	r_lights += lantern_column(wp, reflect_lamp_6, wave_x, 1.10, 3.2) * 1.05;
	// Extra tavern window golden reflection ribbon in the south basin
	r_lights += lantern_column(wp, vec2(3.5, 4.3), wave_x, 2.40, 3.4) * 0.82;
	float warm_refl = clamp(r_lights * scan, 0.0, 1.65);

	// Crisp pixel specular sparkles
	float sparkle = smoothstep(0.83, 0.91, n3 * 0.6 + n2 * 0.4 + 0.12 * wave_x) * (0.45 + 0.55 * fresnel);

	vec3 base = mix(deep_color, shallow_color, shallow * 0.55);
	base = mix(base, base * tex_col * 1.9, 0.32);
	base = mix(base, sky_reflect_color * (0.30 + 0.22 * sky_band), clamp(fresnel * 0.26, 0.0, 0.24));
	base = mix(base, foam_color, foam * 0.82);

	ALBEDO = base;
	NORMAL_MAP = vec3(clamp(0.5 + slope, 0.25, 0.75), 1.0);
	NORMAL_MAP_DEPTH = 0.76;
	ROUGHNESS = mix(0.14, 0.72, foam);
	METALLIC = mix(0.10, 0.0, foam);
	SPECULAR = mix(0.86, 0.20, foam);
	EMISSION = warm_light_color * warm_refl * 0.84
		+ vec3(0.04, 0.16, 0.24) * (1.0 - foam) * 0.55
		+ vec3(1.0, 0.92, 0.70) * sparkle * 0.68
		+ foam_color * foam * 0.04;
}
