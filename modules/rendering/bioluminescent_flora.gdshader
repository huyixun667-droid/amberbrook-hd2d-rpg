shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// HD-2D Bioluminescent Flora Pulsing Emissive Shader
// Crisp nearest-filtered pixel art + gentle wind sway + organic breathing glow for Glow/Bloom.

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_disable;
uniform sampler2D emission_texture : source_color, filter_nearest, repeat_disable;
uniform bool use_emission_map = true;

uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 emission_tint : source_color = vec4(0.32, 0.96, 1.0, 1.0);
uniform float emission_strength : hint_range(0.0, 10.0) = 3.2;
uniform float pulse_speed : hint_range(0.0, 6.0) = 1.6;
uniform float pulse_min : hint_range(0.0, 1.5) = 0.62;
uniform float pulse_max : hint_range(0.2, 2.5) = 1.38;
uniform float pulse_phase_offset : hint_range(0.0, 6.28318) = 0.0;

uniform float sway_strength : hint_range(0.0, 0.25) = 0.045;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.4;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.45;
uniform float rim_glow_strength : hint_range(0.0, 2.0) = 0.35;

varying float world_phase;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	world_phase = wp.x * 0.73 + wp.z * 0.51 + pulse_phase_offset;

	// Rooted bottom, gently swaying top
	float top_weight = clamp(1.0 - UV.y, 0.0, 1.0);
	float sway = sin(TIME * sway_speed + world_phase) * sway_strength * top_weight * top_weight;
	float sway_z = cos(TIME * (sway_speed * 0.77) + world_phase * 1.3) * (sway_strength * 0.55) * top_weight * top_weight;
	VERTEX.x += sway;
	VERTEX.z += sway_z;
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	if (tex.a < alpha_scissor) {
		discard;
	}

	// Organic two-harmonic breathing pulse
	float breath = sin(TIME * pulse_speed + world_phase) * 0.68
		+ sin(TIME * (pulse_speed * 2.13) + world_phase * 1.7) * 0.32;
	float pulse = mix(pulse_min, pulse_max, breath * 0.5 + 0.5);

	vec3 em_sample;
	if (use_emission_map) {
		em_sample = texture(emission_texture, UV).rgb;
	} else {
		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		em_sample = tex.rgb * smoothstep(0.32, 0.85, luma);
	}

	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - clamp(ndotv, 0.0, 1.0), 2.4) * rim_glow_strength;
	float em_mask = max(em_sample.r, max(em_sample.g, em_sample.b));

	ALBEDO = tex.rgb * albedo_tint.rgb;
	ROUGHNESS = 0.62;
	SPECULAR = 0.25;
	EMISSION = (em_sample * emission_tint.rgb * emission_strength + emission_tint.rgb * rim * em_mask) * pulse;
	ALPHA = 1.0;
}
