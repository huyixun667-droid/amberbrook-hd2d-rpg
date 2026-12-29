@tool
class_name HD2DRenderRig
extends Node3D

## Reusable HD-2D Advanced Rendering Upgrade Rig
## Compatible with Desktop (Forward+) and WebGL2 (GL Compatibility).
## Provides WorldEnvironment (Glow, Atmospheric Depth Fog, Procedural Twilight Sky),
## CameraAttributesPractical (Physical DOF on Forward+), and a CanvasLayer
## Tilt-Shift Miniature DOF + Bloom Lift + Split-Tone Color Grading + Vignette pass.

enum Preset {
	TOWN_WARM,
	TAVERN_COZY,
	FOREST_MYSTIC,
	ALTAR_DRAMATIC,
}

var _active_preset_internal: Preset = Preset.FOREST_MYSTIC

@export var active_preset: Preset = Preset.FOREST_MYSTIC:
	get:
		return _active_preset_internal
	set(value):
		_active_preset_internal = value
		if is_inside_tree():
			_apply_preset_internal(value)

@export var enable_post_process: bool = true:
	set(value):
		enable_post_process = value
		if is_node_ready() and _post_rect != null:
			_post_rect.visible = value

@export var enable_physical_dof: bool = true:
	set(value):
		enable_physical_dof = value
		if is_node_ready() and _cam_attrs != null:
			var use_dof: bool = value and RenderingServer.get_current_rendering_method() != "gl_compatibility"
			_cam_attrs.dof_blur_far_enabled = use_dof
			_cam_attrs.dof_blur_near_enabled = use_dof

@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _post_layer: CanvasLayer = $PostProcessLayer
@onready var _post_rect: ColorRect = $PostProcessLayer/TiltShiftPostRect

var _env: Environment
var _cam_attrs: CameraAttributesPractical
var _post_mat: ShaderMaterial
var _transition_tween: Tween


const PRESET_CONFIGS: Dictionary = {
	Preset.TOWN_WARM: {
		"sky_top": Color(0.16, 0.19, 0.34),
		"sky_horizon": Color(0.84, 0.48, 0.30),
		"ground_bottom": Color(0.09, 0.08, 0.12),
		"ambient_color": Color(0.54, 0.48, 0.56),
		"ambient_energy": 0.44,
		"fog_color": Color(0.56, 0.40, 0.34),
		"fog_density": 0.0085,
		"fog_sky_affect": 0.38,
		"glow_intensity": 0.48,
		"glow_bloom": 0.10,
		"glow_threshold": 1.06,
		"dof_far_dist": 24.0,
		"dof_far_trans": 14.0,
		"dof_near_dist": 6.0,
		"dof_near_trans": 3.5,
		"dof_amount": 0.09,
		"focus_center": 0.52,
		"focus_width": 0.24,
		"blur_strength": 1.9,
		"bloom_threshold": 0.86,
		"bloom_intensity": 0.18,
		"shadow_tint": Color(0.95, 0.91, 0.99),
		"highlight_tint": Color(1.08, 1.00, 0.90),
		"saturation": 1.12,
		"contrast": 1.05,
		"exposure": 1.03,
		"vignette_color": Color(0.05, 0.035, 0.03),
		"vignette_intensity": 0.32,
	},
	Preset.TAVERN_COZY: {
		"sky_top": Color(0.08, 0.05, 0.04),
		"sky_horizon": Color(0.18, 0.11, 0.07),
		"ground_bottom": Color(0.05, 0.03, 0.025),
		"ambient_color": Color(0.62, 0.44, 0.30),
		"ambient_energy": 0.46,
		"fog_color": Color(0.24, 0.15, 0.09),
		"fog_density": 0.007,
		"fog_sky_affect": 0.20,
		"glow_intensity": 0.42,
		"glow_bloom": 0.08,
		"glow_threshold": 1.06,
		"dof_far_dist": 18.0,
		"dof_far_trans": 10.0,
		"dof_near_dist": 4.5,
		"dof_near_trans": 2.5,
		"dof_amount": 0.06,
		"focus_center": 0.52,
		"focus_width": 0.28,
		"blur_strength": 1.35,
		"bloom_threshold": 0.86,
		"bloom_intensity": 0.16,
		"shadow_tint": Color(0.97, 0.90, 0.86),
		"highlight_tint": Color(1.10, 0.98, 0.84),
		"saturation": 1.10,
		"contrast": 1.05,
		"exposure": 1.04,
		"vignette_color": Color(0.06, 0.03, 0.02),
		"vignette_intensity": 0.36,
	},
	Preset.FOREST_MYSTIC: {
		"sky_top": Color(0.02, 0.05, 0.10),
		"sky_horizon": Color(0.05, 0.13, 0.18),
		"ground_bottom": Color(0.01, 0.03, 0.04),
		"ambient_color": Color(0.16, 0.34, 0.42),
		"ambient_energy": 0.26,
		"fog_color": Color(0.045, 0.125, 0.175),
		"fog_density": 0.024,
		"fog_sky_affect": 0.55,
		"glow_intensity": 0.62,
		"glow_bloom": 0.08,
		"glow_threshold": 1.05,
		"dof_far_dist": 21.0,
		"dof_far_trans": 12.0,
		"dof_near_dist": 6.5,
		"dof_near_trans": 3.5,
		"dof_amount": 0.11,
		"focus_center": 0.54,
		"focus_width": 0.20,
		"blur_strength": 2.7,
		"bloom_threshold": 0.85,
		"bloom_intensity": 0.22,
		"shadow_tint": Color(0.86, 0.96, 1.08),
		"highlight_tint": Color(1.06, 1.01, 0.93),
		"saturation": 1.18,
		"contrast": 1.08,
		"exposure": 1.02,
		"vignette_color": Color(0.015, 0.035, 0.06),
		"vignette_intensity": 0.42,
	},
	Preset.ALTAR_DRAMATIC: {
		"sky_top": Color(0.03, 0.04, 0.11),
		"sky_horizon": Color(0.08, 0.13, 0.25),
		"ground_bottom": Color(0.02, 0.02, 0.05),
		"ambient_color": Color(0.24, 0.36, 0.56),
		"ambient_energy": 0.32,
		"fog_color": Color(0.06, 0.11, 0.21),
		"fog_density": 0.019,
		"fog_sky_affect": 0.55,
		"glow_intensity": 0.68,
		"glow_bloom": 0.09,
		"glow_threshold": 1.02,
		"dof_far_dist": 23.0,
		"dof_far_trans": 13.0,
		"dof_near_dist": 6.0,
		"dof_near_trans": 3.0,
		"dof_amount": 0.12,
		"focus_center": 0.52,
		"focus_width": 0.22,
		"blur_strength": 2.4,
		"bloom_threshold": 0.84,
		"bloom_intensity": 0.22,
		"shadow_tint": Color(0.86, 0.93, 1.10),
		"highlight_tint": Color(1.10, 1.02, 0.90),
		"saturation": 1.18,
		"contrast": 1.08,
		"exposure": 1.08,
		"vignette_color": Color(0.02, 0.02, 0.06),
		"vignette_intensity": 0.40,
	},
}


func _ready() -> void:
	_ensure_resources()
	if _post_rect != null:
		_post_rect.visible = enable_post_process
	apply_preset(active_preset)


func _ensure_resources() -> void:
	if _world_env == null:
		return
	if _world_env.environment == null:
		_world_env.environment = Environment.new()
	_env = _world_env.environment

	if _env.sky == null:
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_curve = 0.22
		sky_mat.ground_curve = 0.15
		sky_mat.sun_angle_max = 12.0
		sky.sky_material = sky_mat
		_env.sky = sky

	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_sky_contribution = 0.45
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.05
	_env.tonemap_white = 4.5
	_env.glow_enabled = true
	_env.glow_normalized = false
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	_env.fog_enabled = true
	if _env.fog_mode != Environment.FOG_MODE_EXPONENTIAL:
		_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_light_energy = 1.0

	if _world_env.camera_attributes == null or not (_world_env.camera_attributes is CameraAttributesPractical):
		_world_env.camera_attributes = CameraAttributesPractical.new()
	_cam_attrs = _world_env.camera_attributes as CameraAttributesPractical
	_cam_attrs.exposure_multiplier = 1.0

	if _post_rect != null:
		_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _post_rect.material is ShaderMaterial:
			_post_mat = _post_rect.material as ShaderMaterial
		else:
			_post_mat = ShaderMaterial.new()
			_post_mat.shader = load("res://modules/rendering/hd2d_tilt_shift_post.gdshader")
			_post_rect.material = _post_mat


func apply_preset(preset: Preset) -> void:
	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	_active_preset_internal = preset
	_apply_preset_internal(preset)


func _apply_preset_internal(preset: Preset) -> void:
	_ensure_resources()
	if not PRESET_CONFIGS.has(preset):
		return
	var cfg: Dictionary = PRESET_CONFIGS[preset]
	_apply_config_dict(cfg)


func transition_to_preset(preset: Preset, duration: float = 1.6) -> void:
	_ensure_resources()
	if not PRESET_CONFIGS.has(preset):
		return
	if duration <= 0.01 or not is_inside_tree():
		apply_preset(preset)
		return
	var target: Dictionary = PRESET_CONFIGS[preset]
	var start: Dictionary = _capture_current_config()
	_active_preset_internal = preset

	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()
	_transition_tween = create_tween()
	_transition_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_transition_tween.tween_method(
		func(t: float) -> void:
			_apply_lerped_config(start, target, t),
		0.0,
		1.0,
		duration
	)


func bind_camera(cam: Camera3D) -> void:
	_ensure_resources()
	if cam != null and _cam_attrs != null:
		cam.attributes = _cam_attrs


func set_tilt_shift_strength(strength: float) -> void:
	_ensure_resources()
	if _post_mat != null:
		_post_mat.set_shader_parameter("blur_strength", clampf(strength, 0.0, 6.0))


func get_environment() -> Environment:
	_ensure_resources()
	return _env


func _capture_current_config() -> Dictionary:
	var base: Dictionary = PRESET_CONFIGS[Preset.FOREST_MYSTIC].duplicate()
	if _env != null:
		var sm := _env.sky.sky_material as ProceduralSkyMaterial
		if sm != null:
			base["sky_top"] = sm.sky_top_color
			base["sky_horizon"] = sm.sky_horizon_color
			base["ground_bottom"] = sm.ground_bottom_color
		base["ambient_color"] = _env.ambient_light_color
		base["ambient_energy"] = _env.ambient_light_energy
		base["fog_color"] = _env.fog_light_color
		base["fog_density"] = _env.fog_density
		base["fog_sky_affect"] = _env.fog_sky_affect
		base["glow_intensity"] = _env.glow_intensity
		base["glow_bloom"] = _env.glow_bloom
		base["glow_threshold"] = _env.glow_hdr_threshold
	if _post_mat != null:
		base["focus_center"] = _post_mat.get_shader_parameter("focus_center")
		base["focus_width"] = _post_mat.get_shader_parameter("focus_width")
		base["blur_strength"] = _post_mat.get_shader_parameter("blur_strength")
		base["bloom_threshold"] = _post_mat.get_shader_parameter("bloom_threshold")
		base["bloom_intensity"] = _post_mat.get_shader_parameter("bloom_intensity")
		base["shadow_tint"] = _post_mat.get_shader_parameter("shadow_tint")
		base["highlight_tint"] = _post_mat.get_shader_parameter("highlight_tint")
		base["saturation"] = _post_mat.get_shader_parameter("saturation")
		base["contrast"] = _post_mat.get_shader_parameter("contrast")
		base["exposure"] = _post_mat.get_shader_parameter("exposure")
		base["vignette_color"] = _post_mat.get_shader_parameter("vignette_color")
		base["vignette_intensity"] = _post_mat.get_shader_parameter("vignette_intensity")
	return base


func _apply_lerped_config(a: Dictionary, b: Dictionary, t: float) -> void:
	var blended: Dictionary = {}
	for k in b.keys():
		var va = a.get(k, b[k])
		var vb = b[k]
		if va is Color and vb is Color:
			blended[k] = va.lerp(vb, t)
		elif (va is float or va is int) and (vb is float or vb is int):
			blended[k] = lerpf(float(va), float(vb), t)
		else:
			blended[k] = vb
	_apply_config_dict(blended)


func _apply_config_dict(cfg: Dictionary) -> void:
	if _env != null:
		var sm := _env.sky.sky_material as ProceduralSkyMaterial
		if sm != null:
			sm.sky_top_color = cfg["sky_top"]
			sm.sky_horizon_color = cfg["sky_horizon"]
			sm.ground_horizon_color = cfg["sky_horizon"].darkened(0.35)
			sm.ground_bottom_color = cfg["ground_bottom"]
		_env.ambient_light_color = cfg["ambient_color"]
		_env.ambient_light_energy = cfg["ambient_energy"]
		_env.fog_light_color = cfg["fog_color"]
		_env.fog_density = cfg["fog_density"]
		_env.fog_sky_affect = cfg["fog_sky_affect"]
		_env.glow_intensity = cfg["glow_intensity"]
		_env.glow_bloom = cfg["glow_bloom"]
		_env.glow_hdr_threshold = cfg["glow_threshold"]

	if _cam_attrs != null:
		var supports_physical_dof: bool = RenderingServer.get_current_rendering_method() != "gl_compatibility"
		var use_dof: bool = enable_physical_dof and supports_physical_dof
		_cam_attrs.dof_blur_far_enabled = use_dof
		_cam_attrs.dof_blur_near_enabled = use_dof
		_cam_attrs.dof_blur_far_distance = cfg["dof_far_dist"]
		_cam_attrs.dof_blur_far_transition = cfg["dof_far_trans"]
		_cam_attrs.dof_blur_near_distance = cfg["dof_near_dist"]
		_cam_attrs.dof_blur_near_transition = cfg["dof_near_trans"]
		_cam_attrs.dof_blur_amount = cfg["dof_amount"]

	if _post_mat != null:
		_post_mat.set_shader_parameter("focus_center", cfg["focus_center"])
		_post_mat.set_shader_parameter("focus_width", cfg["focus_width"])
		_post_mat.set_shader_parameter("blur_strength", cfg["blur_strength"])
		_post_mat.set_shader_parameter("bloom_threshold", cfg["bloom_threshold"])
		_post_mat.set_shader_parameter("bloom_intensity", cfg["bloom_intensity"])
		_post_mat.set_shader_parameter("shadow_tint", cfg["shadow_tint"])
		_post_mat.set_shader_parameter("highlight_tint", cfg["highlight_tint"])
		_post_mat.set_shader_parameter("saturation", cfg["saturation"])
		_post_mat.set_shader_parameter("contrast", cfg["contrast"])
		_post_mat.set_shader_parameter("exposure", cfg["exposure"])
		_post_mat.set_shader_parameter("vignette_color", cfg["vignette_color"])
		_post_mat.set_shader_parameter("vignette_intensity", cfg["vignette_intensity"])
