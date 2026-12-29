extends Node3D
## Stage 3 Standalone Outdoor Town Square Verification Scene ("微光镇广场").
## Demonstrates TownNPCGroup (4 original outdoor NPCs + Visit Progress HUD + DialogueUI)
## in a sunlit HD-2D cobblestone square with brook, flowerbed, smithy forge, and mayor hall.
## Supports `-- --capture-town` for automated verification & screenshot capture.

const TOWN_NPC_GROUP_SCENE := preload("res://modules/town_npcs/TownNPCGroup.tscn")
const TOWN_TEX := "res://modules/town_npcs/assets/"
const TAVERN_TEX := "res://modules/tavern_interior/assets/"

var _npc_group: TownNPCGroup
var _player: StageTestPlayer
var _camera: Camera3D
var _commission_signal_fired: bool = false


func _ready() -> void:
	StoryProgress.reset()
	_setup_environment()
	_build_town_square()

	_npc_group = TOWN_NPC_GROUP_SCENE.instantiate() as TownNPCGroup
	_npc_group.alan_position = Vector3(-2.35, 0.0, 0.90)
	_npc_group.fiona_position = Vector3(-4.55, 0.0, -1.45)
	_npc_group.grey_position = Vector3(4.35, 0.0, -1.55)
	_npc_group.otto_position = Vector3(0.55, 0.0, -2.05)
	add_child(_npc_group)
	_npc_group.commission_accepted.connect(func(): _commission_signal_fired = true)

	_player = StageTestPlayer.new()
	_player.name = "TestPlayer"
	_player.position = Vector3(0.0, 0.0, 2.8)
	_player.dialogue_ui = _npc_group.get_dialogue_ui()
	add_child(_player)

	_camera = Camera3D.new()
	_camera.name = "TownHD2DCamera"
	_camera.fov = 38.0
	_camera.current = true
	add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 7.6, 11.8), Vector3(0.0, 0.65, -0.8), Vector3.UP)

	var args := OS.get_cmdline_user_args()
	if args.has("--capture-town"):
		_run_automated_capture()


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.56, 0.84)
	sky_mat.sky_horizon_color = Color(0.95, 0.78, 0.58)
	sky_mat.ground_bottom_color = Color(0.24, 0.30, 0.20)
	sky_mat.ground_horizon_color = Color(0.76, 0.68, 0.52)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.64, 0.68, 0.78)
	env.ambient_light_energy = 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	we.environment = env
	add_child(we)

	# Warm golden-hour directional sun light (balanced so textures & sprites pop crisply!)
	var sun := DirectionalLight3D.new()
	sun.name = "GoldenSun"
	sun.light_color = Color(1.0, 0.87, 0.66)
	sun.light_energy = 0.96
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.58
	sun.rotation_degrees = Vector3(-42, 34, 0)
	add_child(sun)


func _tex_mat(path: String, uv_scale: Vector3 = Vector3.ONE, roughness: float = 0.88, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(path):
		mat.albedo_texture = load(path)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _solid_mat(col: Color, roughness: float = 0.86, emission: Color = Color.BLACK, e_mult: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	if e_mult > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = e_mult
	return mat


func _box(parent: Node3D, n: String, sz: Vector3, pos: Vector3, mat: Material, col: bool = false, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	if col:
		var sb := StaticBody3D.new()
		sb.position = pos
		sb.rotation_degrees = rot_deg
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		sb.add_child(cs)
		parent.add_child(sb)


func _build_town_square() -> void:
	var env_root := Node3D.new()
	env_root.name = "TownSquareProps"
	add_child(env_root)

	# Sunlit meadow grass ground + central cobblestone square
	var grass_mat := _tex_mat(TOWN_TEX + "town_grass.png", Vector3(14, 12, 1), 0.94)
	grass_mat.albedo_color = Color(0.86, 0.90, 0.82)
	var cobble_mat := _tex_mat(TOWN_TEX + "town_cobble.png", Vector3(7, 6, 1), 0.90)
	cobble_mat.albedo_color = Color(0.80, 0.76, 0.70)
	var water_mat := _tex_mat(TOWN_TEX + "town_water.png", Vector3(2, 6, 1), 0.16, 0.25)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var wall_mat := _tex_mat(TAVERN_TEX + "tavern_wall.png", Vector3(3.0, 1.0, 1.0), 0.90)
	wall_mat.albedo_color = Color(0.82, 0.76, 0.68)
	var roof_mat := _tex_mat(TOWN_TEX + "town_roof.png", Vector3(4.0, 2.0, 1.0), 0.85)
	var door_mat := _tex_mat(TAVERN_TEX + "tavern_door.png", Vector3.ONE, 0.84)
	var win_mat := _tex_mat(TAVERN_TEX + "window_warm.png", Vector3.ONE, 0.5)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.78, 0.42)
	win_mat.emission_energy_multiplier = 0.35
	var stone_mat := _tex_mat(TAVERN_TEX + "stone_hearth.png", Vector3(1.5, 1.5, 1.0), 0.92)
	var wood_mat := _solid_mat(Color(0.42, 0.25, 0.14), 0.86)

	_box(env_root, "MeadowGround", Vector3(26.0, 0.2, 22.0), Vector3(0, -0.1, 0), grass_mat, true)
	_box(env_root, "CobbleSquare", Vector3(11.6, 0.05, 9.6), Vector3(0.4, 0.02, 0.4), cobble_mat, false)
	# North trail cobblestone path leading toward the Glowing Forest Trail!
	_box(env_root, "NorthForestPath", Vector3(2.8, 0.05, 6.0), Vector3(0.4, 0.02, -6.2), cobble_mat, false)

	# Shimmering brook along the West edge near Herbist Fiona
	_box(env_root, "WestBrook", Vector3(2.8, 0.06, 16.0), Vector3(-7.4, 0.01, -0.5), water_mat, false)
	_box(env_root, "BrookBank", Vector3(0.45, 0.16, 16.0), Vector3(-5.9, 0.06, -0.5), stone_mat, true)

	# Flowerbed & glowing herbs next to Fiona
	_box(env_root, "FlowerBedFrame", Vector3(2.4, 0.22, 1.3), Vector3(-4.5, 0.11, -2.5), wood_mat, true)
	var soil_mat := _solid_mat(Color(0.28, 0.18, 0.11), 0.95)
	_box(env_root, "FlowerSoil", Vector3(2.15, 0.24, 1.05), Vector3(-4.5, 0.12, -2.5), soil_mat, false)
	var flower_cols := [
		Color(0.48, 0.96, 0.82),  # glowing moon-dew herb
		Color(0.98, 0.82, 0.34),
		Color(0.94, 0.52, 0.62),
	]
	for i in range(6):
		var fx := -5.2 + i * 0.28
		var fz := -2.65 + (i % 2) * 0.32
		var fc: Color = flower_cols[i % flower_cols.size()]
		var fm := _solid_mat(fc, 0.6, fc, 0.9 if i % 3 == 0 else 0.0)
		_box(env_root, "HerbFlower_%d" % i, Vector3(0.18, 0.28, 0.18), Vector3(fx, 0.34, fz), fm, false)

	# North-West Mayor's Hall / Town House Facade
	_box(env_root, "MayorHallBody", Vector3(5.2, 3.4, 3.6), Vector3(-3.8, 1.7, -5.6), wall_mat, true)
	_box(env_root, "MayorHallRoof", Vector3(5.8, 1.1, 4.2), Vector3(-3.8, 3.85, -5.6), roof_mat, false, Vector3(12, 0, 0))
	_box(env_root, "MayorDoor", Vector3(1.15, 1.9, 0.12), Vector3(-3.6, 0.95, -3.78), door_mat, false)
	_box(env_root, "MayorWin", Vector3(1.2, 1.1, 0.12), Vector3(-5.2, 1.9, -3.78), win_mat, false)

	# North-East Hearthlight Tavern Exterior Facade
	_box(env_root, "TavernExtBody", Vector3(5.6, 3.6, 3.8), Vector3(4.8, 1.8, -5.5), wall_mat, true)
	_box(env_root, "TavernExtRoof", Vector3(6.2, 1.2, 4.4), Vector3(4.8, 4.05, -5.5), roof_mat, false, Vector3(12, 0, 0))
	_box(env_root, "TavernExtDoor", Vector3(1.25, 2.0, 0.12), Vector3(3.8, 1.0, -3.58), door_mat, false)
	_box(env_root, "TavernExtWin", Vector3(1.3, 1.2, 0.12), Vector3(5.8, 1.9, -3.58), win_mat, false)

	# Blacksmith Forge & Anvil beside Grey on the East
	var iron_mat := _solid_mat(Color(0.22, 0.23, 0.26), 0.45)
	var ember_mat := _solid_mat(Color(1.0, 0.48, 0.16), 0.3, Color(1.0, 0.42, 0.10), 2.4)
	_box(env_root, "SmithyForge", Vector3(1.5, 1.3, 1.3), Vector3(6.4, 0.65, -0.5), stone_mat, true)
	_box(env_root, "SmithyEmbers", Vector3(0.8, 0.22, 0.7), Vector3(6.3, 1.32, -0.5), ember_mat, false)
	_box(env_root, "SmithyAnvilBase", Vector3(0.45, 0.45, 0.45), Vector3(5.8, 0.225, 0.8), wood_mat, true)
	_box(env_root, "SmithyAnvilTop", Vector3(0.68, 0.24, 0.36), Vector3(5.8, 0.56, 0.8), iron_mat, false)

	# Warm Street Lantern Posts & Stylized Trees framing the town plaza
	var lantern_glow := _solid_mat(Color(1.0, 0.84, 0.48), 0.35, Color(1.0, 0.76, 0.36), 1.2)
	for lp in [Vector3(-1.4, 0, -3.3), Vector3(2.2, 0, -3.3), Vector3(-5.0, 0, 2.8)]:
		_box(env_root, "LampPost", Vector3(0.14, 2.3, 0.14), lp + Vector3(0, 1.15, 0), wood_mat, true)
		_box(env_root, "LampHead", Vector3(0.28, 0.34, 0.28), lp + Vector3(0, 2.35, 0), lantern_glow, false)
		var pt := OmniLight3D.new()
		pt.position = lp + Vector3(0, 2.25, 0)
		pt.light_color = Color(1.0, 0.76, 0.42)
		pt.light_energy = 0.9
		pt.omni_range = 5.5
		env_root.add_child(pt)

	# Stylized HD-2D Layered Pixel Trees along edges
	var leaf_dark := _solid_mat(Color(0.20, 0.42, 0.24), 0.92)
	var leaf_light := _solid_mat(Color(0.32, 0.58, 0.30), 0.90)
	for tp in [Vector3(-8.4, 0, -4.5), Vector3(-8.6, 0, 2.5), Vector3(8.0, 0, -3.5), Vector3(7.8, 0, 3.2), Vector3(-1.6, 0, -7.2), Vector3(2.2, 0, -7.2)]:
		_box(env_root, "Trunk", Vector3(0.45, 1.6, 0.45), tp + Vector3(0, 0.8, 0), wood_mat, true)
		_box(env_root, "CanopyLow", Vector3(2.2, 1.3, 2.2), tp + Vector3(0, 2.1, 0), leaf_dark, false)
		_box(env_root, "CanopyTop", Vector3(1.5, 1.1, 1.5), tp + Vector3(0, 3.1, 0), leaf_light, false)

	# Wooden North signpost pointing toward Glowing Forest Trail
	_box(env_root, "SignPost", Vector3(0.14, 1.3, 0.14), Vector3(1.9, 0.65, -4.8), wood_mat, false)
	_box(env_root, "SignBoard", Vector3(0.95, 0.32, 0.08), Vector3(1.9, 1.18, -4.8), wood_mat, false)


func _process(delta: float) -> void:
	if _camera != null and _player != null:
		var tx := clampf(_player.position.x * 0.25, -1.8, 1.8)
		var tz := clampf(11.6 + _player.position.z * 0.20, 10.6, 12.6)
		_camera.position.x = lerpf(_camera.position.x, tx, delta * 3.5)
		_camera.position.z = lerpf(_camera.position.z, tz, delta * 3.5)
		_camera.look_at(Vector3(tx * 0.4, 0.68, -0.75), Vector3.UP)


func _run_automated_capture() -> void:
	for _i in range(18):
		await get_tree().process_frame

	# Simulate natural RPG progression: player heard tavern clue from Mera and already greeted Alan & Fiona (2/4)
	StoryProgress.set_flag("tavern_clue_heard", true)
	StoryProgress.mark_visited("alan")
	StoryProgress.mark_visited("fiona")

	# Walk protagonist up to Mayor Otto in the center of the town square!
	_player.position = Vector3(-0.35, 0.0, -0.95)
	var otto := _npc_group.get_npc("otto")
	var ui := _npc_group.get_dialogue_ui()
	for _i in range(12):
		await get_tree().process_frame

	# Trigger Mayor Otto's dialogue -> visits count becomes 3/4, advance to his formal commission choice!
	otto.trigger_interact()
	await get_tree().process_frame
	ui.finish_typing_immediately()
	ui._advance_or_complete()  # advance from greeting to formal commission choice ("otto_ask")
	await get_tree().process_frame
	ui.finish_typing_immediately()
	for _i in range(12):
		await get_tree().process_frame

	# Capture Stage 3 screenshot showing sunlit town square, 4 NPCs, HUD ("已拜访镇民: 3/4"), and Otto's commission choices!
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://screenshots/stage2_3/03_town_npc_visit.png")
	img.save_png(path)
	print("[TownTest] Captured town visit: ", path, " size=", img.get_size())

	# Verify accepting Otto's commission updates flags, signal, and HUD objective
	ui._confirm_choice(0)  # Accept formal commission!
	await get_tree().process_frame
	ui.finish_typing_immediately()
	print("[TownTest] otto_commission_accepted=", StoryProgress.get_flag("otto_commission_accepted", false), " signal=", _commission_signal_fired)
	print("[TownTest] visited_count=", StoryProgress.get_town_visited_count(), "/", StoryProgress.get_town_total_count())
	print("[TownTest] objective=", StoryProgress.get_current_objective())
	assert(bool(StoryProgress.get_flag("otto_commission_accepted", false)))
	assert(_commission_signal_fired)
	ui.close_dialogue()

	# Also verify Grey (4th NPC) triggers all_town_npcs_visited
	var grey := _npc_group.get_npc("grey")
	grey.trigger_interact()
	await get_tree().process_frame
	print("[TownTest] Final visited=", StoryProgress.get_town_visited_count(), "/", StoryProgress.get_town_total_count())
	assert(StoryProgress.get_town_visited_count() == 4)
	print("[TownTest] ALL STAGE 3 CHECKS PASSED!")
	get_tree().quit(0)
