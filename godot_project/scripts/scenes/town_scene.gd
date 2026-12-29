extends Node3D
## Amberbrook Town (琥珀溪镇) — Original Stage 1 HD-2D Golden-Dusk Riverfront Town.
## Spatial flow: Town Entrance Archway -> Cobblestone Avenue -> Reflective Canal & Stone Bridge
## -> Warm-lit Market Square -> The Golden Sheaf Tavern (with recessed pushable oak door).

const WATER_SHADER := preload("res://shaders/water_surface.gdshader")
const VIGNETTE_SHADER := preload("res://shaders/vignette.gdshader")

const SPAWNS := {
	&"town_entrance": Vector3(-6.8, 0.0, 1.45),
	&"tavern_exit": Vector3(3.5, 0.0, -2.92),
	&"default": Vector3(-6.8, 0.0, 1.45),
}

@onready var player: PlayerController = $Player
@onready var camera_rig: HD2DCameraRig = $CameraRig
@onready var hud: TownHUD = $TownHUD

var tavern_portal: DoorPortal
var tavern_door_pivot: Node3D
var _lantern_lights: Array[OmniLight3D] = []
var _lantern_base_energy: Array[float] = []
var _elapsed: float = 0.0


func _ready() -> void:
	_setup_atmosphere_and_sun()
	_setup_vignette()
	_build_ground_and_canal()
	_build_stone_bridge()
	_build_entrance_archway()
	_build_tavern()
	_build_cottages_and_backdrop()
	_build_street_props_and_foliage()
	_build_dusk_fireflies()
	_build_boundary_colliders()

	hud.set_location("琥珀溪镇 · Amberbrook", "薄暮水岸小镇 · 第1段", "WASD / 方向键 移动 · 走到金穗酒馆门前向内推门")

	var spawn_id := GameState.next_spawn_id
	var pos: Vector3 = SPAWNS.get(spawn_id, SPAWNS[&"town_entrance"])
	player.global_position = pos
	player.surface_type = &"stone"
	player.walk_bounds = Rect2(-10.8, -9.8, 21.4, 14.2)

	if spawn_id == &"tavern_exit":
		player.set_facing(&"down")
		player.set_door_cooldown(0.95)
	else:
		player.set_facing(GameState.next_facing if GameState.next_facing != &"" else &"right")

	camera_rig.follow_bounds = Rect2(-6.6, -4.6, 13.8, 6.8)
	camera_rig.snap_to_target()

	GameState.current_scene_id = &"town"
	AudioManager.play_bgm(&"bgm_town", 0.8)


func _process(delta: float) -> void:
	_elapsed += delta
	for i in _lantern_lights.size():
		var base := _lantern_base_energy[i]
		_lantern_lights[i].light_energy = base + 0.16 * sin(_elapsed * 3.8 + i * 1.7) + 0.08 * sin(_elapsed * 7.4 + i * 2.3)


func _setup_atmosphere_and_sun() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.19, 0.34)
	sky_mat.sky_horizon_color = Color(0.86, 0.49, 0.30)
	sky_mat.ground_bottom_color = Color(0.10, 0.11, 0.16)
	sky_mat.ground_horizon_color = Color(0.56, 0.36, 0.28)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.34, 0.50)
	env.ambient_light_energy = 0.56

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02

	env.glow_enabled = true
	env.glow_intensity = 0.46
	env.glow_bloom = 0.13
	env.glow_hdr_threshold = 1.12

	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 1.9

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.68, 0.50, 0.46)
	env.fog_light_energy = 0.72
	env.fog_depth_begin = 24.0
	env.fog_depth_end = 70.0
	env.fog_density = 0.55

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0072
	env.volumetric_fog_albedo = Color(0.78, 0.62, 0.56)
	env.volumetric_fog_emission = Color(0.22, 0.15, 0.16)
	env.volumetric_fog_emission_energy = 0.11

	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "DuskSun"
	sun.rotation_degrees = Vector3(-29.0, -132.0, 0.0)
	sun.light_color = Color(1.0, 0.70, 0.42)
	sun.light_energy = 1.32
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 62.0
	sun.shadow_blur = 1.7
	add_child(sun)


func _setup_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.name = "VignetteLayer"
	layer.layer = 2
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	mat.set_shader_parameter(&"strength", 0.42)
	rect.material = mat
	layer.add_child(rect)
	add_child(layer)


func _build_ground_and_canal() -> void:
	var ground := Node3D.new()
	ground.name = "GroundAndCanal"
	add_child(ground)

	var grass_mat := MaterialLib.tex_mat("tex_grass_dusk", Vector2(14.0, 14.0), Color(0.95, 0.92, 0.88), 0.95)
	var cobble_mat := MaterialLib.tex_mat("tex_cobblestone", Vector2(4.2, 3.2), Color(1.0, 0.96, 0.90), 0.88)
	var plaza_mat := MaterialLib.tex_mat("tex_plaza_stone", Vector2(4.0, 3.4), Color(1.0, 0.95, 0.88), 0.86)
	var wall_stone := MaterialLib.tex_mat("tex_stone_wall", Vector2(5.0, 1.0), Color(0.92, 0.88, 0.84), 0.92)
	var curb_mat := MaterialLib.tex_mat("tex_stone_wall", Vector2(3.0, 0.6), Color(1.04, 0.98, 0.92), 0.88)

	# Outer dusk meadow base (sunken below waterbed around canal, raised as town banks)
	MaterialLib.add_quad(ground, Vector3(0.0, -0.78, 0.0), Vector2(64.0, 56.0),
		MaterialLib.flat_mat(Color(0.07, 0.12, 0.15), 0.96))

	# West town bank (X in [-22, -3.2], Z in [-18, +4.3])
	MaterialLib.add_box(ground, Vector3(-12.6, -0.40, -6.85), Vector3(18.8, 0.80, 22.3), grass_mat)
	# East town bank (X in [-0.2, +22], Z in [-18, +4.3])
	MaterialLib.add_box(ground, Vector3(10.9, -0.40, -6.85), Vector3(22.2, 0.80, 22.3), grass_mat)
	# Far south shore across the reflecting basin (Z > 8.6)
	MaterialLib.add_box(ground, Vector3(0.0, -0.32, 14.5), Vector3(52.0, 0.86, 11.8), grass_mat)

	# West cobblestone entrance avenue
	MaterialLib.add_quad(ground, Vector3(-6.8, 0.01, 1.4), Vector2(7.2, 4.6), cobble_mat)
	MaterialLib.add_quad(ground, Vector3(-11.4, 0.01, 1.4), Vector2(4.2, 3.6), cobble_mat)
	# East main market square & tavern forecourt
	MaterialLib.add_quad(ground, Vector3(4.6, 0.01, 0.05), Vector2(9.6, 8.2), plaza_mat)
	# Stone curb framing the tavern forecourt
	MaterialLib.add_box(ground, Vector3(3.5, 0.03, -3.55), Vector3(7.4, 0.06, 1.15),
		MaterialLib.tex_mat("tex_cobblestone", Vector2(3.6, 0.7), Color(1.04, 0.98, 0.90), 0.85))

	# Stone canal embankment walls & coping stones
	MaterialLib.add_box(ground, Vector3(-3.32, -0.22, -4.85), Vector3(0.28, 1.0, 18.3), wall_stone)
	MaterialLib.add_box(ground, Vector3(-0.08, -0.22, -4.85), Vector3(0.28, 1.0, 18.3), wall_stone)
	# South waterfront retaining embankment along Z = 4.30
	MaterialLib.add_box(ground, Vector3(-7.6, -0.22, 4.30), Vector3(8.8, 1.0, 0.34), wall_stone)
	MaterialLib.add_box(ground, Vector3(4.8, -0.22, 4.30), Vector3(10.0, 1.0, 0.34), wall_stone)
	# Low decorative waterfront stone parapet coping
	MaterialLib.add_box(ground, Vector3(-7.6, 0.24, 4.24), Vector3(8.6, 0.26, 0.26), curb_mat)
	MaterialLib.add_box(ground, Vector3(4.8, 0.24, 4.24), Vector3(9.8, 0.26, 0.26), curb_mat)

	# Reflective Water Surface (Canal + Foreground Reflecting Basin)
	var water_mat := ShaderMaterial.new()
	water_mat.shader = WATER_SHADER
	water_mat.set_shader_parameter(&"water_tex", ResourceLoader.load("res://assets/textures/tex_water_pattern.png"))
	water_mat.set_shader_parameter(&"normal_tex", ResourceLoader.load("res://assets/textures/normals/tex_water_pattern_normal.png"))
	water_mat.set_shader_parameter(&"reflect_lamp_1", Vector2(-3.2, 0.05))
	water_mat.set_shader_parameter(&"reflect_lamp_2", Vector2(-0.2, 0.05))
	water_mat.set_shader_parameter(&"reflect_lamp_3", Vector2(-3.2, 2.75))
	water_mat.set_shader_parameter(&"reflect_lamp_4", Vector2(-0.2, 2.75))
	water_mat.set_shader_parameter(&"reflect_lamp_5", Vector2(2.4, -3.5))
	water_mat.set_shader_parameter(&"reflect_lamp_6", Vector2(-5.4, 4.2))

	# North-South canal water
	MaterialLib.add_quad(ground, Vector3(-1.7, -0.30, -3.6), Vector2(3.15, 16.4), water_mat, false, Vector3.ZERO, false)
	# Foreground reflecting basin water
	MaterialLib.add_quad(ground, Vector3(-0.2, -0.30, 6.45), Vector2(26.0, 4.6), water_mat, false, Vector3.ZERO, false)

	# Real Godot ReflectionProbe over canal & basin so buildings/roofs/lamps reflect in Forward+
	var probe := ReflectionProbe.new()
	probe.name = "CanalReflectionProbe"
	probe.position = Vector3(0.5, 1.8, 3.2)
	probe.size = Vector3(24.0, 10.0, 18.0)
	probe.intensity = 0.65
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	ground.add_child(probe)

	# Watertight canal & waterfront colliders (keep bridge Z in [0.1, 2.7] clear!)
	MaterialLib.add_collider(ground, Vector3(-1.7, 1.0, -7.0), Vector3(3.0, 3.0, 14.0), "CanalNorthCol")
	MaterialLib.add_collider(ground, Vector3(-1.7, 1.0, 3.55), Vector3(3.0, 3.0, 1.5), "CanalSouthCol")
	MaterialLib.add_collider(ground, Vector3(0.0, 1.0, 6.4), Vector3(28.0, 3.0, 4.35), "SouthBasinCol")


func _build_stone_bridge() -> void:
	var bridge := Node3D.new()
	bridge.name = "StoneBridge"
	add_child(bridge)

	var deck_mat := MaterialLib.tex_mat("tex_plaza_stone", Vector2(2.0, 1.5), Color(1.04, 0.98, 0.92), 0.84)
	var stone_mat := MaterialLib.tex_mat("tex_stone_wall", Vector2(2.2, 0.8), Color(0.95, 0.90, 0.84), 0.90)

	# Walkable bridge deck spanning X in [-3.4, 0.0], Z in [0.05, 2.75]
	MaterialLib.add_box(bridge, Vector3(-1.7, -0.08, 1.4), Vector3(3.7, 0.22, 2.85), deck_mat)
	# Bridge arch skirt piers dipping into the water
	MaterialLib.add_box(bridge, Vector3(-3.0, -0.34, 1.4), Vector3(0.55, 0.56, 2.95), stone_mat)
	MaterialLib.add_box(bridge, Vector3(-0.4, -0.34, 1.4), Vector3(0.55, 0.56, 2.95), stone_mat)
	# North & south stone bridge parapets (low enough not to obscure the hero!)
	MaterialLib.add_box(bridge, Vector3(-1.7, 0.34, 0.02), Vector3(3.5, 0.56, 0.24), stone_mat)
	MaterialLib.add_box(bridge, Vector3(-1.7, 0.34, 2.78), Vector3(3.5, 0.56, 0.24), stone_mat)
	MaterialLib.add_collider(bridge, Vector3(-1.7, 0.8, -0.02), Vector3(3.3, 2.0, 0.28), "BridgeNorthParapet")
	MaterialLib.add_collider(bridge, Vector3(-1.7, 0.8, 2.82), Vector3(3.3, 2.0, 0.28), "BridgeSouthParapet")

	# Four warm glowing bridge corner lanterns (reflected directly on the canal!)
	var corners := [
		Vector3(-3.25, 0.0, 0.02),
		Vector3(-0.15, 0.0, 0.02),
		Vector3(-3.25, 0.0, 2.78),
		Vector3(-0.15, 0.0, 2.78),
	]
	for p in corners:
		var lamp := MaterialLib.add_lantern_post(bridge, p, 1.95, 2.05, 6.4, false)
		_register_lantern(lamp)


func _build_entrance_archway() -> void:
	var gate := Node3D.new()
	gate.name = "TownEntranceArch"
	add_child(gate)

	var stone := MaterialLib.tex_mat("tex_stone_wall", Vector2(1.2, 2.0), Color(0.96, 0.92, 0.86))
	var timber := MaterialLib.tex_mat("tex_dark_timber", Vector2(2.2, 0.6), Color(0.94, 0.86, 0.78))
	var roof := MaterialLib.tex_mat("tex_roof_terracotta", Vector2(2.4, 0.8))
	var iron := MaterialLib.flat_mat(Color(0.16, 0.15, 0.18), 0.5, 0.65)
	var glass := MaterialLib.emissive_mat(Color(1.0, 0.86, 0.50), Color(1.0, 0.68, 0.22), 2.75)

	# Flanking stone gate pillars at X = -8.8
	MaterialLib.add_box(gate, Vector3(-8.8, 1.45, -0.35), Vector3(0.88, 2.9, 0.88), stone)
	MaterialLib.add_box(gate, Vector3(-8.8, 1.45, 3.15), Vector3(0.88, 2.9, 0.88), stone)
	MaterialLib.add_collider(gate, Vector3(-8.8, 1.2, -0.35), Vector3(0.92, 2.6, 0.92), "GateNorthPierCol")
	MaterialLib.add_collider(gate, Vector3(-8.8, 1.2, 3.15), Vector3(0.92, 2.6, 0.92), "GateSouthPierCol")

	# Overhead timber crossbeam + tiled mini canopy
	MaterialLib.add_box(gate, Vector3(-8.8, 2.92, 1.4), Vector3(0.65, 0.34, 4.4), timber)
	MaterialLib.add_box(gate, Vector3(-8.48, 3.32, 1.4), Vector3(0.95, 0.18, 4.8), roof, Vector3(0.0, 0.0, -24.0))
	MaterialLib.add_box(gate, Vector3(-9.12, 3.32, 1.4), Vector3(0.95, 0.18, 4.8), roof, Vector3(0.0, 0.0, 24.0))

	# Hanging archway lantern
	MaterialLib.add_cylinder(gate, Vector3(-8.8, 2.62, 1.4), 0.025, 0.025, 0.35, iron, 6)
	MaterialLib.add_box(gate, Vector3(-8.8, 2.32, 1.4), Vector3(0.28, 0.36, 0.28), glass, Vector3.ZERO, false)
	var gate_light := MaterialLib.add_omni(gate, Vector3(-8.8, 2.25, 1.4), Color(1.0, 0.72, 0.34), 2.35, 8.2)
	_register_lantern(gate_light)

	# Wooden roadside signpost near entrance
	MaterialLib.add_cylinder(gate, Vector3(-7.7, 0.75, -0.2), 0.06, 0.07, 1.5, timber, 8)
	MaterialLib.add_box(gate, Vector3(-7.52, 1.25, -0.2), Vector3(0.68, 0.24, 0.08),
		MaterialLib.tex_mat("tex_wood_planks", Vector2(1.0, 0.5), Color(1.0, 0.92, 0.80)))
	MaterialLib.add_collider(gate, Vector3(-7.7, 0.8, -0.2), Vector3(0.4, 1.6, 0.4), "SignpostCol")


func _build_tavern() -> void:
	var tavern := Node3D.new()
	tavern.name = "GoldenSheafTavern"
	add_child(tavern)

	var stone_base := MaterialLib.tex_mat("tex_stone_wall", Vector2(2.4, 0.85), Color(0.98, 0.93, 0.86))
	var plaster := MaterialLib.tex_mat("tex_plaster_timber", Vector2(2.0, 1.25), Color(1.02, 0.96, 0.88))
	var plaster_upper := MaterialLib.tex_mat("tex_plaster_timber", Vector2(3.6, 1.15), Color(1.04, 0.98, 0.90))
	var timber := MaterialLib.tex_mat("tex_dark_timber", Vector2(1.6, 1.2), Color(0.95, 0.88, 0.82))
	var oak := MaterialLib.tex_mat("tex_wood_planks", Vector2(1.4, 1.4), Color(0.96, 0.88, 0.80))
	var win_mat := MaterialLib.window_mat(1.12)

	# Front wall plane is Z = -4.10. Recessed doorway alcove: X in [2.80, 4.20], Z in [-4.85, -4.10].
	# Left Ground Wing: X in [-0.10, 2.80], Z in [-8.90, -4.10]
	MaterialLib.add_box(tavern, Vector3(1.35, 0.65, -6.50), Vector3(2.90, 1.30, 4.80), stone_base)
	MaterialLib.add_box(tavern, Vector3(1.35, 2.05, -6.50), Vector3(2.90, 1.50, 4.80), plaster)
	MaterialLib.add_collider(tavern, Vector3(1.35, 1.5, -6.50), Vector3(2.90, 3.2, 4.80), "TavernLeftWingCol")

	# Right Ground Wing: X in [4.20, 7.10], Z in [-8.90, -4.10]
	MaterialLib.add_box(tavern, Vector3(5.65, 0.65, -6.50), Vector3(2.90, 1.30, 4.80), stone_base)
	MaterialLib.add_box(tavern, Vector3(5.65, 2.05, -6.50), Vector3(2.90, 1.50, 4.80), plaster)
	MaterialLib.add_collider(tavern, Vector3(5.65, 1.5, -6.50), Vector3(2.90, 3.2, 4.80), "TavernRightWingCol")

	# Back block behind doorway alcove: X in [2.80, 4.20], Z in [-8.90, -4.85]
	MaterialLib.add_box(tavern, Vector3(3.50, 1.40, -6.88), Vector3(1.42, 2.80, 4.05), stone_base)
	MaterialLib.add_collider(tavern, Vector3(3.50, 1.5, -7.05), Vector3(1.50, 3.2, 4.10), "TavernBackCoreCol")

	# Header wall above recessed doorway (Y in [2.25, 2.80])
	MaterialLib.add_box(tavern, Vector3(3.50, 2.52, -4.48), Vector3(1.50, 0.56, 0.78), timber)

	# Second story overhanging timber jetty (classic medieval tavern silhouette!)
	MaterialLib.add_box(tavern, Vector3(3.50, 3.78, -6.42), Vector3(7.55, 2.05, 5.15), plaster_upper)
	MaterialLib.add_box(tavern, Vector3(3.50, 2.80, -3.86), Vector3(7.65, 0.24, 0.30), timber)

	# Steep terracotta shingled gable roof + stone chimney
	MaterialLib.add_pitched_roof(tavern, Vector3(3.50, 4.80, -6.42), 7.75, 5.45, 2.35, "tex_roof_terracotta", timber)
	MaterialLib.add_box(tavern, Vector3(6.15, 6.20, -6.80), Vector3(0.86, 2.8, 0.86), stone_base)
	MaterialLib.add_box(tavern, Vector3(6.15, 7.65, -6.80), Vector3(1.02, 0.20, 1.02), timber)

	# Timber corner columns & structural beams along front facade
	for x in [-0.10, 2.78, 4.22, 7.10]:
		MaterialLib.add_box(tavern, Vector3(x, 1.40, -4.08), Vector3(0.20, 2.80, 0.20), timber)

	# Recessed doorway wooden floor & warm interior vestibule backdrop (visible when door swings open!)
	MaterialLib.add_box(tavern, Vector3(3.50, 0.025, -4.45), Vector3(1.44, 0.05, 0.82), oak)
	var inner_glow := MaterialLib.emissive_mat(Color(1.0, 0.82, 0.48), Color(1.0, 0.68, 0.26), 2.4)
	MaterialLib.add_quad(tavern, Vector3(3.50, 1.15, -5.45), Vector2(1.45, 2.25), inner_glow, true, Vector3.ZERO, false)
	MaterialLib.add_omni(tavern, Vector3(3.50, 1.65, -5.15), Color(1.0, 0.72, 0.30), 3.6, 5.0)

	# Porch canopy roof over recessed doorway (high at Y=2.55, zero ground obstruction!)
	MaterialLib.add_box(tavern, Vector3(3.50, 2.52, -3.65), Vector3(2.55, 0.14, 1.10),
		MaterialLib.tex_mat("tex_roof_terracotta", Vector2(1.4, 0.7)), Vector3(16.0, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		MaterialLib.add_box(tavern, Vector3(3.50 + side * 1.02, 2.24, -3.88), Vector3(0.14, 0.48, 0.48),
			timber, Vector3(38.0, 0.0, 0.0))

	# Warm glowing mullioned windows (ground floor left/right + 3 upstairs windows)
	for wx in [1.35, 5.65]:
		MaterialLib.add_quad(tavern, Vector3(wx, 1.68, -4.07), Vector2(1.22, 1.32), win_mat, true, Vector3.ZERO, false)
		MaterialLib.add_box(tavern, Vector3(wx, 0.98, -3.96), Vector3(1.36, 0.14, 0.26), timber)
		MaterialLib.add_omni(tavern, Vector3(wx, 1.65, -3.62), Color(1.0, 0.72, 0.34), 1.05, 4.6)
	for wx in [1.20, 3.50, 5.80]:
		MaterialLib.add_quad(tavern, Vector3(wx, 3.82, -3.82), Vector2(1.08, 1.18), win_mat, true, Vector3.ZERO, false)
		MaterialLib.add_box(tavern, Vector3(wx, 3.18, -3.72), Vector3(1.22, 0.12, 0.22), timber)

	# Hanging pixel-art wooden Tavern Sign (ale mug + golden wheat) cleanly mounted above porch canopy
	var iron := MaterialLib.flat_mat(Color(0.16, 0.15, 0.18), 0.5, 0.65)
	MaterialLib.add_box(tavern, Vector3(4.82, 3.16, -3.52), Vector3(0.08, 0.08, 0.92), iron)
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_texture = ResourceLoader.load("res://assets/textures/tex_tavern_sign.png")
	sign_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sign_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sign_mat.alpha_scissor_threshold = 0.45
	sign_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sign_mat.roughness = 0.85
	MaterialLib.add_quad(tavern, Vector3(4.82, 2.72, -3.26), Vector2(1.18, 0.80), sign_mat, true, Vector3(0.0, -8.0, 0.0), true)

	# Flanking brass porch lanterns right outside doorway
	var glass := MaterialLib.emissive_mat(Color(1.0, 0.86, 0.50), Color(1.0, 0.68, 0.24), 2.55)
	for lx in [2.42, 4.58]:
		MaterialLib.add_box(tavern, Vector3(lx, 2.18, -3.96), Vector3(0.12, 0.10, 0.30), iron)
		MaterialLib.add_box(tavern, Vector3(lx, 1.96, -3.86), Vector3(0.22, 0.32, 0.22), glass, Vector3.ZERO, false)
		var porch_l := MaterialLib.add_omni(tavern, Vector3(lx, 1.92, -3.65), Color(1.0, 0.74, 0.36), 1.85, 6.8)
		_register_lantern(porch_l)

	# Hinged Pushable Oak Door (recessed inside alcove at Z = -4.76)
	tavern_door_pivot = Node3D.new()
	tavern_door_pivot.name = "TavernDoorPivot"
	tavern_door_pivot.position = Vector3(2.88, 0.0, -4.76)
	tavern.add_child(tavern_door_pivot)

	var door_mat := MaterialLib.tex_mat("tex_tavern_door", Vector2(1.0, 1.0), Color.WHITE, 0.82)
	# Door leaf extends from pivot X=0 to X=+1.24
	MaterialLib.add_box(tavern_door_pivot, Vector3(0.62, 1.12, 0.0), Vector3(1.24, 2.22, 0.10), door_mat)
	# Subtle emissive glow on the door's arched peep window
	var peep_glow := MaterialLib.emissive_mat(Color(1.0, 0.82, 0.44), Color(1.0, 0.68, 0.24), 1.25)
	MaterialLib.add_quad(tavern_door_pivot, Vector3(0.62, 1.38, 0.058), Vector2(0.42, 0.36), peep_glow, true, Vector3.ZERO, false)

	# Solid door leaf collider (disabled by DoorPortal as the door swings open)
	var door_blocker := MaterialLib.add_collider(tavern, Vector3(3.50, 1.1, -4.78), Vector3(1.36, 2.2, 0.14), "TavernDoorBlocker")

	# Recessed DoorPortal trigger: strictly inside alcove (Z in [-4.78, -4.18], X in [3.02, 3.98])
	tavern_portal = DoorPortal.new()
	tavern_portal.name = "TavernDoorPortal"
	tavern_portal.target_scene = &"tavern"
	tavern_portal.target_spawn = &"tavern_entry"
	tavern_portal.target_facing = &"up"
	tavern_portal.inward_direction = Vector2(0.0, -1.0)
	tavern_portal.min_alignment_dot = 0.68
	tavern_portal.required_push_time = 0.16
	tavern_portal.open_angle_deg = -84.0
	tavern_portal.door_pivot = tavern_door_pivot
	tavern_portal.door_blocker = door_blocker
	tavern_portal.position = Vector3(3.50, 1.0, -4.48)
	var trigger_cs := CollisionShape3D.new()
	var trigger_box := BoxShape3D.new()
	trigger_box.size = Vector3(0.96, 2.0, 0.60)
	trigger_cs.shape = trigger_box
	tavern_portal.add_child(trigger_cs)
	tavern.add_child(tavern_portal)


func _build_cottages_and_backdrop() -> void:
	var env_node := Node3D.new()
	env_node.name = "CottagesAndBackdrop"
	add_child(env_node)

	# 1. West Gatehouse Cottage (north of west entrance avenue)
	_build_cottage(env_node, Vector3(-7.4, 0.0, -4.2), Vector3(4.8, 3.2, 4.0), "tex_roof_slate", true)
	# 2. East Baker's Cottage (framing right side of town square)
	_build_cottage(env_node, Vector3(11.6, 0.0, -1.8), Vector3(4.4, 3.2, 5.2), "tex_roof_slate", true, -90.0)
	# 3. Background distant cottages & dusk mountain ridge silhouettes (for dreamy DOF depth!)
	_build_cottage(env_node, Vector3(-3.8, 0.0, -11.8), Vector3(4.6, 3.0, 3.8), "tex_roof_terracotta", false)
	_build_cottage(env_node, Vector3(10.6, 0.0, -10.6), Vector3(5.0, 3.4, 4.2), "tex_roof_slate", false)

	var ridge_mat := MaterialLib.flat_mat(Color(0.14, 0.14, 0.22), 1.0)
	var ridge_far := MaterialLib.flat_mat(Color(0.22, 0.18, 0.26), 1.0)
	for ridge in [
		[Vector3(-18.0, 4.5, -24.0), Vector3(20.0, 11.0, 8.0), ridge_mat],
		[Vector3(2.0, 5.5, -27.0), Vector3(26.0, 13.5, 9.0), ridge_far],
		[Vector3(22.0, 4.8, -23.0), Vector3(20.0, 11.5, 8.0), ridge_mat],
	]:
		var prism := PrismMesh.new()
		prism.size = ridge[1]
		prism.material = ridge[2]
		var mi := MeshInstance3D.new()
		mi.mesh = prism
		mi.position = ridge[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		env_node.add_child(mi)


func _build_cottage(parent: Node3D, origin: Vector3, size: Vector3, roof_tex: String,
		add_col: bool, rot_y_deg: float = 0.0) -> void:
	var root := Node3D.new()
	root.position = origin
	root.rotation_degrees.y = rot_y_deg
	parent.add_child(root)

	var stone := MaterialLib.tex_mat("tex_stone_wall", Vector2(2.2, 0.7), Color(0.92, 0.88, 0.84))
	var plaster := MaterialLib.tex_mat("tex_plaster_timber", Vector2(2.2, 1.3), Color(0.96, 0.91, 0.84))
	var timber := MaterialLib.tex_mat("tex_dark_timber", Vector2(1.4, 1.0), Color(0.90, 0.82, 0.75))
	var win := MaterialLib.window_mat(1.05)

	MaterialLib.add_box(root, Vector3(0.0, 0.55, 0.0), Vector3(size.x, 1.1, size.z), stone)
	MaterialLib.add_box(root, Vector3(0.0, 1.1 + (size.y - 1.1) * 0.5, 0.0), Vector3(size.x, size.y - 1.1, size.z), plaster)
	MaterialLib.add_pitched_roof(root, Vector3(0.0, size.y, 0.0), size.x + 0.25, size.z + 0.35, 1.85, roof_tex, timber)

	# Glowing front windows
	var front_z := size.z * 0.5 + 0.04
	MaterialLib.add_quad(root, Vector3(-size.x * 0.24, 1.75, front_z), Vector2(0.95, 1.08), win, true, Vector3.ZERO, false)
	MaterialLib.add_quad(root, Vector3(size.x * 0.24, 1.75, front_z), Vector2(0.95, 1.08), win, true, Vector3.ZERO, false)
	MaterialLib.add_omni(root, Vector3(0.0, 1.8, front_z + 0.6), Color(1.0, 0.70, 0.34), 1.5, 5.5)

	if add_col:
		MaterialLib.add_collider(root, Vector3(0.0, 1.5, 0.0), Vector3(size.x + 0.12, 3.2, size.z + 0.12), "CottageCol")


func _build_street_props_and_foliage() -> void:
	var props := Node3D.new()
	props.name = "StreetPropsAndFoliage"
	add_child(props)

	# Warm streetlamp posts along the entrance & market square waterfront
	for lp in [
		Vector3(-5.3, 0.0, 3.85),
		Vector3(1.5, 0.0, 3.85),
		Vector3(6.8, 0.0, 3.85),
		Vector3(8.5, 0.0, -3.2),
		Vector3(-5.2, 0.0, -1.6),
	]:
		var l := MaterialLib.add_lantern_post(props, lp, 2.55, 2.15, 7.6, true)
		_register_lantern(l)

	# Cozy wooden bench facing the reflecting pool
	var oak := MaterialLib.tex_mat("tex_wood_planks", Vector2(1.2, 0.5), Color(0.92, 0.80, 0.68))
	var timber := MaterialLib.tex_mat("tex_dark_timber", Vector2(1.0, 0.5))
	MaterialLib.add_box(props, Vector3(4.2, 0.44, 3.42), Vector3(1.75, 0.10, 0.52), oak)
	MaterialLib.add_box(props, Vector3(4.2, 0.74, 3.64), Vector3(1.75, 0.34, 0.08), oak)
	MaterialLib.add_box(props, Vector3(3.52, 0.22, 3.42), Vector3(0.14, 0.44, 0.46), timber)
	MaterialLib.add_box(props, Vector3(4.88, 0.22, 3.42), Vector3(0.14, 0.44, 0.46), timber)
	MaterialLib.add_collider(props, Vector3(4.2, 0.6, 3.48), Vector3(1.85, 1.2, 0.65), "BenchCol")

	# Tavern side oak barrels & crates (placed off to the right edge so front wall-slide stays 100% clear!)
	for bp in [Vector3(7.55, 0.0, -3.55), Vector3(8.18, 0.0, -3.72), Vector3(-4.45, 0.0, -2.55)]:
		MaterialLib.add_barrel(props, bp)
		MaterialLib.add_collider(props, bp + Vector3(0.0, 0.5, 0.0), Vector3(0.68, 1.1, 0.68), "BarrelCol")

	# Timber crate stack near East Cottage
	var crate_mat := MaterialLib.tex_mat("tex_wood_planks", Vector2(1.0, 1.0), Color(0.96, 0.84, 0.66))
	MaterialLib.add_box(props, Vector3(8.55, 0.38, 1.45), Vector3(0.76, 0.76, 0.76), crate_mat)
	MaterialLib.add_box(props, Vector3(8.62, 1.04, 1.42), Vector3(0.56, 0.56, 0.56), crate_mat, Vector3(0.0, 18.0, 0.0))
	MaterialLib.add_collider(props, Vector3(8.58, 0.6, 1.45), Vector3(0.86, 1.4, 0.86), "CrateCol")

	# Lush layered 3D pixel trees (green & warm golden-autumn mix) framing foreground, midground & background
	var trees := [
		[Vector3(-10.4, 0.0, -2.2), 1.15, true, true],
		[Vector3(-4.2, 0.0, -6.2), 1.08, false, true],
		[Vector3(-1.8, 0.0, -10.8), 1.32, true, false],
		[Vector3(8.6, 0.0, -6.4), 1.22, true, true],
		[Vector3(10.2, 0.0, 2.8), 1.12, false, true],
		[Vector3(-9.8, 0.0, 4.0), 1.05, false, true],
		# Foreground trees across the reflecting basin (create rich near-DOF blur depth at edges!)
		[Vector3(-10.8, -0.1, 9.2), 1.24, true, false],
		[Vector3(6.8, -0.1, 9.4), 1.32, false, false],
		# Background forest edge
		[Vector3(-11.5, 0.0, -11.5), 1.45, false, false],
		[Vector3(3.8, 0.0, -13.2), 1.42, false, false],
		[Vector3(13.8, 0.0, -8.8), 1.38, true, false],
	]
	for t in trees:
		MaterialLib.add_pixel_tree(props, t[0], t[1], t[2], t[3])

	# Cozy bushes & flowerbeds along paths & stone embankments
	var bushes := [
		[Vector3(-9.4, 0.0, -0.9), 0.95, true],
		[Vector3(-9.4, 0.0, 3.65), 0.90, false],
		[Vector3(-4.0, 0.0, -0.6), 0.85, false],
		[Vector3(-0.35, 0.0, -4.4), 0.88, true],
		[Vector3(7.4, 0.0, -4.6), 0.95, false],
		[Vector3(8.8, 0.0, 3.3), 0.92, true],
		[Vector3(-6.4, 0.0, 3.8), 0.78, false],
		[Vector3(0.7, 0.0, 3.8), 0.78, true],
	]
	for b in bushes:
		MaterialLib.add_bush(props, b[0], b[1], b[2])


func _build_dusk_fireflies() -> void:
	var particles := CPUParticles3D.new()
	particles.name = "DuskFireflies"
	particles.position = Vector3(0.5, 1.8, -0.5)
	particles.amount = 42
	particles.lifetime = 4.6
	particles.preprocess = 2.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(11.0, 1.6, 7.5)
	particles.gravity = Vector3(0.0, 0.04, 0.0)
	particles.initial_velocity_min = 0.08
	particles.initial_velocity_max = 0.24
	particles.direction = Vector3(0.2, 0.3, 0.0)
	particles.spread = 180.0

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.86, 0.42)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.32)
	mat.emission_energy_multiplier = 4.2
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	quad.material = mat
	particles.mesh = quad
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)


func _build_boundary_colliders() -> void:
	var bounds := Node3D.new()
	bounds.name = "MapBoundaryColliders"
	add_child(bounds)
	MaterialLib.add_collider(bounds, Vector3(-11.4, 1.5, 0.0), Vector3(1.0, 4.0, 22.0), "WestBound")
	MaterialLib.add_collider(bounds, Vector3(10.8, 1.5, 0.0), Vector3(1.0, 4.0, 22.0), "EastBound")
	MaterialLib.add_collider(bounds, Vector3(0.0, 1.5, -10.4), Vector3(24.0, 4.0, 1.0), "NorthBound")


func _register_lantern(l: OmniLight3D) -> void:
	_lantern_lights.append(l)
	_lantern_base_energy.append(l.light_energy)
