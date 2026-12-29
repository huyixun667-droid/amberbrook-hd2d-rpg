extends SceneTree

## Reproducible Scene Builder for Stage 4: ForestTrailScene.tscn
## Run with: godot --headless --script res://modules/forest/tools/build_forest_scene.gd
## Saves a complete, editor-inspectable res://modules/forest/ForestTrailScene.tscn

const OUT_SCENE_PATH := "res://modules/forest/ForestTrailScene.tscn"

var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 20260404
	var root := _build_scene()
	_set_owner_recursive(root, root)

	var packed := PackedScene.new()
	var pack_err := packed.pack(root)
	if pack_err != OK:
		push_error("Failed to pack ForestTrailScene: %s" % str(pack_err))
		quit(1)
		return

	var save_err := ResourceSaver.save(packed, OUT_SCENE_PATH)
	root.free()
	_tex_cache.clear()
	_mat_cache.clear()
	if save_err != OK:
		push_error("Failed to save %s: %s" % [OUT_SCENE_PATH, str(save_err)])
		quit(1)
		return

	print("SUCCESS: Built and saved %s" % OUT_SCENE_PATH)
	quit(0)


func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		# Do not override internal children of instanced scenes (like HD2DRenderRig)
		if child.scene_file_path != "":
			child.owner = owner_root
			continue
		child.owner = owner_root
		_set_owner_recursive(child, owner_root)


func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tex := load(path) as Texture2D
	if tex == null:
		push_error("Missing texture: %s" % path)
	_tex_cache[path] = tex
	return tex


func _make_pixel_mat(
	key: String,
	tex_path: String,
	uv_scale: Vector3 = Vector3.ONE,
	albedo_mod: Color = Color.WHITE,
	roughness: float = 0.88,
	alpha_scissor: bool = false,
	emissive_path: String = "",
	emissive_energy: float = 0.0,
	double_sided: bool = false
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _load_tex(tex_path)
	mat.albedo_color = albedo_mod
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = roughness
	mat.metallic = 0.0
	if alpha_scissor:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.45
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emissive_path != "":
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_texture = _load_tex(emissive_path)
		mat.emission = Color.WHITE
		mat.emission_energy_multiplier = emissive_energy
	_mat_cache[key] = mat
	return mat


func _make_flora_shader_mat(
	key: String,
	albedo_path: String,
	emissive_path: String,
	em_tint: Color,
	em_strength: float,
	pulse_speed: float,
	sway: float
) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://modules/rendering/bioluminescent_flora.gdshader")
	mat.set_shader_parameter("albedo_texture", _load_tex(albedo_path))
	mat.set_shader_parameter("emission_texture", _load_tex(emissive_path))
	mat.set_shader_parameter("use_emission_map", true)
	mat.set_shader_parameter("albedo_tint", Color(0.68, 0.76, 0.82, 1.0))
	mat.set_shader_parameter("emission_tint", em_tint)
	mat.set_shader_parameter("emission_strength", em_strength)
	mat.set_shader_parameter("pulse_speed", pulse_speed)
	mat.set_shader_parameter("pulse_min", 0.78)
	mat.set_shader_parameter("pulse_max", 1.18)
	mat.set_shader_parameter("sway_strength", sway)
	mat.set_shader_parameter("sway_speed", 1.35)
	mat.set_shader_parameter("rim_glow_strength", 0.25)
	_mat_cache[key] = mat
	return mat


func _build_scene() -> Node3D:
	var root := Node3D.new()
	root.name = "ForestTrailScene"
	root.set_script(load("res://modules/forest/scripts/ForestTrailScene.gd"))

	# 1. HD-2D Render Rig (Instanced from modules/rendering/)
	var rig_scene := load("res://modules/rendering/HD2DRenderRig.tscn") as PackedScene
	var rig := rig_scene.instantiate()
	rig.name = "HD2DRenderRig"
	root.add_child(rig)

	# 2. Main HD-2D Telephoto Diorama Camera
	var cam := Camera3D.new()
	cam.name = "MainCamera"
	cam.fov = 34.0
	cam.near = 0.2
	cam.far = 140.0
	cam.current = true
	cam.position = Vector3(0.0, 5.2, 31.4)
	root.add_child(cam)

	# 3. Lighting Hierarchy
	var lighting := Node3D.new()
	lighting.name = "Lighting"
	root.add_child(lighting)

	var moon_sun := DirectionalLight3D.new()
	moon_sun.name = "MoonlightKey"
	moon_sun.light_color = Color(0.56, 0.78, 1.0)
	moon_sun.light_energy = 0.52
	moon_sun.shadow_enabled = true
	moon_sun.shadow_bias = 0.04
	moon_sun.shadow_blur = 1.4
	moon_sun.rotation_degrees = Vector3(-42.0, -34.0, 0.0)
	lighting.add_child(moon_sun)

	var rim_fill := DirectionalLight3D.new()
	rim_fill.name = "ForestBounceFill"
	rim_fill.light_color = Color(0.18, 0.44, 0.48)
	rim_fill.light_energy = 0.20
	rim_fill.shadow_enabled = false
	rim_fill.rotation_degrees = Vector3(-28.0, 145.0, 0.0)
	lighting.add_child(rim_fill)

	var warm_lights := Node3D.new()
	warm_lights.name = "WarmLanternLights"
	lighting.add_child(warm_lights)

	var bio_lights := Node3D.new()
	bio_lights.name = "BioluminescentLights"
	lighting.add_child(bio_lights)

	# 4. Terrain, Stream, Trail & Bridge
	var env_node := Node3D.new()
	env_node.name = "Environment"
	root.add_child(env_node)

	_build_terrain_and_stream(env_node)
	_build_cobblestone_trail(env_node)
	_build_wooden_bridge(env_node, warm_lights)
	_build_south_entrance_arch(env_node, warm_lights)
	_build_north_altar_gate(env_node, warm_lights, bio_lights)
	_build_roadside_lanterns(env_node, warm_lights)
	_build_ancient_trees_and_boulders(env_node)
	_build_bioluminescent_flora(env_node, bio_lights)
	_build_mist_layers(env_node)
	_build_firefly_particles(env_node)

	# 5. Solid Boundary Collisions (Zero Wall-Clipping!)
	var bounds := StaticBody3D.new()
	bounds.name = "BoundaryCollisions"
	root.add_child(bounds)
	_build_boundary_collisions(bounds)

	# 6. Spawn Markers & Transition Triggers
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	root.add_child(spawns)

	var spawn_town := Marker3D.new()
	spawn_town.name = "SpawnFromTown"
	spawn_town.position = Vector3(0.0, 0.05, 22.8)
	spawns.add_child(spawn_town)

	var spawn_altar := Marker3D.new()
	spawn_altar.name = "SpawnFromAltar"
	spawn_altar.position = Vector3(0.0, 0.05, -20.5)
	spawns.add_child(spawn_altar)

	var triggers := Node3D.new()
	triggers.name = "Triggers"
	root.add_child(triggers)

	_add_trigger_area(triggers, "ExitToTownArea", Vector3(0.0, 1.2, 26.8), Vector3(5.6, 2.6, 2.2))
	_add_trigger_area(triggers, "EnterBossAltarArea", Vector3(0.0, 1.4, -23.8), Vector3(6.8, 3.0, 2.6))

	# 7. Temporary Controllable Pixel Traveler (seamless swap on merge)
	var traveler := _build_temp_traveler()
	traveler.position = Vector3(0.0, 0.06, 22.8)
	root.add_child(traveler)

	# 8. Original Mystic Forest BGM Player
	var bgm := AudioStreamPlayer.new()
	bgm.name = "ForestBGMPlayer"
	var wav_stream := load("res://modules/forest/assets/audio/forest_mystic_bgm.wav")
	if wav_stream is AudioStreamWAV:
		wav_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav_stream.loop_begin = 0
		wav_stream.loop_end = int(44100 * 32.0)
	bgm.stream = wav_stream
	bgm.volume_db = -6.0
	bgm.autoplay = false
	root.add_child(bgm)

	# 9. Minimal Atmospheric Zone Banner UI (above post-process layer = 20)
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "UI"
	ui_layer.layer = 20
	root.add_child(ui_layer)

	var banner := PanelContainer.new()
	banner.name = "ZoneBanner"
	banner.position = Vector2(24, 20)
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.04, 0.08, 0.12, 0.58)
	panel_sb.border_color = Color(0.45, 0.86, 0.92, 0.45)
	panel_sb.set_border_width_all(1)
	panel_sb.set_corner_radius_all(4)
	panel_sb.content_margin_left = 14
	panel_sb.content_margin_right = 14
	panel_sb.content_margin_top = 6
	panel_sb.content_margin_bottom = 6
	banner.add_theme_stylebox_override("panel", panel_sb)
	ui_layer.add_child(banner)

	var z_lbl := Label.new()
	z_lbl.name = "ZoneLabel"
	z_lbl.text = "Misty Forest Entrance"
	z_lbl.add_theme_color_override("font_color", Color(0.88, 0.96, 0.98, 0.95))
	z_lbl.add_theme_font_size_override("font_size", 16)
	banner.add_child(z_lbl)

	return root


func _add_trigger_area(parent: Node, area_name: String, pos: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.name = area_name
	area.position = pos
	area.monitoring = true
	area.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	area.add_child(cs)
	parent.add_child(area)


func _add_static_box(parent: Node, node_name: String, pos: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	cs.name = node_name
	cs.position = pos
	cs.rotation_degrees = rot_deg
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	parent.add_child(cs)


func _add_mesh_box(
	parent: Node,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_omni_light(parent: Node, light_name: String, pos: Vector3, col: Color, energy: float, light_range: float, atten: float = 1.65) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = light_name
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = atten
	l.shadow_enabled = false
	parent.add_child(l)
	return l


func _build_terrain_and_stream(parent: Node3D) -> void:
	var terrain := Node3D.new()
	terrain.name = "TerrainAndStream"
	parent.add_child(terrain)

	var floor_mat := _make_pixel_mat(
		"forest_floor",
		"res://modules/forest/assets/textures/ground_forest_floor.png",
		Vector3(16.0, 8.0, 1.0),
		Color(0.92, 0.98, 0.95),
		0.94
	)
	var bank_mat := _make_pixel_mat(
		"stream_bank",
		"res://modules/forest/assets/textures/stone_mossy.png",
		Vector3(14.0, 1.5, 1.0),
		Color(0.68, 0.82, 0.80),
		0.88
	)
	var bed_mat := _make_pixel_mat(
		"stream_bed",
		"res://modules/forest/assets/textures/stone_mossy.png",
		Vector3(14.0, 3.0, 1.0),
		Color(0.24, 0.42, 0.48),
		0.92
	)

	# Split terrain into 3 zone slabs so WebGL2/gl_compatibility 8-light-per-mesh budget
	# gives every zone (Entrance, North Trail, Altar Glade) full crisp local lighting!
	_add_mesh_box(terrain, "SouthForestFloor", Vector3(64.0, 1.0, 34.0), Vector3(0.0, -0.5, 21.1), floor_mat, Vector3.ZERO, false)
	_add_mesh_box(terrain, "NorthTrailFloor", Vector3(64.0, 1.0, 11.0), Vector3(0.0, -0.5, -9.6), floor_mat, Vector3.ZERO, false)
	_add_mesh_box(terrain, "AltarGladeFloor", Vector3(64.0, 1.0, 27.0), Vector3(0.0, -0.5, -28.6), floor_mat, Vector3.ZERO, false)

	# Recessed carved riverbed under stream (Z = -4.8 to +4.8)
	_add_mesh_box(terrain, "StreamBed", Vector3(64.0, 0.4, 9.6), Vector3(0.0, -0.92, 0.0), bed_mat, Vector3.ZERO, false)
	# Sloped mossy stone embankments on south & north sides of stream
	_add_mesh_box(terrain, "SouthEmbankment", Vector3(64.0, 0.95, 1.15), Vector3(0.0, -0.42, 4.15), bank_mat, Vector3(-24.0, 0.0, 0.0), false)
	_add_mesh_box(terrain, "NorthEmbankment", Vector3(64.0, 0.95, 1.15), Vector3(0.0, -0.42, -4.15), bank_mat, Vector3(24.0, 0.0, 0.0), false)

	# HD-2D Animated Reflective Water Stream Surface
	var water_mi := MeshInstance3D.new()
	water_mi.name = "GlowingForestStream"
	var water_plane := PlaneMesh.new()
	water_plane.size = Vector2(60.0, 8.4)
	water_plane.subdivide_width = 72
	water_plane.subdivide_depth = 16
	water_mi.mesh = water_plane
	water_mi.position = Vector3(0.0, -0.15, 0.0)
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var water_mat := ShaderMaterial.new()
	water_mat.shader = load("res://modules/rendering/hd2d_water.gdshader")
	water_mat.set_shader_parameter("deep_color", Color(0.015, 0.065, 0.115, 0.94))
	water_mat.set_shader_parameter("shallow_color", Color(0.045, 0.24, 0.32, 0.86))
	water_mat.set_shader_parameter("reflection_tint", Color(0.22, 0.62, 0.78, 1.0))
	water_mat.set_shader_parameter("warm_glint_color", Color(1.0, 0.66, 0.24, 1.0))
	water_mat.set_shader_parameter("bio_glint_color", Color(0.18, 0.88, 0.95, 1.0))
	water_mat.set_shader_parameter("foam_color", Color(0.66, 0.90, 0.96, 0.92))
	water_mat.set_shader_parameter("shore_foam_width", 0.14)
	water_mat.set_shader_parameter("glint_intensity", 0.85)
	water_mat.set_shader_parameter("normal_strength", 0.72)
	water_mi.material_override = water_mat
	terrain.add_child(water_mi)

	# Ground walk collision slabs
	var ground_col := StaticBody3D.new()
	ground_col.name = "GroundColliders"
	terrain.add_child(ground_col)
	_add_static_box(ground_col, "SouthGroundCol", Vector3(0.0, -0.5, 21.1), Vector3(64.0, 1.0, 34.0))
	_add_static_box(ground_col, "NorthGroundCol", Vector3(0.0, -0.5, -23.1), Vector3(64.0, 1.0, 38.0))


func _build_cobblestone_trail(parent: Node3D) -> void:
	var trail := Node3D.new()
	trail.name = "CobblestoneTrail"
	parent.add_child(trail)

	var cobble_mat := _make_pixel_mat(
		"moss_cobble",
		"res://modules/forest/assets/textures/ground_moss_cobble.png",
		Vector3(2.2, 2.2, 1.0),
		Color(0.95, 0.98, 1.0),
		0.86
	)
	var plaza_mat := _make_pixel_mat(
		"moss_cobble_plaza",
		"res://modules/forest/assets/textures/ground_moss_cobble.png",
		Vector3(5.2, 5.2, 1.0),
		Color(0.88, 0.94, 1.0),
		0.84
	)

	# Winding South trail flagstones from Z = +27.5 to +4.6
	var south_pts := [
		Vector3(0.0, 0.025, 25.8),
		Vector3(0.18, 0.025, 22.0),
		Vector3(0.45, 0.025, 18.2),
		Vector3(0.28, 0.025, 14.4),
		Vector3(-0.12, 0.025, 10.6),
		Vector3(-0.08, 0.025, 6.8),
	]
	for i in range(south_pts.size()):
		var p: Vector3 = south_pts[i]
		var yaw := 0.0
		if i < south_pts.size() - 1:
			var d: Vector3 = south_pts[i + 1] - p
			yaw = rad_to_deg(atan2(d.x, -d.z))
		_add_mesh_box(trail, "SouthRoad_%d" % i, Vector3(4.2, 0.05, 4.3), p, cobble_mat, Vector3(0.0, -yaw * 0.45, 0.0), false)

	# Winding North trail flagstones from Z = -4.6 to -15.5
	var north_pts := [
		Vector3(0.0, 0.025, -6.6),
		Vector3(-0.22, 0.025, -10.4),
		Vector3(-0.08, 0.025, -14.2),
	]
	for i in range(north_pts.size()):
		_add_mesh_box(trail, "NorthRoad_%d" % i, Vector3(4.3, 0.05, 4.4), north_pts[i], cobble_mat, Vector3.ZERO, false)

	# Circular Ancient Altar Clearing Plaza (centered at Z = -20.8)
	var plaza := MeshInstance3D.new()
	plaza.name = "AltarStonePlaza"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 6.8
	cyl.bottom_radius = 7.1
	cyl.height = 0.08
	cyl.radial_segments = 16
	plaza.mesh = cyl
	plaza.material_override = plaza_mat
	plaza.position = Vector3(0.0, 0.02, -20.6)
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.add_child(plaza)

	# Carved stone border ring around plaza edge
	var rim_mat := _make_pixel_mat(
		"plaza_rim",
		"res://modules/forest/assets/textures/stone_mossy.png",
		Vector3(1.5, 0.5, 1.0),
		Color(0.84, 0.90, 0.96),
		0.84
	)
	for i in range(14):
		var a := float(i) / 14.0 * TAU
		var rx := cos(a) * 6.85
		var rz := -20.6 + sin(a) * 6.85
		# Leave south entrance opening & north altar stair opening clear
		if absf(rx) < 2.5 and rz > -15.2:
			continue
		if absf(rx) < 3.4 and rz < -25.0:
			continue
		_add_mesh_box(trail, "PlazaCurb_%d" % i, Vector3(2.4, 0.24, 0.65), Vector3(rx, 0.11, rz), rim_mat, Vector3(0.0, -rad_to_deg(a) + 90.0, 0.0))


func _build_wooden_bridge(parent: Node3D, warm_lights: Node3D) -> void:
	var bridge := Node3D.new()
	bridge.name = "GlowingStreamBridge"
	parent.add_child(bridge)

	var plank_mat := _make_pixel_mat(
		"wood_planks",
		"res://modules/forest/assets/textures/wood_bridge_planks.png",
		Vector3(1.6, 1.4, 1.0),
		Color(1.0, 0.95, 0.90),
		0.82
	)
	var post_mat := _make_pixel_mat(
		"wood_posts",
		"res://modules/forest/assets/textures/bark_ancient_tree.png",
		Vector3(1.0, 1.5, 1.0),
		Color(0.86, 0.72, 0.58),
		0.85
	)
	var lantern_core_mat := StandardMaterial3D.new()
	lantern_core_mat.albedo_color = Color(1.0, 0.84, 0.44)
	lantern_core_mat.emission_enabled = true
	lantern_core_mat.emission = Color(1.0, 0.62, 0.20)
	lantern_core_mat.emission_energy_multiplier = 2.6

	# Gently arched 3-segment wooden deck spanning Z = +4.6 to -4.6
	_add_mesh_box(bridge, "DeckSouthRamp", Vector3(4.1, 0.22, 3.0), Vector3(0.0, 0.07, 3.15), plank_mat, Vector3(4.8, 0.0, 0.0))
	_add_mesh_box(bridge, "DeckCenter", Vector3(4.1, 0.24, 3.5), Vector3(0.0, 0.19, 0.0), plank_mat, Vector3.ZERO)
	_add_mesh_box(bridge, "DeckNorthRamp", Vector3(4.1, 0.22, 3.0), Vector3(0.0, 0.07, -3.15), plank_mat, Vector3(-4.8, 0.0, 0.0))

	# Under-bridge wooden support pilings seated into the riverbed
	for sx in [-1.85, 1.85]:
		for sz in [-2.6, 0.0, 2.6]:
			_add_mesh_box(bridge, "Piling_%d_%d" % [int(sx * 10), int(sz * 10)], Vector3(0.28, 1.4, 0.28), Vector3(sx, -0.45, sz), post_mat)

	# Side Railings, Posts & 4 Glowing Bridge Lanterns
	for side_x in [-1.95, 1.95]:
		# Longitudinal side beams & upper handrails
		_add_mesh_box(bridge, "RailTop_%d" % int(side_x * 10), Vector3(0.14, 0.12, 8.8), Vector3(side_x, 1.02, 0.0), post_mat)
		_add_mesh_box(bridge, "RailMid_%d" % int(side_x * 10), Vector3(0.11, 0.10, 8.8), Vector3(side_x, 0.62, 0.0), post_mat)

		for pz in [-4.1, -2.0, 0.0, 2.0, 4.1]:
			var deck_y := 0.24 if absf(pz) < 1.8 else (0.17 if absf(pz) < 3.0 else 0.05)
			var is_lantern_post := (absf(pz) > 3.5 or absf(pz) < 0.2)
			var post_h := 1.45 if is_lantern_post else 1.05
			_add_mesh_box(bridge, "Post_%d_%d" % [int(side_x * 10), int(pz * 10)], Vector3(0.22, post_h, 0.22), Vector3(side_x, deck_y + post_h * 0.5, pz), post_mat)

			if is_lantern_post:
				var ly := deck_y + post_h + 0.18
				_add_mesh_box(bridge, "BridgeLanternGlow_%d_%d" % [int(side_x * 10), int(pz * 10)], Vector3(0.24, 0.28, 0.24), Vector3(side_x, ly, pz), lantern_core_mat, Vector3.ZERO, false)
				_add_mesh_box(bridge, "BridgeLanternCap_%d_%d" % [int(side_x * 10), int(pz * 10)], Vector3(0.36, 0.10, 0.36), Vector3(side_x, ly + 0.18, pz), post_mat)

	# Warm glowing bridge lights (consolidated to 2 crisp warm pools for WebGL2 8-light budget!)
	_add_omni_light(warm_lights, "BridgeLightCenterW", Vector3(-1.95, 2.05, 0.2), Color(1.0, 0.64, 0.24), 2.35, 11.5, 1.45)
	_add_omni_light(warm_lights, "BridgeLightCenterE", Vector3(1.95, 2.05, -0.2), Color(1.0, 0.64, 0.24), 2.35, 11.5, 1.45)

	# Smooth walkable bridge deck + railing colliders
	var bcol := StaticBody3D.new()
	bcol.name = "BridgeColliders"
	bridge.add_child(bcol)
	_add_static_box(bcol, "DeckSouthCol", Vector3(0.0, 0.07, 3.15), Vector3(4.1, 0.22, 3.1), Vector3(4.8, 0.0, 0.0))
	_add_static_box(bcol, "DeckCenterCol", Vector3(0.0, 0.19, 0.0), Vector3(4.1, 0.24, 3.5))
	_add_static_box(bcol, "DeckNorthCol", Vector3(0.0, 0.07, -3.15), Vector3(4.1, 0.22, 3.1), Vector3(-4.8, 0.0, 0.0))
	_add_static_box(bcol, "BridgeRailWestCol", Vector3(-2.05, 1.2, 0.0), Vector3(0.35, 2.4, 9.2))
	_add_static_box(bcol, "BridgeRailEastCol", Vector3(2.05, 1.2, 0.0), Vector3(0.35, 2.4, 9.2))


func _build_south_entrance_arch(parent: Node3D, warm_lights: Node3D) -> void:
	var arch := Node3D.new()
	arch.name = "SouthTownArchway"
	arch.position = Vector3(0.0, 0.0, 25.4)
	parent.add_child(arch)

	var stone_mat := _make_pixel_mat(
		"arch_stone",
		"res://modules/forest/assets/textures/stone_mossy.png",
		Vector3(1.5, 1.5, 1.0),
		Color(0.90, 0.94, 0.96),
		0.86
	)
	var wood_mat := _make_pixel_mat(
		"arch_wood",
		"res://modules/forest/assets/textures/bark_ancient_tree.png",
		Vector3(1.2, 2.0, 1.0),
		Color(0.84, 0.64, 0.48),
		0.84
	)

	# Twin Stone Plinths & Tall Timber Torii/Woodland Arch Pillars
	for sx in [-2.85, 2.85]:
		_add_mesh_box(arch, "Plinth_%d" % int(sx * 10), Vector3(1.05, 0.9, 1.05), Vector3(sx, 0.45, 0.0), stone_mat)
		_add_mesh_box(arch, "Pillar_%d" % int(sx * 10), Vector3(0.52, 4.6, 0.52), Vector3(sx, 2.75, 0.0), wood_mat)

	# Ornate Dual Crossbeams & Mossy Cap Roof
	_add_mesh_box(arch, "LowerBeam", Vector3(6.8, 0.32, 0.42), Vector3(0.0, 4.15, 0.0), wood_mat)
	_add_mesh_box(arch, "UpperLintel", Vector3(7.8, 0.44, 0.68), Vector3(0.0, 4.95, 0.0), wood_mat)
	_add_mesh_box(arch, "MossRoofCap", Vector3(8.2, 0.24, 0.92), Vector3(0.0, 5.25, 0.0), stone_mat)

	# Wooden Nameplate Plaque in Center
	var plaque_mat := _make_pixel_mat(
		"arch_plaque",
		"res://modules/forest/assets/textures/altar_rune_stone.png",
		Vector3(1.0, 1.0, 1.0),
		Color(0.95, 0.98, 1.0),
		0.7,
		false,
		"res://modules/forest/assets/textures/altar_rune_stone_emissive.png",
		2.2
	)
	_add_mesh_box(arch, "CenterPlaque", Vector3(1.1, 0.72, 0.16), Vector3(0.0, 4.55, 0.0), plaque_mat)

	# Flanking Stone Lanterns right inside South Archway (single warm entry pool to save WebGL2 light slots)
	_build_stone_lantern(arch, "EntryLanternW", Vector3(-3.3, 0.0, -1.6), warm_lights, Vector3(-3.3, 1.85, 23.8), 2.2, 10.0)
	_build_stone_lantern(arch, "EntryLanternE", Vector3(3.3, 0.0, -1.6), null, Vector3.ZERO, 0.0, 0.0)

	# Solid Pillar Colliders
	var col := StaticBody3D.new()
	col.name = "ArchColliders"
	arch.add_child(col)
	_add_static_box(col, "ArchPillarW", Vector3(-2.85, 2.5, 0.0), Vector3(1.15, 5.0, 1.15))
	_add_static_box(col, "ArchPillarE", Vector3(2.85, 2.5, 0.0), Vector3(1.15, 5.0, 1.15))


func _build_north_altar_gate(parent: Node3D, warm_lights: Node3D, bio_lights: Node3D) -> void:
	var altar := Node3D.new()
	altar.name = "AncientAltarGate"
	altar.position = Vector3(0.0, 0.0, -26.8)
	parent.add_child(altar)

	var stone_mat := _make_pixel_mat(
		"altar_base_stone",
		"res://modules/forest/assets/textures/stone_mossy.png",
		Vector3(2.4, 1.2, 1.0),
		Color(0.82, 0.88, 0.96),
		0.84
	)
	var rune_mat := _make_pixel_mat(
		"altar_rune_mat",
		"res://modules/forest/assets/textures/altar_rune_stone.png",
		Vector3(1.0, 2.5, 1.0),
		Color(0.86, 0.90, 0.96),
		0.76,
		false,
		"res://modules/forest/assets/textures/altar_rune_stone_emissive.png",
		2.2
	)
	var rune_lintel_mat := _make_pixel_mat(
		"altar_rune_lintel",
		"res://modules/forest/assets/textures/altar_rune_stone.png",
		Vector3(2.5, 0.8, 1.0),
		Color(0.86, 0.90, 0.96),
		0.76,
		false,
		"res://modules/forest/assets/textures/altar_rune_stone_emissive.png",
		2.0
	)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.78, 0.34)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.50, 0.12)
	flame_mat.emission_energy_multiplier = 3.1

	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color(0.50, 0.96, 1.0)
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.22, 0.88, 1.0)
	crystal_mat.emission_energy_multiplier = 2.8

	# Stepped Stone Dais (3 broad mossy tiers)
	_add_mesh_box(altar, "DaisTier1", Vector3(11.6, 0.24, 5.8), Vector3(0.0, 0.12, 0.8), stone_mat)
	_add_mesh_box(altar, "DaisTier2", Vector3(9.4, 0.24, 4.4), Vector3(0.0, 0.36, 0.35), stone_mat)
	_add_mesh_box(altar, "DaisTier3", Vector3(7.6, 0.22, 3.2), Vector3(0.0, 0.58, -0.1), stone_mat)

	# Monumental Twin Carved Rune Monolith Gate Pillars
	for sx in [-2.65, 2.65]:
		_add_mesh_box(altar, "AltarBase_%d" % int(sx * 10), Vector3(1.85, 1.1, 1.85), Vector3(sx, 1.15, -0.2), stone_mat)
		_add_mesh_box(altar, "AltarPillar_%d" % int(sx * 10), Vector3(1.32, 5.6, 1.32), Vector3(sx, 4.4, -0.2), rune_mat)
		_add_mesh_box(altar, "AltarCap_%d" % int(sx * 10), Vector3(1.75, 0.55, 1.75), Vector3(sx, 7.35, -0.2), stone_mat)

	# Grand Ancient Archway Lintel & Floating Spirit Keystone Crystal
	_add_mesh_box(altar, "AltarLintelLower", Vector3(7.6, 0.85, 1.55), Vector3(0.0, 7.85, -0.2), rune_lintel_mat)
	_add_mesh_box(altar, "AltarLintelCrown", Vector3(8.8, 0.55, 1.9), Vector3(0.0, 8.5, -0.2), stone_mat)

	var keystone := MeshInstance3D.new()
	keystone.name = "SpiritKeystone"
	var prism := PrismMesh.new()
	prism.size = Vector3(1.0, 1.5, 1.0)
	keystone.mesh = prism
	keystone.material_override = crystal_mat
	keystone.position = Vector3(0.0, 6.55, -0.15)
	keystone.rotation_degrees = Vector3(180.0, 45.0, 0.0)
	altar.add_child(keystone)

	# Ethereal Swirling Spirit Portal Veil inside Gate Archway
	var veil := MeshInstance3D.new()
	veil.name = "AltarPortalVeil"
	var vquad := QuadMesh.new()
	vquad.size = Vector2(4.2, 6.4)
	veil.mesh = vquad
	veil.position = Vector3(0.0, 3.85, -0.2)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var portal_mat := ShaderMaterial.new()
	portal_mat.shader = load("res://modules/forest/shaders/altar_portal.gdshader")
	portal_mat.set_shader_parameter("core_color", Color(0.28, 0.94, 1.0, 1.0))
	portal_mat.set_shader_parameter("rim_color", Color(1.0, 0.78, 0.34, 1.0))
	portal_mat.set_shader_parameter("intensity", 1.75)
	veil.material_override = portal_mat
	altar.add_child(veil)

	# Flanking Fire Braziers on Altar Steps (dramatic warm vs cool contrast!)
	for bx in [-4.5, 4.5]:
		_add_mesh_box(altar, "BrazierPedestal_%d" % int(bx * 10), Vector3(0.95, 1.35, 0.95), Vector3(bx, 0.85, 2.45), stone_mat)
		_add_mesh_box(altar, "BrazierBowl_%d" % int(bx * 10), Vector3(1.15, 0.35, 1.15), Vector3(bx, 1.65, 2.45), stone_mat)
		var flame := MeshInstance3D.new()
		flame.name = "BrazierFlame_%d" % int(bx * 10)
		var sp := SphereMesh.new()
		sp.radius = 0.36
		sp.height = 0.84
		flame.mesh = sp
		flame.material_override = flame_mat
		flame.position = Vector3(bx, 2.02, 2.45)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		altar.add_child(flame)
		_add_omni_light(warm_lights, "AltarBrazierLight_%d" % int(bx * 10), Vector3(bx, 2.55, -24.1), Color(1.0, 0.56, 0.16), 4.2, 16.0, 1.35)

	# Outer Ring of Standing Ancient Rune Obelisks Framing the Sacred Glade
	var obelisk_coords := [
		Vector3(-6.4, 0.0, 4.8),
		Vector3(6.4, 0.0, 4.8),
		Vector3(-7.4, 0.0, 8.8),
		Vector3(7.4, 0.0, 8.8),
	]
	for i in range(obelisk_coords.size()):
		var op: Vector3 = obelisk_coords[i]
		var lean := 5.0 if op.x < 0.0 else -5.0
		_add_mesh_box(altar, "RuneObelisk_%d" % i, Vector3(0.85, 3.6, 0.85), op + Vector3(0.0, 1.7, 0.0), rune_mat, Vector3(0.0, float(i) * 18.0, lean))

	# Cool Mystic Portal & Plaza Hero Lights
	_add_omni_light(bio_lights, "AltarPortalGlow", Vector3(0.0, 3.8, -24.6), Color(0.24, 0.90, 1.0), 4.2, 18.0, 1.35)
	_add_omni_light(bio_lights, "AltarPlazaFill", Vector3(0.0, 3.2, -18.8), Color(0.32, 0.68, 0.92), 1.65, 14.0, 1.55)

	# Solid Colliders for Altar Pillars, Braziers, and Back Gate Wall
	var acol := StaticBody3D.new()
	acol.name = "AltarColliders"
	altar.add_child(acol)
	_add_static_box(acol, "AltarPillarWCol", Vector3(-2.65, 3.5, -0.2), Vector3(1.9, 7.0, 1.9))
	_add_static_box(acol, "AltarPillarECol", Vector3(2.65, 3.5, -0.2), Vector3(1.9, 7.0, 1.9))
	_add_static_box(acol, "BrazierWCol", Vector3(-4.5, 1.2, 2.45), Vector3(1.2, 2.4, 1.2))
	_add_static_box(acol, "BrazierECol", Vector3(4.5, 1.2, 2.45), Vector3(1.2, 2.4, 1.2))
	_add_static_box(acol, "AltarGateBackWall", Vector3(0.0, 3.0, 0.8), Vector3(12.0, 6.0, 1.2))


func _build_stone_lantern(
	parent: Node3D,
	lname: String,
	local_pos: Vector3,
	warm_lights: Node3D,
	world_light_pos: Vector3,
	energy: float,
	lrange: float
) -> void:
	var lnode := Node3D.new()
	lnode.name = lname
	lnode.position = local_pos
	parent.add_child(lnode)

	var stone_mat := _make_pixel_mat(
		"lantern_stone",
		"res://modules/forest/assets/textures/stone_mossy.png",
		Vector3(1.0, 1.0, 1.0),
		Color(0.84, 0.88, 0.92),
		0.86
	)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.86, 0.50)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.58, 0.18)
	glow_mat.emission_energy_multiplier = 2.8

	_add_mesh_box(lnode, "Base", Vector3(0.66, 0.26, 0.66), Vector3(0.0, 0.13, 0.0), stone_mat)
	_add_mesh_box(lnode, "Shaft", Vector3(0.32, 0.96, 0.32), Vector3(0.0, 0.72, 0.0), stone_mat)
	_add_mesh_box(lnode, "Platform", Vector3(0.62, 0.14, 0.62), Vector3(0.0, 1.26, 0.0), stone_mat)
	_add_mesh_box(lnode, "GlowCore", Vector3(0.34, 0.38, 0.34), Vector3(0.0, 1.52, 0.0), glow_mat, Vector3.ZERO, false)
	_add_mesh_box(lnode, "Roof", Vector3(0.84, 0.22, 0.84), Vector3(0.0, 1.80, 0.0), stone_mat)
	_add_mesh_box(lnode, "Finial", Vector3(0.24, 0.20, 0.24), Vector3(0.0, 2.00, 0.0), stone_mat)

	var col := StaticBody3D.new()
	col.name = "Col"
	lnode.add_child(col)
	_add_static_box(col, "Box", Vector3(0.0, 1.0, 0.0), Vector3(0.72, 2.0, 0.72))

	if warm_lights != null and energy > 0.0:
		_add_omni_light(warm_lights, "%sLight" % lname, world_light_pos, Color(1.0, 0.62, 0.24), energy, lrange, 1.5)


func _build_roadside_lanterns(parent: Node3D, warm_lights: Node3D) -> void:
	var group := Node3D.new()
	group.name = "RoadsideLanterns"
	parent.add_child(group)

	var coords := [
		Vector3(-2.95, 0.0, 18.0),
		Vector3(3.15, 0.0, 13.0),
		Vector3(-2.85, 0.0, 7.6),
		Vector3(2.95, 0.0, -7.8),
		Vector3(-3.05, 0.0, -13.6),
		Vector3(5.2, 0.0, -18.2),
		Vector3(-5.2, 0.0, -18.2),
	]
	for i in range(coords.size()):
		var p: Vector3 = coords[i]
		# Keep lights curated to fit WebGL2/gl_compatibility per-mesh light budget cleanly
		var give_light := i in [0, 1, 3, 5, 6]
		_build_stone_lantern(group, "StoneLantern_%d" % i, p, warm_lights if give_light else null, p + Vector3(0.0, 1.85, 0.0), 2.35, 11.5)


func _build_ancient_trees_and_boulders(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "TreesAndBoulders"
	parent.add_child(group)

	var bark_mat := _make_pixel_mat(
		"tree_bark",
		"res://modules/forest/assets/textures/bark_ancient_tree.png",
		Vector3(1.5, 2.2, 1.0),
		Color(0.86, 0.88, 0.90),
		0.92
	)
	var canopy_mat_a := _make_pixel_mat(
		"canopy_a",
		"res://modules/forest/assets/textures/foliage_canopy.png",
		Vector3.ONE,
		Color(0.76, 0.96, 0.86),
		0.86,
		true,
		"",
		0.0,
		true
	)
	var canopy_mat_b := _make_pixel_mat(
		"canopy_b",
		"res://modules/forest/assets/textures/foliage_canopy.png",
		Vector3.ONE,
		Color(0.56, 0.82, 0.78),
		0.88,
		true,
		"",
		0.0,
		true
	)
	var boulder_mat := _make_pixel_mat(
		"mossy_boulder",
		"res://modules/forest/assets/textures/stone_mossy.png",
		Vector3(1.4, 1.4, 1.0),
		Color(0.86, 0.92, 0.94),
		0.88
	)

	# Hand-composed forest tree placements framing every vista (plus dense outer woodland backdrop!)
	var tree_specs := [
		# South Entrance framing foreground & midground
		Vector4(-5.4, 24.5, 1.25, 0.0), Vector4(5.6, 24.2, 1.32, 0.0),
		Vector4(-8.2, 22.0, 1.45, 0.0), Vector4(8.4, 21.6, 1.40, 0.0),
		Vector4(-5.2, 19.6, 1.18, 0.0), Vector4(5.4, 18.8, 1.22, 0.0),
		Vector4(-9.0, 17.5, 1.50, 0.0), Vector4(9.2, 16.8, 1.48, 0.0),
		Vector4(-5.4, 14.8, 1.28, 0.0), Vector4(5.3, 14.2, 1.20, 0.0),
		Vector4(-8.4, 12.2, 1.38, 0.0), Vector4(8.2, 11.4, 1.42, 0.0),
		Vector4(-5.6, 9.6, 1.25, 0.0), Vector4(8.4, 10.6, 1.30, 0.0),

		# Stream Banks (framing the bridge & luminescent river without blocking camera view!)
		Vector4(-7.2, 6.2, 1.35, 0.0), Vector4(9.8, 6.8, 1.32, 0.0),
		Vector4(-11.2, 6.4, 1.55, 0.0), Vector4(13.2, 6.2, 1.52, 0.0),
		Vector4(-15.0, 5.8, 1.45, 0.0), Vector4(16.5, 5.8, 1.45, 0.0),
		Vector4(-6.4, -5.6, 1.38, 0.0), Vector4(6.2, -5.8, 1.34, 0.0),
		Vector4(-10.4, -5.8, 1.58, 0.0), Vector4(10.6, -5.6, 1.54, 0.0),
		Vector4(-14.5, -5.5, 1.50, 0.0), Vector4(14.5, -5.4, 1.50, 0.0),

		# North Trail leading to Sacred Glade
		Vector4(-5.4, -9.8, 1.24, 0.0), Vector4(5.5, -10.2, 1.28, 0.0),
		Vector4(-8.8, -11.8, 1.48, 0.0), Vector4(8.8, -12.4, 1.46, 0.0),
		Vector4(-6.2, -14.8, 1.30, 0.0), Vector4(6.2, -15.2, 1.32, 0.0),

		# Cathedral Ring framing the Ancient Forest Spirit Altar Gate
		Vector4(-9.6, -18.5, 1.55, 0.0), Vector4(9.6, -18.5, 1.55, 0.0),
		Vector4(-10.4, -23.0, 1.65, 0.0), Vector4(10.4, -23.0, 1.65, 0.0),
		Vector4(-8.6, -27.2, 1.60, 0.0), Vector4(8.6, -27.2, 1.60, 0.0),
		Vector4(-5.6, -30.5, 1.72, 0.0), Vector4(5.6, -30.5, 1.72, 0.0),
		Vector4(0.0, -32.2, 1.85, 0.0),
		Vector4(-12.5, -28.0, 1.70, 0.0), Vector4(12.5, -28.0, 1.70, 0.0),
	]

	# Extra outer dense forest backdrop trees
	for i in range(28):
		var side := -1.0 if (i % 2 == 0) else 1.0
		var tx := side * _rng.randf_range(11.5, 19.5)
		var tz := _rng.randf_range(-33.0, 27.0)
		if absf(tz) < 5.0:
			continue
		tree_specs.append(Vector4(tx, tz, _rng.randf_range(1.25, 1.75), 0.0))

	for i in range(tree_specs.size()):
		var spec: Vector4 = tree_specs[i]
		_spawn_ancient_tree(group, "AncientTree_%d" % i, Vector3(spec.x, 0.0, spec.y), spec.z, bark_mat, canopy_mat_a if i % 2 == 0 else canopy_mat_b)

	# Sculpted Mossy Boulders along Trail, Stream Banks & Glade
	var boulders := [
		Vector4(-3.6, 21.0, 0.95, 0.0), Vector4(3.8, 16.4, 1.15, 0.0),
		Vector4(-4.1, 11.4, 1.25, 0.0), Vector4(3.6, 6.2, 0.95, 0.0),
		Vector4(-4.6, 4.7, 1.15, 0.0), Vector4(4.8, 4.8, 1.25, 0.0),
		Vector4(-4.9, -4.8, 1.20, 0.0), Vector4(4.7, -4.6, 1.10, 0.0),
		Vector4(-8.2, 3.9, 1.45, 0.0), Vector4(8.4, -3.9, 1.50, 0.0),
		Vector4(-3.9, -11.2, 1.05, 0.0), Vector4(4.1, -12.6, 1.15, 0.0),
		Vector4(-7.5, -20.6, 1.35, 0.0), Vector4(7.6, -21.2, 1.30, 0.0),
		# Partially submerged mossy river stones inside stream!
		Vector4(-5.8, 0.8, 0.85, -0.35), Vector4(6.2, -1.2, 0.95, -0.32),
		Vector4(-9.2, -0.9, 1.10, -0.28), Vector4(9.5, 1.4, 1.05, -0.30),
	]
	for i in range(boulders.size()):
		var b: Vector4 = boulders[i]
		var bmi := MeshInstance3D.new()
		bmi.name = "MossyBoulder_%d" % i
		var sph := SphereMesh.new()
		sph.radius = 0.72 * b.z
		sph.height = 1.05 * b.z
		sph.radial_segments = 10
		sph.rings = 6
		bmi.mesh = sph
		bmi.material_override = boulder_mat
		bmi.position = Vector3(b.x, b.w + 0.28 * b.z, b.y)
		bmi.scale = Vector3(_rng.randf_range(0.95, 1.35), _rng.randf_range(0.62, 0.88), _rng.randf_range(0.9, 1.25))
		bmi.rotation_degrees = Vector3(_rng.randf_range(-8.0, 8.0), _rng.randf_range(0.0, 360.0), _rng.randf_range(-8.0, 8.0))
		group.add_child(bmi)


func _spawn_ancient_tree(parent: Node3D, tname: String, pos: Vector3, s: float, bark_mat: Material, canopy_mat: Material) -> void:
	var tree := Node3D.new()
	tree.name = tname
	tree.position = pos
	tree.rotation_degrees.y = _rng.randf_range(0.0, 360.0)
	parent.add_child(tree)

	# Gnarled 3D trunk with flared root base
	var trunk := MeshInstance3D.new()
	trunk.name = "Trunk"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.24 * s
	cyl.bottom_radius = 0.56 * s
	cyl.height = 4.6 * s
	cyl.radial_segments = 8
	trunk.mesh = cyl
	trunk.material_override = bark_mat
	trunk.position = Vector3(0.0, 2.25 * s, 0.0)
	tree.add_child(trunk)

	# Upper branching limbs
	for bi in range(2):
		var branch := MeshInstance3D.new()
		branch.name = "Branch_%d" % bi
		var bc := CylinderMesh.new()
		bc.top_radius = 0.10 * s
		bc.bottom_radius = 0.20 * s
		bc.height = 2.0 * s
		bc.radial_segments = 6
		branch.mesh = bc
		branch.material_override = bark_mat
		var sign_x := -1.0 if bi == 0 else 1.0
		branch.position = Vector3(sign_x * 0.55 * s, 3.8 * s, 0.0)
		branch.rotation_degrees = Vector3(0.0, 0.0, -sign_x * 34.0)
		tree.add_child(branch)

	# Multi-tiered HD-2D painterly pixel-art foliage canopy cluster (5 intersecting/layered quads)
	var canopy_offsets := [
		Vector4(0.0, 4.9 * s, 0.0, 4.6 * s),
		Vector4(-1.1 * s, 4.2 * s, 0.4 * s, 3.6 * s),
		Vector4(1.1 * s, 4.3 * s, -0.3 * s, 3.7 * s),
		Vector4(0.1 * s, 5.8 * s, -0.2 * s, 3.4 * s),
	]
	for ci in range(canopy_offsets.size()):
		var co: Vector4 = canopy_offsets[ci]
		for plane_i in range(2):
			var qm := MeshInstance3D.new()
			qm.name = "Canopy_%d_%d" % [ci, plane_i]
			var quad := QuadMesh.new()
			quad.size = Vector2(co.w, co.w * 0.92)
			qm.mesh = quad
			qm.material_override = canopy_mat
			qm.position = Vector3(co.x, co.y, co.z)
			qm.rotation_degrees = Vector3(-12.0 if plane_i == 0 else 8.0, float(plane_i) * 78.0 + float(ci) * 24.0, 0.0)
			tree.add_child(qm)


func _build_bioluminescent_flora(parent: Node3D, bio_lights: Node3D) -> void:
	var flora := Node3D.new()
	flora.name = "BioluminescentFlora"
	parent.add_child(flora)

	var mat_cyan := _make_flora_shader_mat(
		"flora_cyan_mat",
		"res://modules/forest/assets/textures/flora_cyan_mushrooms.png",
		"res://modules/forest/assets/textures/flora_cyan_mushrooms_emissive.png",
		Color(0.08, 0.86, 1.0, 1.0),
		1.05,
		1.55,
		0.032
	)
	var mat_emerald := _make_flora_shader_mat(
		"flora_emerald_mat",
		"res://modules/forest/assets/textures/flora_emerald_fern.png",
		"res://modules/forest/assets/textures/flora_emerald_fern_emissive.png",
		Color(0.12, 0.95, 0.48, 1.0),
		0.92,
		1.35,
		0.055
	)
	var mat_amber := _make_flora_shader_mat(
		"flora_amber_mat",
		"res://modules/forest/assets/textures/flora_amber_blossom.png",
		"res://modules/forest/assets/textures/flora_amber_blossom_emissive.png",
		Color(1.0, 0.62, 0.14, 1.0),
		1.05,
		1.85,
		0.048
	)

	# 3D Sculpted Giant Hero Bioluminescent Mushroom Material (rich jewel cyan, never blown-out white!)
	var hero_cap_cyan := StandardMaterial3D.new()
	hero_cap_cyan.albedo_color = Color(0.10, 0.64, 0.86)
	hero_cap_cyan.emission_enabled = true
	hero_cap_cyan.emission = Color(0.08, 0.78, 1.0)
	hero_cap_cyan.emission_energy_multiplier = 1.25
	hero_cap_cyan.roughness = 0.35

	var hero_stem_mat := StandardMaterial3D.new()
	hero_stem_mat.albedo_color = Color(0.56, 0.82, 0.88)
	hero_stem_mat.emission_enabled = true
	hero_stem_mat.emission = Color(0.12, 0.50, 0.64)
	hero_stem_mat.emission_energy_multiplier = 0.35

	# Hand-placed lush bioluminescent clusters across all 3 zones (highest density at Stream!)
	var cyan_spots := [
		# Entrance grove
		Vector3(-2.8, 0.0, 21.8), Vector3(3.1, 0.0, 20.6),
		Vector3(-3.4, 0.0, 16.5), Vector3(3.3, 0.0, 14.8),
		Vector3(-3.0, 0.0, 11.2), Vector3(3.4, 0.0, 9.4),
		# Stream banks (lush glowing cyan mushroom gardens!)
		Vector3(-3.1, 0.0, 5.1), Vector3(-4.8, 0.0, 4.9), Vector3(-6.8, 0.0, 5.1),
		Vector3(3.2, 0.0, 5.0), Vector3(5.2, 0.0, 4.8), Vector3(7.4, 0.0, 5.1),
		Vector3(-3.0, 0.0, -5.0), Vector3(-4.9, 0.0, -4.9), Vector3(-7.2, 0.0, -5.1),
		Vector3(3.1, 0.0, -5.0), Vector3(5.1, 0.0, -4.8), Vector3(7.0, 0.0, -5.1),
		# North trail & Altar Glade
		Vector3(-3.2, 0.0, -10.5), Vector3(3.4, 0.0, -12.0),
		Vector3(-5.8, 0.0, -16.8), Vector3(5.8, 0.0, -16.8),
		Vector3(-6.4, 0.0, -22.4), Vector3(6.4, 0.0, -22.4),
		Vector3(-4.2, 0.25, -25.4), Vector3(4.2, 0.25, -25.4),
	]
	for i in range(cyan_spots.size()):
		var sc := _rng.randf_range(0.95, 1.42)
		_spawn_flora_rosette(flora, "CyanMush_%d" % i, cyan_spots[i], sc, mat_cyan)

	var emerald_spots := [
		Vector3(-3.5, 0.0, 23.0), Vector3(3.6, 0.0, 18.8),
		Vector3(-3.2, 0.0, 14.0), Vector3(3.7, 0.0, 11.4),
		Vector3(-2.6, 0.0, 6.2), Vector3(2.8, 0.0, 6.1),
		Vector3(-4.0, 0.0, 4.6), Vector3(4.2, 0.0, 4.7),
		Vector3(-6.0, 0.0, 4.7), Vector3(6.3, 0.0, 4.8),
		Vector3(-3.9, 0.0, -4.7), Vector3(4.1, 0.0, -4.7),
		Vector3(-6.2, 0.0, -4.8), Vector3(6.1, 0.0, -4.8),
		Vector3(-2.7, 0.0, -7.2), Vector3(2.9, 0.0, -8.8),
		Vector3(-4.6, 0.0, -15.4), Vector3(4.8, 0.0, -15.6),
		Vector3(-6.8, 0.0, -19.8), Vector3(6.8, 0.0, -19.8),
		Vector3(-5.6, 0.0, -24.4), Vector3(5.6, 0.0, -24.4),
	]
	for i in range(emerald_spots.size()):
		var sc := _rng.randf_range(1.05, 1.55)
		_spawn_flora_rosette(flora, "EmeraldFern_%d" % i, emerald_spots[i], sc, mat_emerald)

	var amber_spots := [
		Vector3(-2.7, 0.0, 19.6), Vector3(2.8, 0.0, 16.0),
		Vector3(-3.4, 0.0, 8.6), Vector3(3.4, 0.0, 7.2),
		Vector3(-3.6, 0.0, 5.2), Vector3(3.7, 0.0, 5.2),
		Vector3(-5.4, 0.0, -5.2), Vector3(5.4, 0.0, -5.1),
		Vector3(-3.0, 0.0, -9.2), Vector3(3.2, 0.0, -13.6),
		Vector3(-4.8, 0.0, -21.0), Vector3(4.8, 0.0, -21.0),
		Vector3(-3.3, 0.1, -24.0), Vector3(3.3, 0.1, -24.0),
	]
	for i in range(amber_spots.size()):
		var sc := _rng.randf_range(0.95, 1.35)
		_spawn_flora_rosette(flora, "AmberBlossom_%d" % i, amber_spots[i], sc, mat_amber)

	# 3D Sculpted Giant Bioluminescent Hero Mushroom Clusters on the Stream Banks & Entrance!
	var hero_mush_pos := [
		Vector3(-4.2, 0.0, 4.9),
		Vector3(4.4, 0.0, 4.9),
		Vector3(-4.3, 0.0, -4.9),
		Vector3(4.3, 0.0, -4.9),
		Vector3(-3.7, 0.0, 16.2),
		Vector3(3.8, 0.0, 11.8),
		Vector3(-6.2, 0.0, -21.5),
		Vector3(6.2, 0.0, -21.5),
	]
	for i in range(hero_mush_pos.size()):
		_spawn_3d_hero_mushroom_cluster(flora, "Hero3DMushrooms_%d" % i, hero_mush_pos[i], hero_cap_cyan, hero_stem_mat)

	# Curated Bioluminescent Point Lights (compact WebGL2-safe budget, max 4-6 lights per zone!)
	_add_omni_light(bio_lights, "BioLightEntranceW", Vector3(-3.2, 1.15, 16.4), Color(0.12, 0.86, 1.0), 1.45, 9.5, 1.6)
	_add_omni_light(bio_lights, "BioLightEntranceE", Vector3(3.4, 1.1, 10.6), Color(0.18, 0.96, 0.62), 1.35, 9.5, 1.6)
	_add_omni_light(bio_lights, "BioLightStreamW", Vector3(-4.6, 1.25, 0.0), Color(0.14, 0.90, 1.0), 2.35, 12.5, 1.45)
	_add_omni_light(bio_lights, "BioLightStreamE", Vector3(4.6, 1.25, 0.0), Color(0.18, 0.96, 0.68), 2.35, 12.5, 1.45)
	_add_omni_light(bio_lights, "BioLightGladeW", Vector3(-5.8, 1.35, -21.2), Color(0.16, 0.90, 1.0), 2.15, 12.0, 1.5)
	_add_omni_light(bio_lights, "BioLightGladeE", Vector3(5.8, 1.35, -21.2), Color(0.20, 0.96, 0.66), 2.15, 12.0, 1.5)


func _spawn_flora_rosette(parent: Node3D, fname: String, pos: Vector3, s: float, mat: Material) -> void:
	var n := Node3D.new()
	n.name = fname
	n.position = pos
	parent.add_child(n)
	# Crossed 2-plane pixel rosette so it looks volumetric from every angle
	for pi in range(2):
		var mi := MeshInstance3D.new()
		mi.name = "Card_%d" % pi
		var quad := QuadMesh.new()
		quad.size = Vector2(1.25 * s, 1.25 * s)
		mi.mesh = quad
		mi.material_override = mat
		mi.position = Vector3(0.0, 0.56 * s, 0.0)
		mi.rotation_degrees = Vector3(0.0, float(pi) * 65.0 - 18.0, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)


func _spawn_3d_hero_mushroom_cluster(parent: Node3D, mname: String, pos: Vector3, cap_mat: Material, stem_mat: Material) -> void:
	var cluster := Node3D.new()
	cluster.name = mname
	cluster.position = pos
	parent.add_child(cluster)

	var caps := [
		Vector4(0.0, 1.05, 0.0, 0.46),
		Vector4(-0.42, 0.72, 0.24, 0.32),
		Vector4(0.38, 0.64, -0.18, 0.28),
	]
	for i in range(caps.size()):
		var c: Vector4 = caps[i]
		var stem := MeshInstance3D.new()
		stem.name = "Stem_%d" % i
		var sc := CylinderMesh.new()
		sc.top_radius = 0.06 * (c.w / 0.4)
		sc.bottom_radius = 0.10 * (c.w / 0.4)
		sc.height = c.y
		sc.radial_segments = 7
		stem.mesh = sc
		stem.material_override = stem_mat
		stem.position = Vector3(c.x, c.y * 0.5, c.z)
		cluster.add_child(stem)

		var cap := MeshInstance3D.new()
		cap.name = "Cap_%d" % i
		var sp := SphereMesh.new()
		sp.radius = c.w
		sp.height = c.w * 1.1
		sp.is_hemisphere = true
		sp.radial_segments = 10
		sp.rings = 5
		cap.mesh = sp
		cap.material_override = cap_mat
		cap.position = Vector3(c.x, c.y - 0.04, c.z)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cluster.add_child(cap)


func _build_mist_layers(parent: Node3D) -> void:
	var mist_root := Node3D.new()
	mist_root.name = "LayeredForestMist"
	parent.add_child(mist_root)

	var mist_shader := load("res://modules/rendering/hd2d_mist.gdshader")
	var mat_low := ShaderMaterial.new()
	mat_low.shader = mist_shader
	mat_low.set_shader_parameter("mist_color", Color(0.18, 0.56, 0.68, 1.0))
	mat_low.set_shader_parameter("mist_highlight", Color(0.56, 0.90, 0.96, 1.0))
	mat_low.set_shader_parameter("density", 0.58)
	mat_low.set_shader_parameter("noise_scale", 2.2)
	mat_low.set_shader_parameter("drift_velocity_a", Vector2(0.036, 0.014))
	mat_low.set_shader_parameter("drift_velocity_b", Vector2(-0.022, 0.026))
	mat_low.set_shader_parameter("edge_softness", 0.34)
	mat_low.set_shader_parameter("glow_boost", 1.15)

	var mat_altar := ShaderMaterial.new()
	mat_altar.shader = mist_shader
	mat_altar.set_shader_parameter("mist_color", Color(0.22, 0.46, 0.78, 1.0))
	mat_altar.set_shader_parameter("mist_highlight", Color(0.56, 0.86, 1.0, 1.0))
	mat_altar.set_shader_parameter("density", 0.52)
	mat_altar.set_shader_parameter("noise_scale", 2.4)
	mat_altar.set_shader_parameter("drift_velocity_a", Vector2(-0.030, 0.018))
	mat_altar.set_shader_parameter("drift_velocity_b", Vector2(0.025, -0.015))
	mat_altar.set_shader_parameter("edge_softness", 0.36)
	mat_altar.set_shader_parameter("glow_boost", 1.18)

	# Soft overlapping ground-hugging mist sheets + gentle mid-air mist veils
	var mist_planes := [
		# Entrance misty grove (ground-hugging + soft drifting midground mist veil)
		[Vector3(0.0, 0.45, 16.5), Vector2(16.0, 12.0), Vector3(0.0, 0.0, 0.0), mat_low],
		[Vector3(-1.2, 1.35, 12.2), Vector2(15.0, 9.0), Vector3(32.0, 8.0, 0.0), mat_low],
		[Vector3(1.5, 0.72, 8.8), Vector2(16.0, 10.0), Vector3(16.0, -6.0, 0.0), mat_low],
		# Hovering over the glowing stream!
		[Vector3(0.0, 0.22, 0.0), Vector2(26.0, 11.0), Vector3(0.0, 0.0, 0.0), mat_low],
		[Vector3(-2.5, 0.95, -2.8), Vector2(20.0, 8.5), Vector3(28.0, 4.0, 0.0), mat_low],
		# Drifting through North trail & Sacred Altar Glade
		[Vector3(0.0, 0.48, -12.5), Vector2(16.0, 11.0), Vector3(0.0, 0.0, 0.0), mat_low],
		[Vector3(0.0, 0.58, -20.2), Vector2(20.0, 14.0), Vector3(0.0, 0.0, 0.0), mat_altar],
		[Vector3(0.0, 1.85, -24.2), Vector2(19.0, 9.5), Vector3(36.0, 0.0, 0.0), mat_altar],
	]
	for i in range(mist_planes.size()):
		var spec: Array = mist_planes[i]
		var mi := MeshInstance3D.new()
		mi.name = "MistSheet_%d" % i
		var pm := PlaneMesh.new()
		pm.size = spec[1]
		mi.mesh = pm
		mi.position = spec[0]
		mi.rotation_degrees = spec[2]
		mi.material_override = spec[3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist_root.add_child(mi)


func _build_firefly_particles(parent: Node3D) -> void:
	var p_root := Node3D.new()
	p_root.name = "FirefliesAndSpores"
	parent.add_child(p_root)

	var spore_tex := _load_tex("res://modules/forest/assets/textures/particle_spore_glow.png")

	var zones := [
		["EntranceSpores", Vector3(0.0, 1.6, 16.5), Vector3(11.0, 2.2, 14.0), 42, Color(0.36, 0.96, 1.0), 0.14],
		["EntranceFireflies", Vector3(0.0, 1.5, 16.5), Vector3(10.0, 2.0, 13.0), 28, Color(1.0, 0.82, 0.36), 0.16],
		["StreamSpores", Vector3(0.0, 1.4, 0.0), Vector3(18.0, 2.4, 11.0), 72, Color(0.32, 1.0, 0.84), 0.16],
		["StreamFireflies", Vector3(0.0, 1.6, 0.0), Vector3(15.0, 2.2, 10.0), 46, Color(1.0, 0.86, 0.42), 0.18],
		["AltarRunicSpores", Vector3(0.0, 2.2, -21.5), Vector3(14.0, 3.2, 13.0), 58, Color(0.38, 0.92, 1.0), 0.17],
		["AltarWarmEmbers", Vector3(0.0, 2.0, -23.5), Vector3(10.0, 2.8, 7.0), 34, Color(1.0, 0.68, 0.28), 0.16],
	]
	for z in zones:
		var cp := CPUParticles3D.new()
		cp.name = z[0]
		cp.position = z[1]
		cp.amount = z[3]
		cp.lifetime = 5.5
		cp.preprocess = 4.0
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = z[2] * 0.5
		cp.direction = Vector3(0.0, 1.0, 0.0)
		cp.spread = 85.0
		cp.gravity = Vector3(0.0, 0.06, 0.0)
		cp.initial_velocity_min = 0.08
		cp.initial_velocity_max = 0.28
		cp.scale_amount_min = 0.65
		cp.scale_amount_max = 1.45

		var quad := QuadMesh.new()
		quad.size = Vector2(z[5], z[5])
		var pmat := StandardMaterial3D.new()
		pmat.albedo_texture = spore_tex
		pmat.albedo_color = z[4]
		pmat.emission_enabled = true
		pmat.emission = z[4]
		pmat.emission_energy_multiplier = 4.5
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		quad.material = pmat
		cp.mesh = quad
		p_root.add_child(cp)


func _build_boundary_collisions(bounds: StaticBody3D) -> void:
	# South Forest Trail Corridor Walls (Z = +28.5 to +4.6, walkable X in [-3.4, +3.4])
	_add_static_box(bounds, "SouthWallWest", Vector3(-4.1, 2.0, 16.5), Vector3(1.2, 4.0, 24.4))
	_add_static_box(bounds, "SouthWallEast", Vector3(4.1, 2.0, 16.5), Vector3(1.2, 4.0, 24.4))
	# South End-Cap right behind Town Exit Trigger
	_add_static_box(bounds, "SouthEndCap", Vector3(0.0, 2.0, 28.4), Vector3(10.0, 4.0, 1.0))

	# Stream Shoreline Barriers outside the Wooden Bridge (prevents falling into stream!)
	_add_static_box(bounds, "StreamSouthBankWest", Vector3(-5.0, 1.5, 4.6), Vector3(6.2, 3.0, 0.9))
	_add_static_box(bounds, "StreamSouthBankEast", Vector3(5.0, 1.5, 4.6), Vector3(6.2, 3.0, 0.9))
	_add_static_box(bounds, "StreamNorthBankWest", Vector3(-5.0, 1.5, -4.6), Vector3(6.2, 3.0, 0.9))
	_add_static_box(bounds, "StreamNorthBankEast", Vector3(5.0, 1.5, -4.6), Vector3(6.2, 3.0, 0.9))

	# North Trail Corridor Walls (Z = -4.6 to -15.5)
	_add_static_box(bounds, "NorthWallWest", Vector3(-4.1, 2.0, -10.1), Vector3(1.2, 4.0, 11.2))
	_add_static_box(bounds, "NorthWallEast", Vector3(4.1, 2.0, -10.1), Vector3(1.2, 4.0, 11.2))

	# Sacred Altar Plaza Perimeter Walls (Z = -15.5 to -26.5, walkable X in [-6.0, +6.0])
	_add_static_box(bounds, "PlazaWallWest", Vector3(-6.8, 2.0, -21.0), Vector3(1.2, 4.0, 11.5))
	_add_static_box(bounds, "PlazaWallEast", Vector3(6.8, 2.0, -21.0), Vector3(1.2, 4.0, 11.5))
	_add_static_box(bounds, "PlazaShoulderSW", Vector3(-5.4, 2.0, -15.4), Vector3(2.8, 4.0, 1.0))
	_add_static_box(bounds, "PlazaShoulderSE", Vector3(5.4, 2.0, -15.4), Vector3(2.8, 4.0, 1.0))


func _build_temp_traveler() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = "TempTraveler"
	body.set_script(load("res://modules/forest/scripts/TempTraveler.gd"))

	var col := CollisionShape3D.new()
	col.name = "BodyCollision"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.35
	col.shape = cap
	col.position = Vector3(0.0, 0.68, 0.0)
	body.add_child(col)

	var sp := Sprite3D.new()
	sp.name = "Sprite3D"
	sp.texture = _load_tex("res://modules/forest/assets/textures/traveler_sheet.png")
	sp.hframes = 4
	sp.vframes = 4
	sp.frame_coords = Vector2i(0, 1) # Facing North into the forest
	sp.pixel_size = 0.042
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.position = Vector3(0.0, 0.82, 0.0)
	body.add_child(sp)

	# Warm personal travel lantern glow so the pixel traveler reads crisply anywhere!
	var l := OmniLight3D.new()
	l.name = "LanternLight"
	l.position = Vector3(0.25, 1.05, 0.25)
	l.light_color = Color(1.0, 0.74, 0.38)
	l.light_energy = 1.05
	l.omni_range = 5.5
	l.omni_attenuation = 1.75
	body.add_child(l)

	return body
