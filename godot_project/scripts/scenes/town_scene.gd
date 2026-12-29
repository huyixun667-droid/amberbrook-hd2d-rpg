extends Node3D
## Amberbrook Town (琥珀溪镇) — Integrated HD-2D Golden-Dusk Riverfront Town (Stages 1 + 3 + 4 Rig).
## Spatial flow:
## - West Entrance Archway -> Cobblestone Avenue (Guard Alan & Herbalist Fiona) -> Stone Bridge
## - East Market Square (Mayor Otto & Blacksmith Grey) -> Golden Sheaf Tavern (recessed push door -> Stage 2)
## - North Bioluminescent Forest Archway (X=8.45, Z=-7.2) -> Stage 4 Forest Trail -> Stage 5 Boss Battle.

const WATER_SHADER := preload("res://shaders/water_surface.gdshader")
const RENDER_RIG_SCENE := preload("res://modules/rendering/HD2DRenderRig.tscn")
const TOWN_NPCS_SCENE := preload("res://modules/town_npcs/TownNPCGroup.tscn")
const FONT_PATH := "res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"

const SPAWNS := {
	&"town_entrance": Vector3(-6.8, 0.0, 1.45),
	&"tavern_exit": Vector3(3.5, 0.0, -2.92),
	&"forest_return": Vector3(8.45, 0.0, -4.55),
	&"default": Vector3(-6.8, 0.0, 1.45),
}

@onready var player: PlayerController = $Player
@onready var camera_rig: HD2DCameraRig = $CameraRig
@onready var hud: TownHUD = $TownHUD

var render_rig: HD2DRenderRig
var town_npcs: TownNPCGroup
var tavern_portal: DoorPortal
var tavern_door_pivot: Node3D
var forest_portal_area: Area3D
var _forest_prompt: Label3D
var _player_near_forest: bool = false
var _forest_triggered: bool = false
var _lantern_lights: Array[OmniLight3D] = []
var _lantern_base_energy: Array[float] = []
var _elapsed: float = 0.0
var _font: Font


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font

	_setup_render_rig_and_sun()
	_build_ground_and_canal()
	_build_stone_bridge()
	_build_entrance_archway()
	_build_tavern()
	_build_forest_north_archway()
	_build_cottages_and_backdrop()
	_build_street_props_and_foliage()
	_build_dusk_fireflies()
	_build_boundary_colliders()
	_mount_town_npcs()

	var sub := "已平息古林异象 · 和平的琥珀溪" if GameState.boss_defeated else "薄暮水岸小镇 · 推门进酒馆 · 北行入幽光林道"
	hud.set_location("琥珀溪镇 · Amberbrook", sub)

	var spawn_id := GameState.next_spawn_id
	var pos: Vector3 = SPAWNS.get(spawn_id, SPAWNS[&"town_entrance"])
	player.global_position = pos
	player.surface_type = &"stone"
	player.walk_bounds = Rect2(-10.8, -9.8, 21.4, 14.2)

	if spawn_id == &"tavern_exit" or spawn_id == &"forest_return":
		player.set_facing(&"down")
		player.set_door_cooldown(1.0)
	else:
		player.set_facing(GameState.next_facing if GameState.next_facing != &"" else &"right")

	camera_rig.follow_bounds = Rect2(-6.6, -6.4, 15.2, 8.6)
	camera_rig.snap_to_target()
	if render_rig != null and camera_rig.camera != null:
		render_rig.bind_camera(camera_rig.camera)

	GameState.current_scene_id = &"town"
	AudioManager.play_bgm(&"bgm_town", 0.8)


func _process(delta: float) -> void:
	_elapsed += delta
	for i in _lantern_lights.size():
		var base := _lantern_base_energy[i]
		_lantern_lights[i].light_energy = base + 0.16 * sin(_elapsed * 3.8 + i * 1.7) + 0.08 * sin(_elapsed * 7.4 + i * 2.3)

	if _forest_prompt != null:
		_forest_prompt.position.y = 2.68 + sin(_elapsed * 3.2) * 0.06
		_forest_prompt.modulate = Color(0.76, 1.0, 0.94, 1.0) if _player_near_forest else Color(0.60, 0.94, 0.88, 0.88)


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near_forest or _forest_triggered:
		return
	if GameState.is_dialogue_active or GameState.is_transitioning:
		return
	if player.door_cooldown > 0.0:
		return
	var triggered := false
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		triggered = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			triggered = true
	if triggered:
		_enter_forest_trail()
		get_viewport().set_input_as_handled()


func _setup_render_rig_and_sun() -> void:
	render_rig = RENDER_RIG_SCENE.instantiate() as HD2DRenderRig
	render_rig.name = "HD2DRenderRig"
	render_rig.active_preset = HD2DRenderRig.Preset.TOWN_WARM
	add_child(render_rig)
	render_rig.apply_preset(HD2DRenderRig.Preset.TOWN_WARM)

	var sun := DirectionalLight3D.new()
	sun.name = "DuskSun"
	sun.rotation_degrees = Vector3(-29.0, -132.0, 0.0)
	sun.light_color = Color(1.0, 0.72, 0.44)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 62.0
	sun.shadow_blur = 1.6
	add_child(sun)


func _mount_town_npcs() -> void:
	town_npcs = TOWN_NPCS_SCENE.instantiate() as TownNPCGroup
	town_npcs.name = "TownNPCGroup"
	town_npcs.hud_offset = Vector2(22, 86)
	add_child(town_npcs)

	# Carefully placed away from walls, canal, props, and Tavern front wall-slide lane (Z=-4.10)
	town_npcs.configure_positions({
		"alan": Vector3(-6.2, 0.0, -0.75),
		"fiona": Vector3(-4.5, 0.0, 2.85),
		"otto": Vector3(2.35, 0.0, 0.55),
		"grey": Vector3(6.8, 0.0, 0.85),
	})

	town_npcs.npc_dialogue_started.connect(func(_id: String):
		GameState.is_dialogue_active = true
	)
	town_npcs.npc_dialogue_ended.connect(func(_id: String):
		GameState.is_dialogue_active = false
	)


func _build_ground_and_canal() -> void:
	var ground := Node3D.new()
	ground.name = "GroundAndCanal"
	add_child(ground)

	var grass_mat := MaterialLib.tex_mat("tex_grass_dusk", Vector2(14.0, 14.0), Color(0.95, 0.92, 0.88), 0.95)
	var cobble_mat := MaterialLib.tex_mat("tex_cobblestone", Vector2(4.2, 3.2), Color(1.0, 0.96, 0.90), 0.88)
	var plaza_mat := MaterialLib.tex_mat("tex_plaza_stone", Vector2(4.0, 3.4), Color(1.0, 0.95, 0.88), 0.86)
	var wall_stone := MaterialLib.tex_mat("tex_stone_wall", Vector2(5.0, 1.0), Color(0.92, 0.88, 0.84), 0.92)
	var curb_mat := MaterialLib.tex_mat("tex_stone_wall", Vector2(3.0, 0.6), Color(1.04, 0.98, 0.92), 0.88)

	MaterialLib.add_quad(ground, Vector3(0.0, -0.78, 0.0), Vector2(64.0, 56.0),
		MaterialLib.flat_mat(Color(0.07, 0.12, 0.15), 0.96))

	MaterialLib.add_box(ground, Vector3(-12.6, -0.40, -6.85), Vector3(18.8, 0.80, 22.3), grass_mat)
	MaterialLib.add_box(ground, Vector3(10.9, -0.40, -6.85), Vector3(22.2, 0.80, 22.3), grass_mat)
	MaterialLib.add_box(ground, Vector3(0.0, -0.32, 14.5), Vector3(52.0, 0.86, 11.8), grass_mat)

	# West cobblestone entrance avenue
	MaterialLib.add_quad(ground, Vector3(-6.8, 0.01, 1.4), Vector2(7.2, 4.6), cobble_mat)
	MaterialLib.add_quad(ground, Vector3(-11.4, 0.01, 1.4), Vector2(4.2, 3.6), cobble_mat)
	# East main market square & tavern forecourt
	MaterialLib.add_quad(ground, Vector3(4.6, 0.01, 0.05), Vector2(9.6, 8.2), plaza_mat)
	# North cobblestone path leading past the Tavern to the Bioluminescent Forest Archway
	MaterialLib.add_quad(ground, Vector3(8.45, 0.015, -5.6), Vector2(2.4, 5.8),
		MaterialLib.tex_mat("tex_cobblestone", Vector2(1.4, 3.2), Color(0.88, 0.96, 0.95), 0.88))
	# Stone curb framing the tavern forecourt
	MaterialLib.add_box(ground, Vector3(3.5, 0.03, -3.55), Vector3(7.4, 0.06, 1.15),
		MaterialLib.tex_mat("tex_cobblestone", Vector2(3.6, 0.7), Color(1.04, 0.98, 0.90), 0.85))

	# Stone canal embankment walls & coping stones
	MaterialLib.add_box(ground, Vector3(-3.32, -0.22, -4.85), Vector3(0.28, 1.0, 18.3), wall_stone)
	MaterialLib.add_box(ground, Vector3(-0.08, -0.22, -4.85), Vector3(0.28, 1.0, 18.3), wall_stone)
	MaterialLib.add_box(ground, Vector3(-7.6, -0.22, 4.30), Vector3(8.8, 1.0, 0.34), wall_stone)
	MaterialLib.add_box(ground, Vector3(4.8, -0.22, 4.30), Vector3(10.0, 1.0, 0.34), wall_stone)
	MaterialLib.add_box(ground, Vector3(-7.6, 0.24, 4.24), Vector3(8.6, 0.26, 0.26), curb_mat)
	MaterialLib.add_box(ground, Vector3(4.8, 0.24, 4.24), Vector3(9.8, 0.26, 0.26), curb_mat)

	# Reflective Water Surface (Canal + Foreground Reflecting Basin, 100% WebGL2 compatible!)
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

	MaterialLib.add_quad(ground, Vector3(-1.7, -0.30, -3.6), Vector2(3.15, 16.4), water_mat, false, Vector3.ZERO, false)
	MaterialLib.add_quad(ground, Vector3(-0.2, -0.30, 6.45), Vector2(26.0, 4.6), water_mat, false, Vector3.ZERO, false)

	MaterialLib.add_collider(ground, Vector3(-1.7, 1.0, -7.0), Vector3(3.0, 3.0, 14.0), "CanalNorthCol")
	MaterialLib.add_collider(ground, Vector3(-1.7, 1.0, 3.55), Vector3(3.0, 3.0, 1.5), "CanalSouthCol")
	MaterialLib.add_collider(ground, Vector3(0.0, 1.0, 6.4), Vector3(28.0, 3.0, 4.35), "SouthBasinCol")


func _build_stone_bridge() -> void:
	var bridge := Node3D.new()
	bridge.name = "StoneBridge"
	add_child(bridge)

	var deck_mat := MaterialLib.tex_mat("tex_plaza_stone", Vector2(2.0, 1.5), Color(1.04, 0.98, 0.92), 0.84)
	var stone_mat := MaterialLib.tex_mat("tex_stone_wall", Vector2(2.2, 0.8), Color(0.95, 0.90, 0.84), 0.90)

	MaterialLib.add_box(bridge, Vector3(-1.7, -0.08, 1.4), Vector3(3.7, 0.22, 2.85), deck_mat)
	MaterialLib.add_box(bridge, Vector3(-3.0, -0.34, 1.4), Vector3(0.55, 0.56, 2.95), stone_mat)
	MaterialLib.add_box(bridge, Vector3(-0.4, -0.34, 1.4), Vector3(0.55, 0.56, 2.95), stone_mat)
	MaterialLib.add_box(bridge, Vector3(-1.7, 0.34, 0.02), Vector3(3.5, 0.56, 0.24), stone_mat)
	MaterialLib.add_box(bridge, Vector3(-1.7, 0.34, 2.78), Vector3(3.5, 0.56, 0.24), stone_mat)
	MaterialLib.add_collider(bridge, Vector3(-1.7, 0.8, -0.02), Vector3(3.3, 2.0, 0.28), "BridgeNorthParapet")
	MaterialLib.add_collider(bridge, Vector3(-1.7, 0.8, 2.82), Vector3(3.3, 2.0, 0.28), "BridgeSouthParapet")

	for p in [
		Vector3(-3.25, 0.0, 0.02),
		Vector3(-0.15, 0.0, 0.02),
		Vector3(-3.25, 0.0, 2.78),
		Vector3(-0.15, 0.0, 2.78),
	]:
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

	MaterialLib.add_box(gate, Vector3(-8.8, 1.45, -0.35), Vector3(0.88, 2.9, 0.88), stone)
	MaterialLib.add_box(gate, Vector3(-8.8, 1.45, 3.15), Vector3(0.88, 2.9, 0.88), stone)
	MaterialLib.add_collider(gate, Vector3(-8.8, 1.2, -0.35), Vector3(0.92, 2.6, 0.92), "GateNorthPierCol")
	MaterialLib.add_collider(gate, Vector3(-8.8, 1.2, 3.15), Vector3(0.92, 2.6, 0.92), "GateSouthPierCol")

	MaterialLib.add_box(gate, Vector3(-8.8, 2.92, 1.4), Vector3(0.65, 0.34, 4.4), timber)
	MaterialLib.add_box(gate, Vector3(-8.48, 3.32, 1.4), Vector3(0.95, 0.18, 4.8), roof, Vector3(0.0, 0.0, -24.0))
	MaterialLib.add_box(gate, Vector3(-9.12, 3.32, 1.4), Vector3(0.95, 0.18, 4.8), roof, Vector3(0.0, 0.0, 24.0))

	MaterialLib.add_cylinder(gate, Vector3(-8.8, 2.62, 1.4), 0.025, 0.025, 0.35, iron, 6)
	MaterialLib.add_box(gate, Vector3(-8.8, 2.32, 1.4), Vector3(0.28, 0.36, 0.28), glass, Vector3.ZERO, false)
	var gate_light := MaterialLib.add_omni(gate, Vector3(-8.8, 2.25, 1.4), Color(1.0, 0.72, 0.34), 2.35, 8.2)
	_register_lantern(gate_light)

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
	MaterialLib.add_box(tavern, Vector3(1.35, 0.65, -6.50), Vector3(2.90, 1.30, 4.80), stone_base)
	MaterialLib.add_box(tavern, Vector3(1.35, 2.05, -6.50), Vector3(2.90, 1.50, 4.80), plaster)
	MaterialLib.add_collider(tavern, Vector3(1.35, 1.5, -6.50), Vector3(2.90, 3.2, 4.80), "TavernLeftWingCol")

	MaterialLib.add_box(tavern, Vector3(5.65, 0.65, -6.50), Vector3(2.90, 1.30, 4.80), stone_base)
	MaterialLib.add_box(tavern, Vector3(5.65, 2.05, -6.50), Vector3(2.90, 1.50, 4.80), plaster)
	MaterialLib.add_collider(tavern, Vector3(5.65, 1.5, -6.50), Vector3(2.90, 3.2, 4.80), "TavernRightWingCol")

	MaterialLib.add_box(tavern, Vector3(3.50, 1.40, -6.88), Vector3(1.42, 2.80, 4.05), stone_base)
	MaterialLib.add_collider(tavern, Vector3(3.50, 1.5, -7.05), Vector3(1.50, 3.2, 4.10), "TavernBackCoreCol")

	MaterialLib.add_box(tavern, Vector3(3.50, 2.52, -4.48), Vector3(1.50, 0.56, 0.78), timber)

	MaterialLib.add_box(tavern, Vector3(3.50, 3.78, -6.42), Vector3(7.55, 2.05, 5.15), plaster_upper)
	MaterialLib.add_box(tavern, Vector3(3.50, 2.80, -3.86), Vector3(7.65, 0.24, 0.30), timber)

	MaterialLib.add_pitched_roof(tavern, Vector3(3.50, 4.80, -6.42), 7.75, 5.45, 2.35, "tex_roof_terracotta", timber)
	MaterialLib.add_box(tavern, Vector3(6.15, 6.20, -6.80), Vector3(0.86, 2.8, 0.86), stone_base)
	MaterialLib.add_box(tavern, Vector3(6.15, 7.65, -6.80), Vector3(1.02, 0.20, 1.02), timber)

	for x in [-0.10, 2.78, 4.22, 7.10]:
		MaterialLib.add_box(tavern, Vector3(x, 1.40, -4.08), Vector3(0.20, 2.80, 0.20), timber)

	MaterialLib.add_box(tavern, Vector3(3.50, 0.025, -4.45), Vector3(1.44, 0.05, 0.82), oak)
	var inner_glow := MaterialLib.emissive_mat(Color(1.0, 0.82, 0.48), Color(1.0, 0.68, 0.26), 2.4)
	MaterialLib.add_quad(tavern, Vector3(3.50, 1.15, -5.45), Vector2(1.45, 2.25), inner_glow, true, Vector3.ZERO, false)
	MaterialLib.add_omni(tavern, Vector3(3.50, 1.65, -5.15), Color(1.0, 0.72, 0.30), 3.6, 5.0)

	MaterialLib.add_box(tavern, Vector3(3.50, 2.52, -3.65), Vector3(2.55, 0.14, 1.10),
		MaterialLib.tex_mat("tex_roof_terracotta", Vector2(1.4, 0.7)), Vector3(16.0, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		MaterialLib.add_box(tavern, Vector3(3.50 + side * 1.02, 2.24, -3.88), Vector3(0.14, 0.48, 0.48),
			timber, Vector3(38.0, 0.0, 0.0))

	for wx in [1.35, 5.65]:
		MaterialLib.add_quad(tavern, Vector3(wx, 1.68, -4.07), Vector2(1.22, 1.32), win_mat, true, Vector3.ZERO, false)
		MaterialLib.add_box(tavern, Vector3(wx, 0.98, -3.96), Vector3(1.36, 0.14, 0.26), timber)
		MaterialLib.add_omni(tavern, Vector3(wx, 1.65, -3.62), Color(1.0, 0.72, 0.34), 1.05, 4.6)
	for wx in [1.20, 3.50, 5.80]:
		MaterialLib.add_quad(tavern, Vector3(wx, 3.82, -3.82), Vector2(1.08, 1.18), win_mat, true, Vector3.ZERO, false)
		MaterialLib.add_box(tavern, Vector3(wx, 3.18, -3.72), Vector3(1.22, 0.12, 0.22), timber)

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

	var glass := MaterialLib.emissive_mat(Color(1.0, 0.86, 0.50), Color(1.0, 0.68, 0.24), 2.55)
	for lx in [2.42, 4.58]:
		MaterialLib.add_box(tavern, Vector3(lx, 2.18, -3.96), Vector3(0.12, 0.10, 0.30), iron)
		MaterialLib.add_box(tavern, Vector3(lx, 1.96, -3.86), Vector3(0.22, 0.32, 0.22), glass, Vector3.ZERO, false)
		var porch_l := MaterialLib.add_omni(tavern, Vector3(lx, 1.92, -3.65), Color(1.0, 0.74, 0.36), 1.85, 6.8)
		_register_lantern(porch_l)

	tavern_door_pivot = Node3D.new()
	tavern_door_pivot.name = "TavernDoorPivot"
	tavern_door_pivot.position = Vector3(2.88, 0.0, -4.76)
	tavern.add_child(tavern_door_pivot)

	var door_mat := MaterialLib.tex_mat("tex_tavern_door", Vector2(1.0, 1.0), Color.WHITE, 0.82)
	MaterialLib.add_box(tavern_door_pivot, Vector3(0.62, 1.12, 0.0), Vector3(1.24, 2.22, 0.10), door_mat)
	var peep_glow := MaterialLib.emissive_mat(Color(1.0, 0.82, 0.44), Color(1.0, 0.68, 0.24), 1.25)
	MaterialLib.add_quad(tavern_door_pivot, Vector3(0.62, 1.38, 0.058), Vector2(0.42, 0.36), peep_glow, true, Vector3.ZERO, false)

	var door_blocker := MaterialLib.add_collider(tavern, Vector3(3.50, 1.1, -4.78), Vector3(1.36, 2.2, 0.14), "TavernDoorBlocker")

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


func _build_forest_north_archway() -> void:
	var arch := Node3D.new()
	arch.name = "ForestTrailArchway"
	arch.position = Vector3(8.45, 0.0, -7.2)
	add_child(arch)

	var mossy_stone := MaterialLib.tex_mat("tex_stone_wall", Vector2(1.0, 2.0), Color(0.76, 0.88, 0.84), 0.90)
	var timber := MaterialLib.tex_mat("tex_dark_timber", Vector2(2.0, 0.6), Color(0.78, 0.84, 0.80))
	var cyan_glow := MaterialLib.emissive_mat(Color(0.45, 1.0, 0.92), Color(0.18, 0.92, 0.84), 2.8)
	var rune_mat := MaterialLib.emissive_mat(Color(0.35, 0.95, 0.88), Color(0.15, 0.85, 0.82), 1.8)

	# Flanking mossy stone pillars (open 1.8m lane between them!)
	MaterialLib.add_box(arch, Vector3(-1.15, 1.35, 0.0), Vector3(0.56, 2.7, 0.56), mossy_stone)
	MaterialLib.add_box(arch, Vector3(1.15, 1.35, 0.0), Vector3(0.56, 2.7, 0.56), mossy_stone)
	MaterialLib.add_collider(arch, Vector3(-1.15, 1.2, 0.0), Vector3(0.62, 2.6, 0.62), "ForestArchLeftCol")
	MaterialLib.add_collider(arch, Vector3(1.15, 1.2, 0.0), Vector3(0.62, 2.6, 0.62), "ForestArchRightCol")

	# Timber crossbeam + glowing runestone keystone
	MaterialLib.add_box(arch, Vector3(0.0, 2.72, 0.0), Vector3(3.0, 0.30, 0.62), timber)
	MaterialLib.add_box(arch, Vector3(0.0, 2.28, 0.0), Vector3(0.34, 0.42, 0.34), cyan_glow, Vector3.ZERO, false)

	# Glowing cyan bioluminescent guide stones flanking the lane entry
	for sx in [-1.05, 1.05]:
		MaterialLib.add_box(arch, Vector3(sx, 0.24, 1.15), Vector3(0.28, 0.48, 0.28), mossy_stone)
		MaterialLib.add_box(arch, Vector3(sx, 0.52, 1.15), Vector3(0.18, 0.14, 0.18), rune_mat, Vector3.ZERO, false)

	# Soft bioluminescent teal beacon light beckoning toward Stage 4 Forest Trail
	var beacon := MaterialLib.add_omni(arch, Vector3(0.0, 2.0, 0.35), Color(0.26, 0.94, 0.86), 2.3, 8.5)
	_register_lantern(beacon)

	# Crisp floating Chinese signboard
	_forest_prompt = Label3D.new()
	_forest_prompt.name = "ForestArchPrompt"
	_forest_prompt.text = "幽光林道入口 · [E]/走入"
	_forest_prompt.position = Vector3(0.0, 2.68, 0.42)
	_forest_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_forest_prompt.shaded = false
	_forest_prompt.no_depth_test = true
	_forest_prompt.font = _font
	_forest_prompt.font_size = 28
	_forest_prompt.pixel_size = 0.0064
	_forest_prompt.modulate = Color(0.68, 0.98, 0.92, 0.95)
	_forest_prompt.outline_modulate = Color(0.04, 0.10, 0.12, 0.98)
	_forest_prompt.outline_size = 10
	arch.add_child(_forest_prompt)

	# Walk-in & Clickable Trigger Area
	forest_portal_area = Area3D.new()
	forest_portal_area.name = "ForestPortalArea"
	forest_portal_area.position = Vector3(0.0, 1.0, 0.15)
	forest_portal_area.collision_layer = 2
	forest_portal_area.collision_mask = 1
	forest_portal_area.input_ray_pickable = true
	forest_portal_area.body_entered.connect(_on_forest_area_entered)
	forest_portal_area.body_exited.connect(_on_forest_area_exited)
	forest_portal_area.input_event.connect(_on_forest_area_clicked)
	arch.add_child(forest_portal_area)

	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.2, 1.5)
	cs.shape = box
	forest_portal_area.add_child(cs)


func _on_forest_area_entered(body: Node3D) -> void:
	if body == player or body.is_in_group("player"):
		_player_near_forest = true
		if player.door_cooldown <= 0.0 and not GameState.is_dialogue_active:
			_enter_forest_trail()


func _on_forest_area_exited(body: Node3D) -> void:
	if body == player or body.is_in_group("player"):
		_player_near_forest = false


func _on_forest_area_clicked(_cam: Node, event: InputEvent, _pos: Vector3, _n: Vector3, _idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not GameState.is_dialogue_active and not GameState.is_transitioning:
			_enter_forest_trail()


func _enter_forest_trail() -> void:
	if _forest_triggered or GameState.is_transitioning:
		return
	_forest_triggered = true
	player.movement_enabled = false
	player.state = PlayerController.State.TRANSITION
	SceneRouter.transition_to(&"forest", &"from_town", &"up", 0.36)


func _build_cottages_and_backdrop() -> void:
	var env_node := Node3D.new()
	env_node.name = "CottagesAndBackdrop"
	add_child(env_node)

	_build_cottage(env_node, Vector3(-7.4, 0.0, -4.2), Vector3(4.8, 3.2, 4.0), "tex_roof_slate", true)
	_build_cottage(env_node, Vector3(12.2, 0.0, -1.6), Vector3(4.4, 3.2, 5.2), "tex_roof_slate", true, -90.0)
	_build_cottage(env_node, Vector3(-3.8, 0.0, -11.8), Vector3(4.6, 3.0, 3.8), "tex_roof_terracotta", false)
	_build_cottage(env_node, Vector3(12.8, 0.0, -10.8), Vector3(5.0, 3.4, 4.2), "tex_roof_slate", false)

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

	for lp in [
		Vector3(-5.3, 0.0, 3.85),
		Vector3(1.5, 0.0, 3.85),
		Vector3(6.8, 0.0, 3.85),
		Vector3(7.35, 0.0, -3.55),
		Vector3(-5.2, 0.0, -1.6),
	]:
		var l := MaterialLib.add_lantern_post(props, lp, 2.55, 2.15, 7.6, true)
		_register_lantern(l)

	var oak := MaterialLib.tex_mat("tex_wood_planks", Vector2(1.2, 0.5), Color(0.92, 0.80, 0.68))
	var timber := MaterialLib.tex_mat("tex_dark_timber", Vector2(1.0, 0.5))
	MaterialLib.add_box(props, Vector3(4.2, 0.44, 3.42), Vector3(1.75, 0.10, 0.52), oak)
	MaterialLib.add_box(props, Vector3(4.2, 0.74, 3.64), Vector3(1.75, 0.34, 0.08), oak)
	MaterialLib.add_box(props, Vector3(3.52, 0.22, 3.42), Vector3(0.14, 0.44, 0.46), timber)
	MaterialLib.add_box(props, Vector3(4.88, 0.22, 3.42), Vector3(0.14, 0.44, 0.46), timber)
	MaterialLib.add_collider(props, Vector3(4.2, 0.6, 3.48), Vector3(1.85, 1.2, 0.65), "BenchCol")

	# Barrels shifted off the North Forest Trail lane so path to archway is wide open
	for bp in [Vector3(8.2, 0.0, 2.45), Vector3(8.82, 0.0, 2.25), Vector3(-4.45, 0.0, -2.55)]:
		MaterialLib.add_barrel(props, bp)
		MaterialLib.add_collider(props, bp + Vector3(0.0, 0.5, 0.0), Vector3(0.68, 1.1, 0.68), "BarrelCol")

	var crate_mat := MaterialLib.tex_mat("tex_wood_planks", Vector2(1.0, 1.0), Color(0.96, 0.84, 0.66))
	MaterialLib.add_box(props, Vector3(8.85, 0.38, 1.25), Vector3(0.76, 0.76, 0.76), crate_mat)
	MaterialLib.add_box(props, Vector3(8.92, 1.04, 1.22), Vector3(0.56, 0.56, 0.56), crate_mat, Vector3(0.0, 18.0, 0.0))
	MaterialLib.add_collider(props, Vector3(8.88, 0.6, 1.25), Vector3(0.86, 1.4, 0.86), "CrateCol")

	var trees := [
		[Vector3(-10.4, 0.0, -2.2), 1.15, true, true],
		[Vector3(-4.2, 0.0, -6.2), 1.08, false, true],
		[Vector3(-1.8, 0.0, -10.8), 1.32, true, false],
		[Vector3(11.4, 0.0, -6.4), 1.22, true, true],
		[Vector3(10.6, 0.0, 2.8), 1.12, false, true],
		[Vector3(-9.8, 0.0, 4.0), 1.05, false, true],
		[Vector3(-10.8, -0.1, 9.2), 1.24, true, false],
		[Vector3(6.8, -0.1, 9.4), 1.32, false, false],
		[Vector3(-11.5, 0.0, -11.5), 1.45, false, false],
		[Vector3(3.8, 0.0, -13.2), 1.42, false, false],
		[Vector3(13.8, 0.0, -8.8), 1.38, true, false],
	]
	for t in trees:
		MaterialLib.add_pixel_tree(props, t[0], t[1], t[2], t[3])

	var bushes := [
		[Vector3(-9.4, 0.0, -0.9), 0.95, true],
		[Vector3(-9.4, 0.0, 3.65), 0.90, false],
		[Vector3(-4.0, 0.0, -0.6), 0.85, false],
		[Vector3(-0.35, 0.0, -4.4), 0.88, true],
		[Vector3(10.2, 0.0, -5.6), 0.95, false],
		[Vector3(9.0, 0.0, 3.3), 0.92, true],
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
