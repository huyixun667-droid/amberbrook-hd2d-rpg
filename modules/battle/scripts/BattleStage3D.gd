extends Node3D
class_name BattleStage3D
## Builds the 3D HD-2D Ancient Forest Moonlit Altar battle stage (gl_compatibility safe),
## dynamic battle camera with zoom/pan/shake, flickering warm braziers, fireflies,
## and all combat 3D skill/impact VFX (CPUParticles3D + luminous geometric slashes).

const TEX_DIR := "res://modules/battle/assets/textures/"
const SHADER_DIR := "res://modules/battle/shaders/"

var camera: Camera3D
var _camera_base_pos := Vector3(0.0, 4.45, 13.6)
var _camera_base_target := Vector3(0.0, 2.25, -0.35)
var _camera_goal_pos := Vector3(0.0, 4.45, 13.6)
var _camera_goal_target := Vector3(0.0, 2.25, -0.35)
var _camera_curr_target := Vector3(0.0, 2.25, -0.35)
var _shake_trauma: float = 0.0
var _time: float = 0.0

var _brazier_lights: Array[OmniLight3D] = []
var _brazier_flames: Array[Sprite3D] = []
var _altar_material: StandardMaterial3D
var _post_layer: CanvasLayer
var _post_rect: ColorRect
var _post_mat: ShaderMaterial
var _vfx_root: Node3D
var _flash_alpha: float = 0.0
var _flash_rgb := Color(1.0, 0.95, 0.85)


func _ready() -> void:
	_vfx_root = Node3D.new()
	_vfx_root.name = "VFXRoot"
	add_child(_vfx_root)

	_setup_environment()
	_setup_camera()
	_build_altar_platform()
	_build_ruined_pillars()
	_build_braziers()
	_build_forest_backdrop_and_moon()
	_build_foliage_and_fireflies()
	_setup_post_process_layer()


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.06, 0.13)
	sky_mat.sky_horizon_color = Color(0.09, 0.18, 0.28)
	sky_mat.ground_bottom_color = Color(0.02, 0.04, 0.07)
	sky_mat.ground_horizon_color = Color(0.07, 0.14, 0.22)
	sky_mat.sun_angle_max = 0.0
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.34, 0.48)
	env.ambient_light_energy = 0.68

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.08, 0.16, 0.25)
	env.fog_light_energy = 0.95
	env.fog_density = 0.024

	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 0.95

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	# Cool silvery moonlight casting crisp diagonal shadows across the altar
	var moon_light := DirectionalLight3D.new()
	moon_light.name = "MoonLight"
	moon_light.light_color = Color(0.68, 0.84, 1.0)
	moon_light.light_energy = 1.65
	moon_light.shadow_enabled = true
	moon_light.shadow_bias = 0.04
	moon_light.shadow_opacity = 0.72
	moon_light.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	add_child(moon_light)

	# Subtle emerald rim bounce from the glowing altar runes
	var rim_light := OmniLight3D.new()
	rim_light.name = "AltarRuneBounce"
	rim_light.position = Vector3(0.0, 0.9, 0.0)
	rim_light.light_color = Color(0.24, 0.88, 0.78)
	rim_light.light_energy = 1.15
	rim_light.omni_range = 8.5
	add_child(rim_light)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "BattleCamera"
	camera.fov = 35.0
	camera.near = 0.1
	camera.far = 120.0
	camera.position = _camera_base_pos
	add_child(camera)
	camera.look_at(_camera_base_target, Vector3.UP)
	camera.current = true


func _build_altar_platform() -> void:
	# Surrounding forest earth floor
	var ground := MeshInstance3D.new()
	ground.name = "ForestGround"
	var plane := PlaneMesh.new()
	plane.size = Vector2(72.0, 72.0)
	ground.mesh = plane
	ground.position = Vector3(0.0, -0.45, -4.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.07, 0.11, 0.11)
	gmat.roughness = 0.95
	ground.material_override = gmat
	add_child(ground)

	# Lower outer stepped stone base
	var base_step := MeshInstance3D.new()
	base_step.name = "AltarLowerStep"
	var cyl_low := CylinderMesh.new()
	cyl_low.top_radius = 7.4
	cyl_low.bottom_radius = 7.9
	cyl_low.height = 0.45
	cyl_low.radial_segments = 32
	base_step.mesh = cyl_low
	base_step.position = Vector3(0.0, -0.24, 0.0)
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color(0.22, 0.26, 0.30)
	step_mat.roughness = 0.88
	var ptex := load(TEX_DIR + "pillar_stone.png") as Texture2D
	if ptex != null:
		step_mat.albedo_texture = ptex
		step_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		step_mat.uv1_scale = Vector3(6.0, 1.0, 6.0)
	base_step.material_override = step_mat
	add_child(base_step)

	# Main Circular Ancient Altar Stone Dais (with glowing rune inlay + glossy puddles!)
	var dais := MeshInstance3D.new()
	dais.name = "AltarMainDais"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 6.3
	cyl.bottom_radius = 6.6
	cyl.height = 0.36
	cyl.radial_segments = 40
	dais.mesh = cyl
	dais.position = Vector3(0.0, -0.18, 0.0)
	var side_mat := StandardMaterial3D.new()
	side_mat.albedo_color = Color(0.28, 0.33, 0.37)
	side_mat.roughness = 0.85
	dais.material_override = side_mat
	add_child(dais)

	# Dedicated flat top disc so UV maps 1:1 to our 256x256 circular pixel altar texture
	var top_disc := MeshInstance3D.new()
	top_disc.name = "AltarRuneTop"
	var disc := PlaneMesh.new()
	disc.size = Vector2(12.4, 12.4)
	top_disc.mesh = disc
	top_disc.position = Vector3(0.0, 0.005, 0.0)
	_altar_material = StandardMaterial3D.new()
	var alb := load(TEX_DIR + "altar_floor_albedo.png") as Texture2D
	var emi := load(TEX_DIR + "altar_floor_emission.png") as Texture2D
	var rgh := load(TEX_DIR + "altar_floor_roughness.png") as Texture2D
	if alb != null:
		_altar_material.albedo_texture = alb
	if emi != null:
		_altar_material.emission_enabled = true
		_altar_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_altar_material.emission_texture = emi
		_altar_material.emission = Color(0.32, 0.98, 0.88)
		_altar_material.emission_energy_multiplier = 1.65
	if rgh != null:
		_altar_material.roughness_texture = rgh
		_altar_material.roughness = 1.0
	_altar_material.metallic = 0.22
	_altar_material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_altar_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	top_disc.material_override = _altar_material
	add_child(top_disc)

	# Subtle shimmering rainwater puddle reflection patches on the altar
	var puddle_spots := [
		Vector3(-2.1, 0.015, 1.5),
		Vector3(2.0, 0.015, -1.2),
		Vector3(0.3, 0.015, 2.7),
	]
	for i in range(puddle_spots.size()):
		var pmesh := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 1.05 - i * 0.14
		pm.bottom_radius = pm.top_radius
		pm.height = 0.01
		pm.radial_segments = 18
		pmesh.mesh = pm
		pmesh.scale = Vector3(1.25, 1.0, 0.72)
		pmesh.position = puddle_spots[i]
		var pmat := StandardMaterial3D.new()
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.albedo_color = Color(0.26, 0.44, 0.62, 0.24)
		pmat.metallic = 0.72
		pmat.roughness = 0.06
		pmat.emission_enabled = true
		pmat.emission = Color(0.18, 0.34, 0.48)
		pmat.emission_energy_multiplier = 0.35
		pmesh.material_override = pmat
		add_child(pmesh)


func _build_ruined_pillars() -> void:
	var ptex := load(TEX_DIR + "pillar_stone.png") as Texture2D
	var pmat := StandardMaterial3D.new()
	if ptex != null:
		pmat.albedo_texture = ptex
	pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pmat.roughness = 0.88

	# Semi-circle of ancient ruined columns framing the back & sides (never blocking camera!)
	var configs := [
		{"pos": Vector3(-6.2, 0.0, -2.6), "h": 5.4, "tilt": Vector3(2.0, 12.0, -3.0)},
		{"pos": Vector3(-4.2, 0.0, -5.6), "h": 6.6, "tilt": Vector3(-1.5, 25.0, 1.0)},
		{"pos": Vector3(-1.2, 0.0, -6.7), "h": 3.4, "tilt": Vector3(3.0, -10.0, 4.0)},
		{"pos": Vector3(1.9, 0.0, -6.6), "h": 6.8, "tilt": Vector3(-1.0, 18.0, -2.0)},
		{"pos": Vector3(4.8, 0.0, -5.3), "h": 4.9, "tilt": Vector3(2.5, -20.0, 3.0)},
		{"pos": Vector3(6.6, 0.0, -2.2), "h": 6.0, "tilt": Vector3(-2.0, 30.0, -1.5)},
		{"pos": Vector3(-6.8, 0.0, 2.3), "h": 2.4, "tilt": Vector3(5.0, 15.0, 4.0)},
		{"pos": Vector3(6.9, 0.0, 2.1), "h": 2.7, "tilt": Vector3(-4.0, -15.0, -3.0)},
	]

	for i in range(configs.size()):
		var c: Dictionary = configs[i]
		var holder := Node3D.new()
		holder.position = c["pos"]
		holder.rotation_degrees = c["tilt"]
		add_child(holder)

		# Pedestal plinth
		var plinth := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(1.25, 0.55, 1.25)
		plinth.mesh = pb
		plinth.position = Vector3(0.0, 0.25, 0.0)
		plinth.material_override = pmat
		holder.add_child(plinth)

		# Fluted stone column
		var col := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.42
		cm.bottom_radius = 0.48
		cm.height = c["h"]
		cm.radial_segments = 12
		col.mesh = cm
		col.position = Vector3(0.0, 0.45 + c["h"] * 0.5, 0.0)
		col.material_override = pmat
		holder.add_child(col)

		# Capital cap on taller intact pillars
		if c["h"] > 5.2:
			var cap := MeshInstance3D.new()
			var cb := BoxMesh.new()
			cb.size = Vector3(1.18, 0.36, 1.18)
			cap.mesh = cb
			cap.position = Vector3(0.0, 0.45 + c["h"] + 0.14, 0.0)
			cap.material_override = pmat
			holder.add_child(cap)

	# Fallen broken stone fragments on the ground
	var debris := [
		{"pos": Vector3(-2.6, 0.22, -5.8), "rot": Vector3(84.0, 32.0, 12.0)},
		{"pos": Vector3(3.4, 0.2, -5.6), "rot": Vector3(88.0, -45.0, 8.0)},
	]
	for d in debris:
		var frag := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = 0.38
		fm.bottom_radius = 0.42
		fm.height = 1.6
		fm.radial_segments = 10
		frag.mesh = fm
		frag.position = d["pos"]
		frag.rotation_degrees = d["rot"]
		frag.material_override = pmat
		add_child(frag)


func _build_braziers() -> void:
	# 4 glowing warm-orange stone braziers framing the arena (warm vs cool moonlight contrast!)
	var brazier_positions := [
		Vector3(-4.9, 0.0, -2.9),
		Vector3(4.9, 0.0, -2.9),
		Vector3(-5.2, 0.0, 2.2),
		Vector3(5.2, 0.0, 2.2),
	]
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.22, 0.24, 0.28)
	stone_mat.roughness = 0.86

	var coal_mat := StandardMaterial3D.new()
	coal_mat.albedo_color = Color(1.0, 0.45, 0.12)
	coal_mat.emission_enabled = true
	coal_mat.emission = Color(1.0, 0.42, 0.1)
	coal_mat.emission_energy_multiplier = 3.0

	var flame_tex := load(TEX_DIR + "brazier_flame_sheet.png") as Texture2D

	for i in range(brazier_positions.size()):
		var b := Node3D.new()
		b.name = "Brazier_%d" % i
		b.position = brazier_positions[i]
		add_child(b)

		# Stone pedestal stand
		var stand := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.28
		sm.bottom_radius = 0.44
		sm.height = 1.05
		sm.radial_segments = 8
		stand.mesh = sm
		stand.position = Vector3(0.0, 0.52, 0.0)
		stand.material_override = stone_mat
		b.add_child(stand)

		# Flared fire bowl
		var bowl := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.56
		bm.bottom_radius = 0.28
		bm.height = 0.36
		bm.radial_segments = 8
		bowl.mesh = bm
		bowl.position = Vector3(0.0, 1.18, 0.0)
		bowl.material_override = stone_mat
		b.add_child(bowl)

		# Glowing embers bed
		var coals := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.40
		cm.height = 0.22
		coals.mesh = cm
		coals.position = Vector3(0.0, 1.32, 0.0)
		coals.material_override = coal_mat
		b.add_child(coals)

		# Animated pixel-art flame billboard
		var fl := Sprite3D.new()
		fl.texture = flame_tex
		fl.hframes = 4
		fl.vframes = 1
		fl.pixel_size = 0.044
		fl.position = Vector3(0.0, 1.88, 0.0)
		fl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		fl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fl.shaded = false
		fl.modulate = Color(1.25, 1.15, 1.0, 0.96)
		b.add_child(fl)
		_brazier_flames.append(fl)

		# Flickering warm orange point light
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, 2.05, 0.0)
		light.light_color = Color(1.0, 0.54, 0.18)
		light.light_energy = 3.2
		light.omni_range = 7.8
		light.omni_attenuation = 1.35
		b.add_child(light)
		_brazier_lights.append(light)

		# Rising warm ember sparks (CPUParticles3D for 100% WebGL2 compatibility!)
		var embers := _create_spark_particles(
			Color(1.0, 0.62, 0.16),
			14,
			1.5,
			Vector3(0.0, 1.4, 0.0),
			Vector3(0.28, 0.1, 0.28),
			0.08
		)
		embers.position = Vector3(0.0, 1.45, 0.0)
		b.add_child(embers)


func _build_forest_backdrop_and_moon() -> void:
	var tree_tex := load(TEX_DIR + "forest_tree.png") as Texture2D
	# Two depth layers of dark moonlit ancient trees behind the altar
	var tree_placements: Array[Vector3] = [
		Vector3(-12.5, 0.0, -9.5), Vector3(-8.5, 0.0, -10.5), Vector3(-4.5, 0.0, -11.5),
		Vector3(0.2, 0.0, -12.8), Vector3(4.6, 0.0, -11.4), Vector3(8.8, 0.0, -10.2),
		Vector3(12.6, 0.0, -9.2),
		Vector3(-15.0, 0.0, -14.5), Vector3(-9.8, 0.0, -15.5), Vector3(-3.0, 0.0, -16.5),
		Vector3(3.2, 0.0, -16.2), Vector3(10.0, 0.0, -15.0), Vector3(15.2, 0.0, -14.2),
	]
	for i in range(tree_placements.size()):
		var sp := Sprite3D.new()
		sp.texture = tree_tex
		sp.centered = false
		sp.offset = Vector2(-64.0, 0.0)
		var sc: float = 0.072 + float(i % 3) * 0.012
		sp.pixel_size = sc
		sp.position = tree_placements[i]
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.shaded = false
		var far: bool = tree_placements[i].z < -13.0
		sp.modulate = Color(0.32, 0.44, 0.56, 0.92) if far else Color(0.55, 0.68, 0.78, 0.98)
		add_child(sp)

	# Luminous pale full moon perched above the misty forest silhouette
	var moon_tex := load(TEX_DIR + "moon_halo.png") as Texture2D
	var moon := Sprite3D.new()
	moon.name = "MoonDisc"
	moon.texture = moon_tex
	moon.pixel_size = 0.078
	moon.position = Vector3(-0.8, 6.9, -22.0)
	moon.shaded = false
	moon.modulate = Color(1.2, 1.3, 1.45, 0.96)
	add_child(moon)

	# Soft volumetric-feel diagonal moonlight shafts (additive translucent quads)
	for i in range(3):
		var shaft := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(3.4 + i * 0.6, 14.0)
		shaft.mesh = q
		shaft.position = Vector3(-3.2 + i * 3.1, 5.4, -7.2 - i * 0.8)
		shaft.rotation_degrees = Vector3(0.0, 0.0, -16.0)
		var smat := StandardMaterial3D.new()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		smat.albedo_color = Color(0.35, 0.64, 0.88, 0.055)
		shaft.material_override = smat
		add_child(shaft)


func _build_foliage_and_fireflies() -> void:
	var grass_tex := load(TEX_DIR + "foliage_tuft.png") as Texture2D
	var mush_tex := load(TEX_DIR + "glow_mushroom.png") as Texture2D

	var tuft_positions := [
		Vector3(-5.8, -0.05, 0.5), Vector3(-5.4, -0.05, -1.3), Vector3(-3.6, -0.05, -4.5),
		Vector3(3.5, -0.05, -4.4), Vector3(5.6, -0.05, -0.8), Vector3(5.9, -0.05, 1.1),
		Vector3(-4.2, -0.05, 3.9), Vector3(4.3, -0.05, 3.8),
	]
	for i in range(tuft_positions.size()):
		var g := Sprite3D.new()
		g.texture = grass_tex
		g.centered = false
		g.offset = Vector2(-16.0, 0.0)
		g.pixel_size = 0.032 + float(i % 2) * 0.008
		g.position = tuft_positions[i]
		g.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		g.shaded = true
		g.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		add_child(g)

	var mush_positions := [
		Vector3(-4.4, -0.02, 2.8), Vector3(-5.0, -0.02, -0.4),
		Vector3(4.7, -0.02, 2.7), Vector3(4.8, -0.02, -4.0),
	]
	for pos in mush_positions:
		var m := Sprite3D.new()
		m.texture = mush_tex
		m.centered = false
		m.offset = Vector2(-16.0, 0.0)
		m.pixel_size = 0.026
		m.position = pos
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.shaded = false
		m.modulate = Color(1.1, 1.3, 1.25, 1.0)
		add_child(m)

	# Drifting moonlit forest fireflies / pale spores across the arena
	var fireflies := _create_spark_particles(
		Color(0.55, 1.0, 0.88),
		38,
		4.8,
		Vector3(0.0, 0.25, 0.0),
		Vector3(7.5, 2.5, 5.5),
		0.07
	)
	fireflies.position = Vector3(0.0, 1.8, -0.5)
	fireflies.initial_velocity_min = 0.15
	fireflies.initial_velocity_max = 0.45
	add_child(fireflies)


func _setup_post_process_layer() -> void:
	_post_layer = CanvasLayer.new()
	_post_layer.name = "HD2DPostLayer"
	_post_layer.layer = 1
	add_child(_post_layer)

	_post_rect = ColorRect.new()
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := load(SHADER_DIR + "hd2d_tilt_shift.gdshader") as Shader
	if sh != null:
		_post_mat = ShaderMaterial.new()
		_post_mat.shader = sh
		_post_rect.material = _post_mat
	_post_layer.add_child(_post_rect)


# ---------------------------------------------------------------------------
# Dynamic Camera Controls (Zoom, Focus, Impact Shake, Screen Flash)
# ---------------------------------------------------------------------------
func reset_camera() -> void:
	_camera_goal_pos = _camera_base_pos
	_camera_goal_target = _camera_base_target


func focus_camera(cam_offset: Vector3, look_target: Vector3) -> void:
	_camera_goal_pos = _camera_base_pos + cam_offset
	_camera_goal_target = look_target


func add_camera_shake(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)


func flash_screen(color: Color, alpha: float = 0.42) -> void:
	_flash_rgb = color
	_flash_alpha = maxf(_flash_alpha, alpha)


# ---------------------------------------------------------------------------
# 3D Combat Visual Effects (100% WebGL2 CPUParticles3D + luminous meshes)
# ---------------------------------------------------------------------------
func spawn_slash_vfx(world_pos: Vector3, color: Color = Color(0.95, 0.96, 1.0), scale_mult: float = 1.0) -> void:
	var burst := _create_burst_particles(color, 26, 0.55, 3.8 * scale_mult, 0.14 * scale_mult)
	burst.position = world_pos
	_vfx_root.add_child(burst)

	# Glowing curved slash arc mesh
	var arc := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72 * scale_mult
	torus.outer_radius = 1.05 * scale_mult
	torus.rings = 16
	torus.ring_segments = 8
	arc.mesh = torus
	arc.position = world_pos
	arc.rotation_degrees = Vector3(25.0, -20.0, -35.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.92)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.8
	arc.material_override = mat
	_vfx_root.add_child(arc)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(arc, "scale", Vector3(1.55, 1.55, 0.4), 0.28)
	tw.tween_property(arc, "rotation_degrees:z", 55.0, 0.28)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.28)
	tw.chain().tween_callback(arc.queue_free)


func spawn_flame_slash_vfx(world_pos: Vector3) -> void:
	# Dramatic crimson-orange flame burst + fiery slash ring + warm flash light
	spawn_slash_vfx(world_pos, Color(1.0, 0.48, 0.14), 1.45)

	var fire_core := _create_burst_particles(Color(1.0, 0.36, 0.08), 58, 0.85, 5.2, 0.24)
	fire_core.position = world_pos
	fire_core.gravity = Vector3(0.0, 3.2, 0.0)
	_vfx_root.add_child(fire_core)

	var gold_sparks := _create_burst_particles(Color(1.0, 0.86, 0.28), 44, 0.95, 6.4, 0.13)
	gold_sparks.position = world_pos
	gold_sparks.gravity = Vector3(0.0, -3.5, 0.0)
	_vfx_root.add_child(gold_sparks)

	# Fiery expanding shockwave pillar (sleek so Boss silhouette & damage text remain crisp!)
	var wave := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.25
	cyl.bottom_radius = 0.72
	cyl.height = 2.6
	wave.mesh = cyl
	wave.position = world_pos + Vector3(0.0, 0.1, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.44, 0.12, 0.48)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.52, 0.14)
	mat.emission_energy_multiplier = 2.4
	wave.material_override = mat
	_vfx_root.add_child(wave)

	var flash_light := OmniLight3D.new()
	flash_light.position = world_pos + Vector3(0.0, 0.5, 1.0)
	flash_light.light_color = Color(1.0, 0.46, 0.12)
	flash_light.light_energy = 7.0
	flash_light.omni_range = 10.0
	_vfx_root.add_child(flash_light)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(wave, "scale", Vector3(1.8, 1.35, 1.8), 0.46)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.46)
	tw.tween_property(flash_light, "light_energy", 0.0, 0.5)
	tw.chain().tween_callback(func():
		wave.queue_free()
		flash_light.queue_free()
	)


func spawn_dawn_combo_hit_vfx(world_pos: Vector3, hit_index: int) -> void:
	var col := Color(1.0, 0.90, 0.38) if hit_index < 2 else Color(1.0, 0.98, 0.68)
	var sc := 1.15 + hit_index * 0.28
	spawn_slash_vfx(world_pos + Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.4), 0.3), col, sc)
	var sparks := _create_burst_particles(col, 36, 0.7, 5.8, 0.16)
	sparks.position = world_pos
	_vfx_root.add_child(sparks)


func spawn_heal_pillar_vfx(world_pos: Vector3) -> void:
	# Ascending teal-gold healing light column + rising sparkles
	var pillar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.15
	cyl.bottom_radius = 1.35
	cyl.height = 5.2
	pillar.mesh = cyl
	pillar.position = world_pos + Vector3(0.0, 2.2, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.32, 0.96, 0.76, 0.42)
	mat.emission_enabled = true
	mat.emission = Color(0.45, 1.0, 0.82)
	mat.emission_energy_multiplier = 2.4
	pillar.material_override = mat
	_vfx_root.add_child(pillar)

	var motes := _create_burst_particles(Color(0.62, 1.0, 0.86), 44, 0.95, 2.4, 0.14)
	motes.position = world_pos + Vector3(0.0, 0.4, 0.0)
	motes.direction = Vector3(0.0, 1.0, 0.0)
	motes.spread = 38.0
	motes.gravity = Vector3(0.0, 2.4, 0.0)
	_vfx_root.add_child(motes)

	var hl := OmniLight3D.new()
	hl.position = world_pos + Vector3(0.0, 1.6, 0.6)
	hl.light_color = Color(0.4, 1.0, 0.82)
	hl.light_energy = 5.0
	hl.omni_range = 7.5
	_vfx_root.add_child(hl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(pillar, "scale", Vector3(0.75, 1.25, 0.75), 0.72)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.72)
	tw.tween_property(hl, "light_energy", 0.0, 0.72)
	tw.chain().tween_callback(func():
		pillar.queue_free()
		hl.queue_free()
	)


func spawn_barrier_cast_vfx(world_pos: Vector3) -> void:
	var burst := _create_burst_particles(Color(1.0, 0.88, 0.42), 34, 0.75, 3.6, 0.14)
	burst.position = world_pos + Vector3(0.0, 1.2, 0.0)
	_vfx_root.add_child(burst)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.42
	ring.mesh = tm
	ring.position = world_pos + Vector3(0.0, 0.15, 0.0)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.90, 0.48, 0.82)
	ring.material_override = mat
	_vfx_root.add_child(ring)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "position:y", world_pos.y + 2.4, 0.55)
	tw.tween_property(ring, "scale", Vector3(1.3, 1.3, 1.3), 0.55)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.55)
	tw.chain().tween_callback(ring.queue_free)


func spawn_break_shatter_vfx(world_pos: Vector3) -> void:
	# Massive golden-cyan crystal shield shatter!
	flash_screen(Color(1.0, 0.92, 0.55), 0.42)
	add_camera_shake(0.85)
	var shards1 := _create_burst_particles(Color(0.38, 0.96, 1.0), 52, 1.0, 7.2, 0.22)
	shards1.position = world_pos
	shards1.gravity = Vector3(0.0, -7.0, 0.0)
	_vfx_root.add_child(shards1)

	var shards2 := _create_burst_particles(Color(1.0, 0.84, 0.28), 46, 0.95, 6.4, 0.18)
	shards2.position = world_pos
	_vfx_root.add_child(shards2)


func spawn_boss_spore_storm_vfx(target_pos: Vector3) -> void:
	flash_screen(Color(0.88, 0.2, 0.34), 0.38)
	add_camera_shake(0.80)
	var crimson := _create_burst_particles(Color(0.95, 0.22, 0.38), 64, 1.05, 6.2, 0.22)
	crimson.position = target_pos + Vector3(0.0, 1.4, 0.0)
	_vfx_root.add_child(crimson)

	var emerald := _create_burst_particles(Color(0.28, 0.92, 0.56), 44, 1.1, 4.8, 0.18)
	emerald.position = target_pos + Vector3(0.0, 1.2, 0.0)
	_vfx_root.add_child(emerald)


func spawn_boss_defeat_vfx(world_pos: Vector3) -> void:
	flash_screen(Color(0.75, 1.0, 0.92), 0.46)
	add_camera_shake(0.75)
	var wisps := _create_burst_particles(Color(0.42, 1.0, 0.88), 72, 1.8, 3.6, 0.22)
	wisps.position = world_pos
	wisps.direction = Vector3(0.0, 1.0, 0.0)
	wisps.spread = 55.0
	wisps.gravity = Vector3(0.0, 2.8, 0.0)
	_vfx_root.add_child(wisps)


func _create_spark_particles(
	color: Color,
	amount: int,
	lifetime: float,
	grav: Vector3,
	extents: Vector3,
	size: float
) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 32.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.4
	p.gravity = grav
	p.scale_amount_min = 0.65
	p.scale_amount_max = 1.35

	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.9)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.5
	mesh.material = mat
	p.mesh = mesh
	return p


func _create_burst_particles(
	color: Color,
	amount: int,
	lifetime: float,
	speed: float,
	size: float
) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.88
	p.amount = amount
	p.lifetime = lifetime
	p.direction = Vector3(0.0, 0.3, 0.0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -2.5, 0.0)
	p.damping_min = 1.5
	p.damping_max = 3.0

	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.95)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	mesh.material = mat
	p.mesh = mesh
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


func _process(delta: float) -> void:
	_time += delta

	# Smooth dynamic battle camera + idle breathing sway + damped impact shake
	var idle_sway := Vector3(sin(_time * 0.65) * 0.14, cos(_time * 0.48) * 0.07, 0.0)
	var desired_pos := _camera_goal_pos + idle_sway
	camera.position = camera.position.lerp(desired_pos, clampf(delta * 5.2, 0.0, 1.0))
	_camera_curr_target = _camera_curr_target.lerp(_camera_goal_target, clampf(delta * 6.0, 0.0, 1.0))

	var shake_offset := Vector3.ZERO
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 2.1)
		var mag := _shake_trauma * _shake_trauma * 0.42
		shake_offset = Vector3(
			sin(_time * 58.0) * mag,
			cos(_time * 73.0) * mag * 0.8,
			0.0
		)
	camera.look_at(_camera_curr_target + shake_offset, Vector3.UP)

	# Flicker warm orange braziers & cycle pixel flames
	var flame_frame := int(_time * 8.5) % 4
	for i in range(_brazier_lights.size()):
		var l := _brazier_lights[i]
		var f := sin(_time * 11.0 + i * 2.1) * 0.35 + cos(_time * 19.0 + i * 1.3) * 0.18
		l.light_energy = 3.15 + f
		if i < _brazier_flames.size():
			_brazier_flames[i].frame = (flame_frame + i) % 4

	# Pulse glowing ancient altar runes
	if _altar_material != null:
		_altar_material.emission_energy_multiplier = 1.45 + sin(_time * 2.2) * 0.35

	# Decay screen flash uniform in HD-2D post shader
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.2)
	if _post_mat != null:
		_post_mat.set_shader_parameter("flash_color", Color(_flash_rgb.r, _flash_rgb.g, _flash_rgb.b, _flash_alpha))
