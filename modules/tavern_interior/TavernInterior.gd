class_name TavernInterior
extends Node3D
## Stage 2: Cozy HD-2D Tavern Interior ("暖炉旅馆").
## 100% original procedural pixel-art materials, gl_compatibility-friendly warm lighting,
## dynamic flickering hearth + ember particles, complete wall/furniture colliders,
## 3 tavern NPCs (Mera, Lorn, Barton), original lute BGM, and exit_to_town_requested signal.

signal exit_to_town_requested
signal npc_dialogue_started(npc_id: String)
signal npc_dialogue_ended(npc_id: String)

const NPC_SCENE := preload("res://modules/npcs/InteractableNPC.tscn")
const DIALOGUE_UI_SCENE := preload("res://modules/dialogue/DialogueUI.tscn")
const FONT_PATH := "res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"

const TEX_DIR := "res://modules/tavern_interior/assets/"
const BGM_PATH := "res://modules/tavern_interior/audio/tavern_bgm.wav"
const BARD_SFX_PATH := "res://modules/tavern_interior/audio/sfx_bard_lute.wav"

@export var auto_create_dialogue_ui: bool = true
@export var auto_play_bgm: bool = true

var _dialogue_ui: DialogueUI = null
var _npcs: Dictionary = {}
var _hearth_light: OmniLight3D = null
var _chandelier_lights: Array[OmniLight3D] = []
var _flame_sprites: Array[Sprite3D] = []
var _exit_area: Area3D = null
var _exit_prompt: Label3D = null
var _player_near_exit: bool = false
var _time: float = 0.0
var _bgm_player: AudioStreamPlayer = null
var _bard_sfx: AudioStreamPlayer = null
var _font: Font = null


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
	_setup_environment()
	_build_architecture()
	_build_fireplace()
	_build_bar_counter()
	_build_furniture_and_props()
	_build_chandeliers()
	_build_exit_door()
	_spawn_tavern_npcs()
	_setup_audio()
	if auto_create_dialogue_ui and _dialogue_ui == null:
		var ui := DIALOGUE_UI_SCENE.instantiate() as DialogueUI
		add_child(ui)
		bind_dialogue_ui(ui)


func get_spawn_point() -> Vector3:
	return Vector3(0.0, 0.0, 3.2)


func get_npc(npc_id: String) -> InteractableNPC:
	return _npcs.get(npc_id, null) as InteractableNPC


func get_dialogue_ui() -> DialogueUI:
	return _dialogue_ui


func bind_dialogue_ui(ui: DialogueUI) -> void:
	_dialogue_ui = ui
	if _dialogue_ui == null:
		return
	for npc in _npcs.values():
		if npc is InteractableNPC:
			npc.bind_dialogue_ui(_dialogue_ui)
	if not _dialogue_ui.action_triggered.is_connected(_on_dialogue_action):
		_dialogue_ui.action_triggered.connect(_on_dialogue_action)
	if not _dialogue_ui.dialogue_started.is_connected(_on_dialogue_started):
		_dialogue_ui.dialogue_started.connect(_on_dialogue_started)
	if not _dialogue_ui.dialogue_ended.is_connected(_on_dialogue_ended):
		_dialogue_ui.dialogue_ended.connect(_on_dialogue_ended)


func _on_dialogue_started(npc_id: String) -> void:
	npc_dialogue_started.emit(npc_id)


func _on_dialogue_ended(npc_id: String) -> void:
	npc_dialogue_ended.emit(npc_id)


func _on_dialogue_action(action_name: String, _npc_id: String) -> void:
	if action_name == "play_bard_lute" and _bard_sfx != null and _bard_sfx.stream != null:
		_bard_sfx.play()


func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	we.name = "TavernEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.075, 0.048, 0.036, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.35, 0.24, 1.0)
	env.ambient_light_energy = 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.05
	we.environment = env
	add_child(we)

	# Gentle warm fill directional light angled like upper-loft lantern glow
	var dir := DirectionalLight3D.new()
	dir.name = "WarmFillLight"
	dir.light_color = Color(1.0, 0.82, 0.60, 1.0)
	dir.light_energy = 0.28
	dir.shadow_enabled = true
	dir.shadow_opacity = 0.45
	dir.rotation_degrees = Vector3(-52, 22, 0)
	add_child(dir)


func _make_pixel_mat(tex_name: String, uv_scale: Vector3 = Vector3.ONE, roughness: float = 0.88, emission_col: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var full := TEX_DIR + tex_name
	if ResourceLoader.exists(full):
		mat.albedo_texture = load(full)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission_col
		mat.emission_energy_multiplier = emission_energy
		if mat.albedo_texture != null:
			mat.emission_texture = mat.albedo_texture
	return mat


func _make_solid_mat(col: Color, roughness: float = 0.82, metallic: float = 0.0, emission_col: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission_col
		mat.emission_energy_multiplier = emission_energy
	return mat


func _add_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3, mat: Material, with_collider: bool = false, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)

	if with_collider:
		var sb := StaticBody3D.new()
		sb.name = box_name + "_Col"
		sb.position = pos
		sb.rotation_degrees = rot_deg
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		sb.add_child(cs)
		parent.add_child(sb)
	return mi


func _add_cyl(parent: Node3D, cyl_name: String, radius: float, height: float, pos: Vector3, mat: Material, with_collider: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = cyl_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

	if with_collider:
		var sb := StaticBody3D.new()
		sb.name = cyl_name + "_Col"
		sb.position = pos
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		cs.shape = shape
		sb.add_child(cs)
		parent.add_child(sb)
	return mi


func _build_architecture() -> void:
	var arch := Node3D.new()
	arch.name = "Architecture"
	add_child(arch)

	# Warm oak plank floor (14m x 10m)
	var floor_mat := _make_pixel_mat("wood_floor.png", Vector3(7.0, 5.0, 1.0), 0.84)
	_add_box(arch, "Floor", Vector3(14.4, 0.2, 10.4), Vector3(0, -0.1, 0), floor_mat, true)

	# Ornate Crimson & Gold Tavern Carpet Runner leading from South door inward
	var carpet_mat := _make_pixel_mat("red_carpet.png", Vector3(1.0, 2.0, 1.0), 0.94)
	_add_box(arch, "CenterCarpet", Vector3(2.8, 0.03, 5.6), Vector3(0.0, 0.015, 1.25), carpet_mat, false)

	# Cozy Fireplace Hearth Rug
	var hearth_rug_mat := _make_pixel_mat("red_carpet.png", Vector3(1.0, 1.0, 1.0), 0.95)
	_add_box(arch, "HearthRug", Vector3(3.1, 0.03, 2.1), Vector3(-3.8, 0.015, -2.55), hearth_rug_mat, false)

	# North, West, East Timber-Framed Walls (richly shaded warm plaster & dark oak wainscot)
	var wall_n_mat := _make_pixel_mat("tavern_wall.png", Vector3(5.0, 1.0, 1.0), 0.92)
	wall_n_mat.albedo_color = Color(0.86, 0.78, 0.68)
	var wall_side_mat := _make_pixel_mat("tavern_wall.png", Vector3(3.5, 1.0, 1.0), 0.92)
	wall_side_mat.albedo_color = Color(0.84, 0.76, 0.66)
	_add_box(arch, "NorthWall", Vector3(14.4, 4.4, 0.4), Vector3(0, 2.2, -5.0), wall_n_mat, true)
	_add_box(arch, "WestWall", Vector3(0.4, 4.4, 10.4), Vector3(-7.0, 2.2, 0), wall_side_mat, true)
	_add_box(arch, "EastWall", Vector3(0.4, 4.4, 10.4), Vector3(7.0, 2.2, 0), wall_side_mat, true)

	# Low cutaway South border curb + invisible full perimeter wall collider so camera stays unobstructed
	var beam_mat := _make_solid_mat(Color(0.28, 0.16, 0.09), 0.85)
	_add_box(arch, "SouthTrimLeft", Vector3(5.3, 0.45, 0.35), Vector3(-4.35, 0.225, 4.95), beam_mat, true)
	_add_box(arch, "SouthTrimRight", Vector3(5.3, 0.45, 0.35), Vector3(4.35, 0.225, 4.95), beam_mat, true)
	# Invisible southern boundary collider across door threshold so player cannot walk off the map
	var south_blocker := StaticBody3D.new()
	south_blocker.name = "SouthBoundaryCollider"
	south_blocker.position = Vector3(0, 1.5, 5.15)
	var sb_col := CollisionShape3D.new()
	var sb_shape := BoxShape3D.new()
	sb_shape.size = Vector3(14.4, 3.0, 0.4)
	sb_col.shape = sb_shape
	south_blocker.add_child(sb_col)
	arch.add_child(south_blocker)

	# Exposed dark oak vertical pillars & ceiling rafters for rich HD-2D framing
	for px in [-6.7, -1.8, 1.8, 6.7]:
		_add_box(arch, "NorthPillar", Vector3(0.36, 4.4, 0.36), Vector3(px, 2.2, -4.75), beam_mat, false)
	for pz in [-4.75, -1.4, 2.0, 4.75]:
		_add_box(arch, "WestPillar", Vector3(0.36, 4.4, 0.36), Vector3(-6.75, 2.2, pz), beam_mat, false)
		_add_box(arch, "EastPillar", Vector3(0.36, 4.4, 0.36), Vector3(6.75, 2.2, pz), beam_mat, false)

	# Overhead ceiling beams kept toward back span so camera view stays wide open
	for bz in [-4.5, -2.5]:
		_add_box(arch, "CeilingBeam", Vector3(14.0, 0.28, 0.30), Vector3(0, 4.25, bz), beam_mat, false)

	# Glowing warm leaded-glass windows on North & East walls
	var win_mat := _make_pixel_mat("window_warm.png", Vector3.ONE, 0.6, Color(1.0, 0.74, 0.38), 0.55)
	_add_box(arch, "NorthWindow", Vector3(1.8, 1.7, 0.12), Vector3(-0.3, 2.55, -4.78), win_mat, false)
	_add_box(arch, "EastWindow1", Vector3(0.12, 1.7, 1.8), Vector3(6.78, 2.55, -1.6), win_mat, false)
	_add_box(arch, "EastWindow2", Vector3(0.12, 1.7, 1.8), Vector3(6.78, 2.55, 1.8), win_mat, false)
	_add_box(arch, "WestWindow", Vector3(0.12, 1.7, 1.8), Vector3(-6.78, 2.55, 1.5), win_mat, false)

	# Decorative crimson tavern banner tapestry on North wall
	var banner_mat := _make_pixel_mat("red_carpet.png", Vector3(1.0, 1.0, 1.0), 0.9)
	_add_box(arch, "WallTapestry", Vector3(1.1, 1.6, 0.08), Vector3(-0.3, 2.45, -4.74), banner_mat, false)
	# Move NorthWindow slightly left of tapestry so both shine nicely
	arch.get_node("NorthWindow").position = Vector3(-0.3, 2.55, -4.78)
	arch.get_node("WallTapestry").position = Vector3(-1.85, 2.45, -4.74)


func _build_fireplace() -> void:
	var fp := Node3D.new()
	fp.name = "Fireplace"
	fp.position = Vector3(-4.2, 0.0, -4.3)
	add_child(fp)

	var stone_mat := _make_pixel_mat("stone_hearth.png", Vector3(2.2, 2.2, 1.0), 0.95)
	var dark_stone := _make_solid_mat(Color(0.14, 0.11, 0.10), 0.96)
	var mantel_wood := _make_solid_mat(Color(0.32, 0.18, 0.10), 0.80)
	var log_mat := _make_solid_mat(Color(0.24, 0.12, 0.06), 0.92, 0.0, Color(0.95, 0.36, 0.08), 0.65)

	# Base hearth slab & side pillars + upper chimney hood
	_add_box(fp, "HearthSlab", Vector3(2.8, 0.22, 1.25), Vector3(0, 0.11, 0.15), stone_mat, true)
	_add_box(fp, "LeftPillar", Vector3(0.65, 1.65, 1.05), Vector3(-1.0, 0.92, 0.0), stone_mat, true)
	_add_box(fp, "RightPillar", Vector3(0.65, 1.65, 1.05), Vector3(1.0, 0.92, 0.0), stone_mat, true)
	_add_box(fp, "FireboxBack", Vector3(1.4, 1.5, 0.25), Vector3(0, 0.9, -0.35), dark_stone, false)
	_add_box(fp, "MantelBeam", Vector3(2.95, 0.22, 1.22), Vector3(0, 1.82, 0.08), mantel_wood, false)
	_add_box(fp, "ChimneyBreast", Vector3(2.2, 2.5, 0.95), Vector3(0, 3.15, -0.05), stone_mat, false)

	# Glowing firewood logs inside hearth
	_add_box(fp, "Log1", Vector3(0.95, 0.18, 0.22), Vector3(-0.08, 0.32, 0.05), log_mat, false, Vector3(0, 14, 6))
	_add_box(fp, "Log2", Vector3(0.88, 0.18, 0.20), Vector3(0.10, 0.42, 0.08), log_mat, false, Vector3(0, -18, -8))

	# Animated flickering pixel flame sprites (2 layered flames)
	var flame_tex: Texture2D = null
	if ResourceLoader.exists(TEX_DIR + "hearth_flame_sheet.png"):
		flame_tex = load(TEX_DIR + "hearth_flame_sheet.png")
	for i in range(2):
		var fl := Sprite3D.new()
		fl.name = "Flame_%d" % i
		fl.texture = flame_tex
		fl.hframes = 4
		fl.vframes = 1
		fl.frame = i * 2
		fl.pixel_size = 0.068 if i == 0 else 0.052
		fl.position = Vector3(-0.18 + i * 0.36, 0.72 + i * 0.06, 0.15 + i * 0.06)
		fl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		fl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fl.shaded = false
		fl.modulate = Color(1.15, 0.96, 0.78, 1.0)
		fp.add_child(fl)
		_flame_sprites.append(fl)

	# Rising golden ember sparks (CPUParticles3D for 100% gl_compatibility / WebGL2 support!)
	var sparks := CPUParticles3D.new()
	sparks.name = "HearthSparks"
	sparks.position = Vector3(0, 0.58, 0.18)
	sparks.amount = 18
	sparks.lifetime = 1.6
	sparks.preprocess = 1.2
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(0.45, 0.12, 0.18)
	sparks.direction = Vector3(0.0, 1.0, 0.12)
	sparks.spread = 22.0
	sparks.gravity = Vector3(0.0, 0.35, 0.0)
	sparks.initial_velocity_min = 0.55
	sparks.initial_velocity_max = 1.15
	sparks.scale_amount_min = 0.6
	sparks.scale_amount_max = 1.2
	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.11, 0.11)
	var spark_mat := StandardMaterial3D.new()
	if ResourceLoader.exists(TEX_DIR + "spark_pixel.png"):
		spark_mat.albedo_texture = load(TEX_DIR + "spark_pixel.png")
	spark_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	spark_mat.albedo_color = Color(1.0, 0.85, 0.42, 0.95)
	spark_mesh.material = spark_mat
	sparks.mesh = spark_mesh
	fp.add_child(sparks)

	# Dynamic warm flickering orange firelight
	_hearth_light = OmniLight3D.new()
	_hearth_light.name = "HearthOmniLight"
	_hearth_light.position = Vector3(0, 1.1, 0.95)
	_hearth_light.light_color = Color(1.0, 0.58, 0.22, 1.0)
	_hearth_light.light_energy = 3.2
	_hearth_light.omni_range = 9.5
	_hearth_light.omni_attenuation = 1.35
	_hearth_light.shadow_enabled = true
	fp.add_child(_hearth_light)


func _build_bar_counter() -> void:
	var bar := Node3D.new()
	bar.name = "BarCounter"
	add_child(bar)

	var bar_mat := _make_pixel_mat("wood_bar.png", Vector3(3.0, 1.0, 1.0), 0.78)
	var bar_side_mat := _make_pixel_mat("wood_bar.png", Vector3(1.5, 1.0, 1.0), 0.78)
	var top_mat := _make_solid_mat(Color(0.45, 0.26, 0.14), 0.65)
	var shelf_mat := _make_pixel_mat("bottle_shelf.png", Vector3(3.0, 1.5, 1.0), 0.78)
	var barrel_mat := _make_pixel_mat("barrel_side.png", Vector3(2.0, 1.0, 1.0), 0.85)
	var mug_mat := _make_solid_mat(Color(0.62, 0.40, 0.20), 0.70)
	var foam_mat := _make_solid_mat(Color(0.98, 0.92, 0.78), 0.90)
	var lantern_glow := _make_solid_mat(Color(1.0, 0.84, 0.46), 0.3, 0.0, Color(1.0, 0.78, 0.34), 1.8)

	# L-shaped Bar Counter (height 0.82m so Mera is warmly visible behind the bar!)
	_add_box(bar, "BarFront", Vector3(4.8, 0.80, 0.70), Vector3(3.8, 0.40, -2.05), bar_mat, true)
	_add_box(bar, "BarTopFront", Vector3(5.0, 0.08, 0.86), Vector3(3.8, 0.84, -2.05), top_mat, false)
	# Left return wing (x = 1.45, z = -2.1 .. -4.4)
	_add_box(bar, "BarWing", Vector3(0.70, 0.80, 2.3), Vector3(1.5, 0.40, -3.45), bar_side_mat, true)
	_add_box(bar, "BarTopWing", Vector3(0.86, 0.08, 2.45), Vector3(1.5, 0.84, -3.45), top_mat, false)
	# Subtle wooden step behind counter for Innkeeper Mera
	_add_box(bar, "KeeperPlatform", Vector3(3.6, 0.20, 1.2), Vector3(3.7, 0.10, -3.1), top_mat, false)

	# Backbar bottle rack cabinet along north wall behind Mera
	_add_box(bar, "BottleShelfCabinet", Vector3(4.4, 2.3, 0.45), Vector3(4.1, 1.45, -4.62), shelf_mat, true)

	# Ale mugs & glowing bar lantern sitting on the counter
	for mx in [2.4, 4.9, 5.25]:
		_add_cyl(bar, "BarMug", 0.09, 0.22, Vector3(mx, 0.99, -1.95), mug_mat, false)
		_add_cyl(bar, "BarMugFoam", 0.085, 0.05, Vector3(mx, 1.11, -1.95), foam_mat, false)
	_add_box(bar, "BarLantern", Vector3(0.22, 0.34, 0.22), Vector3(2.0, 1.05, -2.05), lantern_glow, false)

	# Oak Barrels beside the bar & in corners
	_add_cyl(bar, "Barrel_1", 0.42, 0.96, Vector3(6.15, 0.48, -3.6), barrel_mat, true)
	_add_cyl(bar, "Barrel_2", 0.42, 0.96, Vector3(6.15, 0.48, -2.65), barrel_mat, true)
	_add_cyl(bar, "Barrel_3", 0.40, 0.92, Vector3(-6.1, 0.46, -3.7), barrel_mat, true)
	_add_cyl(bar, "Barrel_4", 0.38, 0.88, Vector3(-6.1, 0.44, -2.8), barrel_mat, true)

	# Bar stools in front of counter
	var stool_wood := _make_solid_mat(Color(0.46, 0.28, 0.16), 0.84)
	for sx in [2.4, 3.6, 4.8]:
		_add_cyl(bar, "BarStoolTop", 0.26, 0.08, Vector3(sx, 0.66, -1.15), stool_wood, false)
		_add_cyl(bar, "BarStoolLeg", 0.08, 0.64, Vector3(sx, 0.32, -1.15), stool_wood, true)


func _build_table_set(parent: Node3D, label: String, center: Vector3) -> void:
	var tbl := Node3D.new()
	tbl.name = label
	tbl.position = center
	parent.add_child(tbl)

	var wood_top := _make_solid_mat(Color(0.48, 0.29, 0.16), 0.78)
	var wood_leg := _make_solid_mat(Color(0.32, 0.18, 0.10), 0.88)
	var mug_mat := _make_solid_mat(Color(0.62, 0.40, 0.20), 0.72)
	var candle_wax := _make_solid_mat(Color(0.95, 0.90, 0.78), 0.85)
	var flame_glow := _make_solid_mat(Color(1.0, 0.86, 0.42), 0.2, 0.0, Color(1.0, 0.76, 0.28), 2.8)

	# Sturdy oak tavern table
	_add_box(tbl, "TableTop", Vector3(1.55, 0.12, 1.15), Vector3(0, 0.76, 0), wood_top, true)
	for lx in [-0.62, 0.62]:
		for lz in [-0.42, 0.42]:
			_add_box(tbl, "Leg", Vector3(0.12, 0.74, 0.12), Vector3(lx, 0.37, lz), wood_leg, false)

	# Wooden chairs/stools around table
	for cpos in [Vector3(-0.98, 0, 0), Vector3(0.98, 0, 0), Vector3(0, 0, -0.82)]:
		_add_box(tbl, "StoolSeat", Vector3(0.44, 0.08, 0.44), cpos + Vector3(0, 0.46, 0), wood_top, false)
		_add_box(tbl, "StoolBase", Vector3(0.24, 0.44, 0.24), cpos + Vector3(0, 0.22, 0), wood_leg, false)

	# Warm table candle & wooden mugs
	_add_cyl(tbl, "Candle", 0.045, 0.20, Vector3(0.0, 0.92, 0.0), candle_wax, false)
	_add_box(tbl, "CandleFlame", Vector3(0.06, 0.10, 0.06), Vector3(0.0, 1.07, 0.0), flame_glow, false)
	_add_cyl(tbl, "MugA", 0.08, 0.18, Vector3(-0.36, 0.91, 0.18), mug_mat, false)
	_add_cyl(tbl, "MugB", 0.08, 0.18, Vector3(0.40, 0.91, -0.15), mug_mat, false)


func _build_furniture_and_props() -> void:
	var furn := Node3D.new()
	furn.name = "Furniture"
	add_child(furn)

	# 1. Fireplace Table (near Lorn the Bard)
	_build_table_set(furn, "HearthTable", Vector3(-3.8, 0.0, -0.3))
	# 2. East Corner Table (near Barton the Hunter)
	_build_table_set(furn, "HunterTable", Vector3(4.3, 0.0, 2.0))
	# 3. West South Table (balanced cozy tavern seating)
	_build_table_set(furn, "WestTable", Vector3(-4.1, 0.0, 2.6))


func _build_chandeliers() -> void:
	var root := Node3D.new()
	root.name = "Chandeliers"
	add_child(root)

	var iron_mat := _make_solid_mat(Color(0.18, 0.17, 0.19), 0.55, 0.6)
	var glow_mat := _make_solid_mat(Color(1.0, 0.88, 0.56), 0.2, 0.0, Color(1.0, 0.78, 0.36), 2.5)

	var positions := [Vector3(-1.5, 3.45, -1.35), Vector3(2.5, 3.45, -1.35)]
	for idx in range(positions.size()):
		var p: Vector3 = positions[idx]
		var ch := Node3D.new()
		ch.name = "Chandelier_%d" % idx
		ch.position = p
		root.add_child(ch)

		# Suspension chain + iron ring + 4 warm candle globes
		_add_cyl(ch, "Chain", 0.025, 0.85, Vector3(0, 0.42, 0), iron_mat, false)
		_add_cyl(ch, "Ring", 0.52, 0.06, Vector3(0, 0, 0), iron_mat, false)
		for a in range(4):
			var ang := a * PI * 0.5
			var cp := Vector3(cos(ang) * 0.46, 0.11, sin(ang) * 0.46)
			_add_box(ch, "Bulb", Vector3(0.10, 0.16, 0.10), cp, glow_mat, false)

		var light := OmniLight3D.new()
		light.name = "ChandelierLight_%d" % idx
		light.position = Vector3(0, -0.30, 0)
		light.light_color = Color(1.0, 0.78, 0.46, 1.0)
		light.light_energy = 2.15
		light.omni_range = 9.5
		light.omni_attenuation = 1.25
		light.shadow_enabled = false
		ch.add_child(light)
		_chandelier_lights.append(light)


func _build_exit_door() -> void:
	var door_root := Node3D.new()
	door_root.name = "SouthernExitDoor"
	door_root.position = Vector3(0.0, 0.0, 4.75)
	add_child(door_root)

	var frame_mat := _make_solid_mat(Color(0.30, 0.17, 0.09), 0.85)
	var door_mat := _make_pixel_mat("tavern_door.png", Vector3.ONE, 0.82)
	var mat_glow := _make_solid_mat(Color(0.95, 0.76, 0.42), 0.7, 0.0, Color(0.95, 0.74, 0.36), 0.45)

	# Clear wooden door jambs & threshold mat + visible wooden exit door panel angled slightly open
	# so the exit is unmistakable from the 3/4 HD-2D camera without blocking the center floor!
	_add_box(door_root, "DoorJambLeft", Vector3(0.24, 1.45, 0.34), Vector3(-1.12, 0.725, 0.0), frame_mat, false)
	_add_box(door_root, "DoorJambRight", Vector3(0.24, 1.45, 0.34), Vector3(1.12, 0.725, 0.0), frame_mat, false)
	_add_box(door_root, "DoorThreshold", Vector3(2.45, 0.06, 0.58), Vector3(0.0, 0.03, -0.05), frame_mat, false)
	_add_box(door_root, "WelcomeMat", Vector3(1.9, 0.03, 0.75), Vector3(0.0, 0.025, -0.58), mat_glow, false)
	# Studded wooden door leaf visible on the right jamb (slightly ajar toward outside)
	_add_box(door_root, "ExitDoorLeaf", Vector3(1.25, 1.55, 0.14), Vector3(0.92, 0.78, 0.38), door_mat, false, Vector3(0, -32, 0))

	# Floating crisp exit sign
	_exit_prompt = Label3D.new()
	_exit_prompt.name = "ExitPrompt"
	_exit_prompt.text = "[E] 离开酒馆 · 返回微光镇"
	_exit_prompt.position = Vector3(0.0, 1.25, -0.15)
	_exit_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_exit_prompt.shaded = false
	_exit_prompt.no_depth_test = true
	_exit_prompt.font = _font
	_exit_prompt.font_size = 24
	_exit_prompt.pixel_size = 0.0060
	_exit_prompt.modulate = Color(1.0, 0.90, 0.56, 0.92)
	_exit_prompt.outline_modulate = Color(0.14, 0.08, 0.04, 0.95)
	_exit_prompt.outline_size = 8
	door_root.add_child(_exit_prompt)

	# Exit trigger Area3D
	_exit_area = Area3D.new()
	_exit_area.name = "ExitTriggerArea"
	_exit_area.position = Vector3(0, 0.7, -0.5)
	_exit_area.collision_layer = 2
	_exit_area.collision_mask = 1
	_exit_area.input_ray_pickable = true
	_exit_area.body_entered.connect(_on_exit_body_entered)
	_exit_area.body_exited.connect(_on_exit_body_exited)
	_exit_area.input_event.connect(_on_exit_input_event)
	door_root.add_child(_exit_area)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 1.6, 1.5)
	col.shape = box
	_exit_area.add_child(col)


func _spawn_tavern_npcs() -> void:
	var npcs_root := Node3D.new()
	npcs_root.name = "TavernNPCs"
	add_child(npcs_root)

	var specs := [
		{
			"id": "mera",
			"pos": Vector3(3.6, 0.20, -2.75),
			"interact_offset": Vector3(0.0, 0.0, 1.55),
			"radius": 2.25,
			"face_left": false,
		},
		{
			"id": "lorn",
			"pos": Vector3(-2.35, 0.0, -1.15),
			"interact_offset": Vector3.ZERO,
			"radius": 1.95,
			"face_left": false,
		},
		{
			"id": "barton",
			"pos": Vector3(2.85, 0.0, 1.85),
			"interact_offset": Vector3.ZERO,
			"radius": 1.95,
			"face_left": true,
		},
	]

	for s in specs:
		var npc := NPC_SCENE.instantiate() as InteractableNPC
		npc.name = "NPC_" + str(s["id"]).capitalize()
		npc.npc_id = str(s["id"])
		npc.position = s["pos"]
		npc.interaction_offset = s["interact_offset"]
		npc.interaction_radius = float(s["radius"])
		npc.face_left = bool(s["face_left"])
		npcs_root.add_child(npc)
		_npcs[npc.npc_id] = npc


func _setup_audio() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "TavernBGM"
	_bgm_player.volume_db = -9.0
	if ResourceLoader.exists(BGM_PATH):
		var stream := load(BGM_PATH)
		if stream is AudioStreamWAV:
			var wav := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * wav.mix_rate)
			_bgm_player.stream = wav
		else:
			_bgm_player.stream = stream
	add_child(_bgm_player)
	if auto_play_bgm and _bgm_player.stream != null:
		_bgm_player.play()

	_bard_sfx = AudioStreamPlayer.new()
	_bard_sfx.name = "BardLuteSFX"
	_bard_sfx.volume_db = -4.0
	if ResourceLoader.exists(BARD_SFX_PATH):
		_bard_sfx.stream = load(BARD_SFX_PATH)
	add_child(_bard_sfx)


func _on_exit_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") or body is CharacterBody3D:
		_player_near_exit = true


func _on_exit_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") or body is CharacterBody3D:
		_player_near_exit = false


func _on_exit_input_event(_cam: Node, event: InputEvent, _pos: Vector3, _n: Vector3, _idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _dialogue_ui != null and _dialogue_ui.is_active():
			return
		exit_to_town_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _player_near_exit:
		return
	if _dialogue_ui != null and _dialogue_ui.is_active():
		return
	var triggered := false
	if InputMap.has_action("interact") and event.is_action_pressed("interact"):
		triggered = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			triggered = true
	if triggered:
		exit_to_town_requested.emit()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_time += delta
	# Cozy organic fireplace light flicker
	if _hearth_light != null:
		var flicker := sin(_time * 8.5) * 0.24 + sin(_time * 15.3) * 0.14
		_hearth_light.light_energy = 3.25 + flicker

	# Animate pixel flame sprites
	var f_idx := int(_time * 8.0) % 4
	for i in range(_flame_sprites.size()):
		_flame_sprites[i].frame = (f_idx + i * 2) % 4

	# Subtle pulse on exit prompt when player is close
	if _exit_prompt != null:
		if _player_near_exit:
			_exit_prompt.modulate = Color(1.0, 0.94, 0.60, 1.0)
			_exit_prompt.position.y = 1.28 + sin(_time * 4.5) * 0.05
		else:
			_exit_prompt.modulate = Color(0.95, 0.84, 0.56, 0.72)
			_exit_prompt.position.y = 1.22
