extends Node3D
## The Golden Sheaf Tavern Interior (金穗酒馆室内) — Stage 1 Cozy Transition Room.
## Warm oak timber interior with bar counter, tables, hearth fireplace, candle chandeliers,
## and clearly lit south exit doorway back to Amberbrook Town. (Stage 2 NPCs reserved.)

const VIGNETTE_SHADER := preload("res://shaders/vignette.gdshader")
const FIRE_SHADER := preload("res://shaders/fire_glow.gdshader")

const SPAWNS := {
	&"tavern_entry": Vector3(0.0, 0.0, 3.05),
	&"default": Vector3(0.0, 0.0, 3.05),
}

@onready var player: PlayerController = $Player
@onready var camera_rig: HD2DCameraRig = $CameraRig
@onready var hud: TownHUD = $TownHUD

var exit_portal: DoorPortal
var exit_door_pivot: Node3D
var _hearth_light: OmniLight3D
var _elapsed: float = 0.0


func _ready() -> void:
	_setup_lighting()
	_setup_vignette()
	_build_room_shell()
	_build_bar_counter()
	_build_fireplace()
	_build_tables_and_rugs()
	_build_chandeliers()
	_build_exit_doorway()

	hud.set_location("金穗酒馆 · Golden Sheaf", "酒馆一楼大堂 · 第1段", "WASD / 方向键 移动 · 走向南侧门口返回琥珀溪镇")

	var spawn_id := GameState.next_spawn_id
	player.global_position = SPAWNS.get(spawn_id, SPAWNS[&"tavern_entry"])
	player.surface_type = &"wood"
	player.walk_bounds = Rect2(-6.4, -3.9, 12.8, 8.2)
	player.set_facing(&"up")
	player.set_door_cooldown(0.75)

	camera_rig.default_fov = 25.0
	camera_rig.pitch_degrees = -28.0
	camera_rig.distance = 17.5
	camera_rig.focus_margin = 2.6
	camera_rig.blur_amount = 0.085
	camera_rig.follow_bounds = Rect2(-1.8, -1.2, 3.6, 2.8)
	camera_rig.snap_to_target()

	GameState.current_scene_id = &"tavern"
	AudioManager.play_bgm(&"bgm_tavern", 0.8)


func _process(delta: float) -> void:
	_elapsed += delta
	if _hearth_light:
		_hearth_light.light_energy = 4.4 + 0.48 * sin(_elapsed * 7.8) + 0.24 * sin(_elapsed * 15.3)


func _setup_lighting() -> void:
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.042, 0.048)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.32, 0.28)
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.48
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.12
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 2.0
	we.environment = env
	add_child(we)

	var fill := DirectionalLight3D.new()
	fill.name = "WarmFill"
	fill.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	fill.light_color = Color(1.0, 0.84, 0.62)
	fill.light_energy = 0.55
	fill.shadow_enabled = true
	fill.directional_shadow_max_distance = 34.0
	add_child(fill)


func _setup_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.name = "VignetteLayer"
	layer.layer = 2
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	mat.set_shader_parameter(&"strength", 0.50)
	rect.material = mat
	layer.add_child(rect)
	add_child(layer)


func _build_room_shell() -> void:
	var room := Node3D.new()
	room.name = "TavernRoom"
	add_child(room)

	var oak_floor := MaterialLib.tex_mat("tex_wood_planks", Vector2(4.5, 3.2), Color(0.95, 0.84, 0.72), 0.78)
	var stone := MaterialLib.tex_mat("tex_stone_wall", Vector2(4.5, 0.7), Color(0.86, 0.78, 0.72), 0.92)
	var plaster := MaterialLib.tex_mat("tex_plaster_timber", Vector2(4.2, 1.8), Color(0.96, 0.88, 0.78), 0.92)
	var timber := MaterialLib.tex_mat("tex_dark_timber", Vector2(2.0, 1.0), Color(0.88, 0.78, 0.70), 0.88)
	var win := MaterialLib.window_mat(1.05)

	# Dark exterior void surround & stone diorama plinth
	MaterialLib.add_box(room, Vector3(0.0, -0.58, 0.0), Vector3(14.6, 1.12, 9.6), stone)
	MaterialLib.add_quad(room, Vector3(0.0, 0.005, 0.0), Vector2(14.2, 9.2), oak_floor)

	# North Back Wall (Z = -4.55)
	MaterialLib.add_box(room, Vector3(0.0, 2.75, -4.55), Vector3(14.4, 5.5, 0.28), plaster)
	MaterialLib.add_box(room, Vector3(0.0, 0.48, -4.40), Vector3(14.2, 0.96, 0.14), stone)
	for x in [-7.0, -3.5, 0.0, 3.5, 7.0]:
		MaterialLib.add_box(room, Vector3(x, 2.75, -4.38), Vector3(0.24, 5.5, 0.26), timber)
	MaterialLib.add_box(room, Vector3(0.0, 3.65, -4.36), Vector3(14.4, 0.24, 0.28), timber)
	MaterialLib.add_collider(room, Vector3(0.0, 1.5, -4.55), Vector3(14.6, 3.2, 0.5), "NorthWallCol")

	# Glowing dusk windows along north wall
	for wx in [-1.75, 1.75]:
		MaterialLib.add_quad(room, Vector3(wx, 2.35, -4.38), Vector2(1.25, 1.38), win, true, Vector3.ZERO, false)
		MaterialLib.add_omni(room, Vector3(wx, 2.25, -3.85), Color(1.0, 0.72, 0.42), 1.25, 4.8)

	# West & East Side Walls (cutaway lower toward south so camera stays unobstructed)
	for side in [-1.0, 1.0]:
		var sx: float = side * 7.10
		MaterialLib.add_box(room, Vector3(sx, 2.75, -1.65), Vector3(0.28, 5.5, 5.9), plaster)
		MaterialLib.add_box(room, Vector3(sx, 0.48, 2.95), Vector3(0.28, 0.96, 3.3), timber)
		MaterialLib.add_box(room, Vector3(sx, 2.75, 1.25), Vector3(0.30, 5.5, 0.28), timber)
		MaterialLib.add_collider(room, Vector3(sx, 1.5, 0.0), Vector3(0.5, 3.2, 9.4), "SideWallCol")

	# Overhead dark ceiling rafters for rich framing
	for rz in [-3.4, -1.4, 0.6]:
		MaterialLib.add_box(room, Vector3(0.0, 5.25, rz), Vector3(14.2, 0.26, 0.28), timber)


func _build_bar_counter() -> void:
	var bar := Node3D.new()
	bar.name = "BarCounter"
	add_child(bar)

	var oak := MaterialLib.tex_mat("tex_wood_planks", Vector2(2.2, 1.0), Color(0.92, 0.78, 0.64), 0.80)
	var walnut := MaterialLib.tex_mat("tex_dark_timber", Vector2(1.8, 1.0), Color(0.84, 0.72, 0.62), 0.86)
	var brass := MaterialLib.flat_mat(Color(0.88, 0.68, 0.28), 0.35, 0.65)
	var foam := MaterialLib.flat_mat(Color(0.98, 0.93, 0.82), 0.85)

	# Bar counter on west-north side (X in [-6.2, -1.8], Z = -2.2)
	MaterialLib.add_box(bar, Vector3(-4.0, 0.50, -2.25), Vector3(4.6, 1.00, 0.74), walnut)
	MaterialLib.add_box(bar, Vector3(-4.0, 1.04, -2.25), Vector3(4.85, 0.12, 0.96), oak)
	MaterialLib.add_box(bar, Vector3(-1.72, 0.50, -3.28), Vector3(0.72, 1.00, 2.05), walnut)
	MaterialLib.add_box(bar, Vector3(-1.72, 1.04, -3.28), Vector3(0.90, 0.12, 2.25), oak)
	MaterialLib.add_collider(bar, Vector3(-4.1, 1.0, -3.15), Vector3(5.3, 2.2, 2.65), "BarCounterCol")

	# Back wine shelf & oak barrels behind bar
	MaterialLib.add_box(bar, Vector3(-4.4, 1.85, -4.15), Vector3(3.6, 0.12, 0.45), oak)
	MaterialLib.add_box(bar, Vector3(-4.4, 2.55, -4.15), Vector3(3.6, 0.12, 0.45), oak)
	for bx in [-5.8, -5.0, -3.6, -2.9]:
		MaterialLib.add_cylinder(bar, Vector3(bx, 2.12, -4.12), 0.08, 0.11, 0.42,
			MaterialLib.flat_mat(Color(0.24, 0.52, 0.34), 0.28, 0.1), 8)
	MaterialLib.add_barrel(bar, Vector3(-6.2, 0.0, -3.55))
	MaterialLib.add_barrel(bar, Vector3(-6.2, 0.0, -2.75))

	# Foaming ale mugs on the bar top
	for mx in [-5.1, -4.55, -3.1, -2.6]:
		MaterialLib.add_cylinder(bar, Vector3(mx, 1.24, -2.18), 0.09, 0.10, 0.26, brass, 8)
		MaterialLib.add_cylinder(bar, Vector3(mx, 1.38, -2.18), 0.095, 0.095, 0.04, foam, 8)

	# Bar stools
	for sx in [-5.2, -3.9, -2.6]:
		_add_stool(bar, Vector3(sx, 0.0, -1.35))
		MaterialLib.add_collider(bar, Vector3(sx, 0.4, -1.35), Vector3(0.55, 0.9, 0.55), "StoolCol")

	MaterialLib.add_omni(bar, Vector3(-3.8, 2.15, -2.15), Color(1.0, 0.72, 0.34), 2.5, 6.2)


func _build_fireplace() -> void:
	var hearth := Node3D.new()
	hearth.name = "StoneHearth"
	add_child(hearth)

	var stone := MaterialLib.tex_mat("tex_stone_wall", Vector2(1.8, 1.6), Color(0.84, 0.78, 0.74), 0.94)
	var timber := MaterialLib.tex_mat("tex_dark_timber", Vector2(1.4, 0.4))
	var dark_soot := MaterialLib.flat_mat(Color(0.08, 0.06, 0.06), 1.0)
	var log_mat := MaterialLib.tex_mat("tex_dark_timber", Vector2(1.0, 0.6), Color(0.52, 0.34, 0.22))

	# Stone hearth on north-east wall (X = 4.6, Z = -4.05)
	MaterialLib.add_box(hearth, Vector3(4.6, 1.25, -4.05), Vector3(2.65, 2.50, 0.92), stone)
	MaterialLib.add_box(hearth, Vector3(4.6, 3.80, -4.10), Vector3(1.65, 2.80, 0.85), stone)
	MaterialLib.add_box(hearth, Vector3(4.6, 2.58, -3.92), Vector3(2.90, 0.22, 1.15), timber)
	MaterialLib.add_box(hearth, Vector3(4.6, 0.72, -3.62), Vector3(1.48, 1.28, 0.12), dark_soot)
	# Logs lying horizontally crisscrossed in hearth + glowing flames
	var log1 := MaterialLib.add_cylinder(hearth, Vector3(4.55, 0.20, -3.50), 0.10, 0.11, 0.92, log_mat, 8)
	log1.rotation_degrees = Vector3(0.0, 14.0, 90.0)
	var log2 := MaterialLib.add_cylinder(hearth, Vector3(4.65, 0.28, -3.46), 0.09, 0.10, 0.86, log_mat, 8)
	log2.rotation_degrees = Vector3(0.0, -20.0, 84.0)
	var fire_mat := ShaderMaterial.new()
	fire_mat.shader = FIRE_SHADER
	MaterialLib.add_quad(hearth, Vector3(4.6, 0.70, -3.44), Vector2(1.22, 1.05), fire_mat, true, Vector3.ZERO, false)

	_hearth_light = MaterialLib.add_omni(hearth, Vector3(4.6, 1.15, -2.95), Color(1.0, 0.56, 0.20), 4.4, 9.2, true)
	MaterialLib.add_collider(hearth, Vector3(4.6, 1.2, -3.95), Vector3(2.75, 2.6, 1.15), "FireplaceCol")


func _build_tables_and_rugs() -> void:
	var furn := Node3D.new()
	furn.name = "FurnitureAndRugs"
	add_child(furn)

	var rug_mat := MaterialLib.tex_mat("tex_woven_rug", Vector2(1.0, 1.0), Color.WHITE, 0.96, false)
	# Center hall woven rug + warm entrance threshold rug
	MaterialLib.add_quad(furn, Vector3(0.0, 0.014, 0.4), Vector2(4.2, 2.8), rug_mat)
	MaterialLib.add_quad(furn, Vector3(0.0, 0.014, 3.65), Vector2(2.2, 1.4), rug_mat)

	# Two cozy wooden tavern dining tables (keeping center walk lane X in [-1.5, +1.5] wide open!)
	_add_dining_table(furn, Vector3(-4.1, 0.0, 1.6))
	_add_dining_table(furn, Vector3(4.2, 0.0, 0.9))

	# Barrels in corners
	MaterialLib.add_barrel(furn, Vector3(6.2, 0.0, -2.3))
	MaterialLib.add_barrel(furn, Vector3(6.2, 0.0, 3.3))
	MaterialLib.add_collider(furn, Vector3(6.2, 0.5, -2.3), Vector3(0.7, 1.1, 0.7), "CornerBarrel1")
	MaterialLib.add_collider(furn, Vector3(6.2, 0.5, 3.3), Vector3(0.7, 1.1, 0.7), "CornerBarrel2")


func _add_dining_table(parent: Node3D, pos: Vector3) -> void:
	var oak := MaterialLib.tex_mat("tex_wood_planks", Vector2(1.4, 1.0), Color(0.95, 0.82, 0.68), 0.82)
	var walnut := MaterialLib.tex_mat("tex_dark_timber", Vector2(1.0, 1.0))
	var glow := MaterialLib.emissive_mat(Color(1.0, 0.92, 0.62), Color(1.0, 0.72, 0.25), 4.6)

	MaterialLib.add_box(parent, pos + Vector3(0.0, 0.78, 0.0), Vector3(2.05, 0.12, 1.18), oak)
	for lx in [-0.78, 0.78]:
		for lz in [-0.42, 0.42]:
			MaterialLib.add_box(parent, pos + Vector3(lx, 0.38, lz), Vector3(0.14, 0.76, 0.14), walnut)
	# Table candle
	MaterialLib.add_cylinder(parent, pos + Vector3(0.0, 0.94, 0.0), 0.045, 0.05, 0.20, MaterialLib.flat_mat(Color(0.96, 0.90, 0.74)), 8)
	MaterialLib.add_cylinder(parent, pos + Vector3(0.0, 1.08, 0.0), 0.03, 0.035, 0.09, glow, 8, false)
	MaterialLib.add_omni(parent, pos + Vector3(0.0, 1.55, 0.0), Color(1.0, 0.76, 0.40), 1.55, 4.8)

	_add_stool(parent, pos + Vector3(-0.65, 0.0, 0.90))
	_add_stool(parent, pos + Vector3(0.65, 0.0, 0.90))
	MaterialLib.add_collider(parent, pos + Vector3(0.0, 0.6, 0.15), Vector3(2.15, 1.2, 1.75), "TableCol")


func _add_stool(parent: Node3D, pos: Vector3) -> void:
	var oak := MaterialLib.tex_mat("tex_wood_planks", Vector2(0.8, 0.8), Color(0.92, 0.78, 0.62))
	var walnut := MaterialLib.tex_mat("tex_dark_timber", Vector2(0.8, 0.8))
	MaterialLib.add_cylinder(parent, pos + Vector3(0.0, 0.48, 0.0), 0.24, 0.24, 0.10, oak, 10)
	for i in 3:
		var leg := Vector3(0.16, 0.22, 0.0).rotated(Vector3.UP, TAU * i / 3.0)
		MaterialLib.add_box(parent, pos + leg, Vector3(0.08, 0.44, 0.08), walnut)


func _build_chandeliers() -> void:
	var iron := MaterialLib.flat_mat(Color(0.15, 0.14, 0.16), 0.5, 0.7)
	var wax := MaterialLib.flat_mat(Color(0.98, 0.92, 0.76), 0.8)
	var flame := MaterialLib.emissive_mat(Color(1.0, 0.92, 0.62), Color(1.0, 0.72, 0.25), 5.8)

	for pos in [Vector3(-2.6, 3.65, -0.4), Vector3(2.6, 3.65, -0.4)]:
		MaterialLib.add_cylinder(self, pos + Vector3(0.0, 0.8, 0.0), 0.03, 0.03, 1.6, iron, 6)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.56
		ring.outer_radius = 0.68
		ring.rings = 14
		ring.ring_segments = 6
		ring.material = iron
		var mi := MeshInstance3D.new()
		mi.mesh = ring
		mi.position = pos
		add_child(mi)
		for i in 6:
			var offset := Vector3(0.62, 0.0, 0.0).rotated(Vector3.UP, TAU * i / 6.0)
			MaterialLib.add_cylinder(self, pos + offset + Vector3(0.0, 0.16, 0.0), 0.045, 0.05, 0.24, wax, 6)
			MaterialLib.add_cylinder(self, pos + offset + Vector3(0.0, 0.34, 0.0), 0.03, 0.035, 0.11, flame, 6, false)
		MaterialLib.add_omni(self, pos + Vector3(0.0, -0.35, 0.0), Color(1.0, 0.80, 0.48), 2.8, 8.2)


func _build_exit_doorway() -> void:
	var exit_group := Node3D.new()
	exit_group.name = "SouthExitDoorway"
	add_child(exit_group)

	var timber := MaterialLib.tex_mat("tex_dark_timber", Vector2(1.4, 0.6))
	var glow := MaterialLib.emissive_mat(Color(1.0, 0.88, 0.56), Color(1.0, 0.72, 0.30), 3.4)

	# Low cutaway front wainscot walls flanking the south doorway (X in [-7.0, -0.85] and [+0.85, +7.0])
	MaterialLib.add_box(exit_group, Vector3(-3.92, 0.42, 4.52), Vector3(6.15, 0.84, 0.24), timber)
	MaterialLib.add_box(exit_group, Vector3(3.92, 0.42, 4.52), Vector3(6.15, 0.84, 0.24), timber)
	MaterialLib.add_collider(exit_group, Vector3(-4.0, 1.0, 4.55), Vector3(6.3, 2.2, 0.45), "SouthWallLeftCol")
	MaterialLib.add_collider(exit_group, Vector3(4.0, 1.0, 4.55), Vector3(6.3, 2.2, 0.45), "SouthWallRightCol")

	# Threshold posts & warm dusk light strip marking the exit back to Amberbrook Town
	MaterialLib.add_box(exit_group, Vector3(-0.82, 0.68, 4.52), Vector3(0.24, 1.36, 0.28), timber)
	MaterialLib.add_box(exit_group, Vector3(0.82, 0.68, 4.52), Vector3(0.24, 1.36, 0.28), timber)
	MaterialLib.add_quad(exit_group, Vector3(0.0, 0.02, 4.35), Vector2(1.45, 0.34), glow, false, Vector3.ZERO, false)
	MaterialLib.add_omni(exit_group, Vector3(0.0, 1.15, 4.10), Color(1.0, 0.78, 0.46), 1.8, 4.5)

	# Low cutaway swinging oak door leaf at south exit (visible & animates smoothly when walking out!)
	exit_door_pivot = Node3D.new()
	exit_door_pivot.name = "ExitDoorPivot"
	exit_door_pivot.position = Vector3(-0.70, 0.0, 4.52)
	exit_group.add_child(exit_door_pivot)
	var door_mat := MaterialLib.tex_mat("tex_wood_planks", Vector2(1.0, 0.8), Color(0.88, 0.72, 0.56))
	MaterialLib.add_box(exit_door_pivot, Vector3(0.70, 0.52, 0.0), Vector3(1.38, 1.02, 0.10), door_mat)

	var exit_blocker := MaterialLib.add_collider(exit_group, Vector3(0.0, 0.8, 4.58), Vector3(1.5, 2.0, 0.18), "ExitDoorBlocker")

	# South Exit DoorPortal: player pushes SOUTH (+Z) at threshold to return to Amberbrook Town!
	exit_portal = DoorPortal.new()
	exit_portal.name = "TavernExitPortal"
	exit_portal.target_scene = &"town"
	exit_portal.target_spawn = &"tavern_exit"
	exit_portal.target_facing = &"down"
	exit_portal.inward_direction = Vector2(0.0, 1.0)
	exit_portal.min_alignment_dot = 0.65
	exit_portal.required_push_time = 0.14
	exit_portal.open_angle_deg = 80.0
	exit_portal.door_pivot = exit_door_pivot
	exit_portal.door_blocker = exit_blocker
	exit_portal.position = Vector3(0.0, 1.0, 4.18)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.25, 2.0, 0.72)
	cs.shape = box
	exit_portal.add_child(cs)
	exit_group.add_child(exit_portal)
