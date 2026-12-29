class_name PlayerController
extends CharacterBody3D
## Original HD-2D pixel traveler controller with 4-dir animation, contact shadow,
## crisp nearest-neighbor rendering, state machine hooks, and scripted input support.

enum State { IDLE, WALK, INTERACT, TRANSITION }

const HERO_SHEET_PATH := "res://assets/sprites/hero_traveler.png"
const FOOT_SHADOW_SHADER := preload("res://shaders/foot_shadow.gdshader")
const CELL_SIZE := 48
const PIXEL_SIZE := 0.036
const FOOT_OFFSET_PX := 20.0

@export var move_speed: float = 4.6
@export var walk_bounds: Rect2 = Rect2()
@export var surface_type: StringName = &"stone"
@export var lock_y_to_zero: bool = true
@export var gravity: float = 24.0

var state: State = State.IDLE
var facing_name: StringName = &"down"
var facing_dir: Vector2 = Vector2(0.0, 1.0)
var current_input_dir: Vector2 = Vector2.ZERO
var movement_enabled: bool = true
var door_cooldown: float = 0.0

# Verification / cutscene override (does not affect normal manual play)
var use_scripted_input: bool = false
var scripted_input: Vector2 = Vector2.ZERO

var sprite: AnimatedSprite3D
var _step_accum: float = 0.0


func _ready() -> void:
	add_to_group("player")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if lock_y_to_zero else CharacterBody3D.MOTION_MODE_GROUNDED
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.25
	collision_layer = 1
	collision_mask = 1

	var collider := CollisionShape3D.new()
	collider.name = "BodyCollider"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.25
	collider.shape = capsule
	collider.position = Vector3(0.0, 0.625, 0.0)
	add_child(collider)

	sprite = AnimatedSprite3D.new()
	sprite.name = "HeroSprite"
	sprite.sprite_frames = _build_sprite_frames()
	sprite.pixel_size = PIXEL_SIZE
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.shaded = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.position = Vector3(0.0, FOOT_OFFSET_PX * PIXEL_SIZE, 0.0)
	add_child(sprite)

	_add_foot_shadow()
	set_facing(facing_name)


func _build_sprite_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	var sheet := ResourceLoader.load(HERO_SHEET_PATH) as Texture2D
	if sheet == null:
		push_error("PlayerController: missing hero sprite sheet at %s" % HERO_SHEET_PATH)
		return frames

	var dirs := [&"down", &"up", &"left", &"right"]
	for row in dirs.size():
		var dir_name: StringName = dirs[row]
		var idle_anim := StringName("idle_" + String(dir_name))
		frames.add_animation(idle_anim)
		frames.set_animation_speed(idle_anim, 2.2)
		frames.set_animation_loop(idle_anim, true)
		for col in [0, 2]:
			frames.add_frame(idle_anim, _atlas_cell(sheet, col, row))

		var walk_anim := StringName("walk_" + String(dir_name))
		frames.add_animation(walk_anim)
		frames.set_animation_speed(walk_anim, 7.5)
		frames.set_animation_loop(walk_anim, true)
		for col in [1, 0, 3, 2]:
			frames.add_frame(walk_anim, _atlas_cell(sheet, col, row))

	return frames


func _atlas_cell(sheet: Texture2D, col: int, row: int) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = sheet
	at.region = Rect2(col * CELL_SIZE, row * CELL_SIZE, CELL_SIZE, CELL_SIZE)
	return at


func _add_foot_shadow() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FOOT_SHADOW_SHADER
	mat.set_shader_parameter(&"opacity", 0.64)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.05, 0.62)
	quad.orientation = PlaneMesh.FACE_Y
	quad.material = mat
	var shadow := MeshInstance3D.new()
	shadow.name = "FootShadow"
	shadow.mesh = quad
	shadow.position = Vector3(0.0, 0.018, 0.0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)


func set_facing(dir_name: StringName) -> void:
	facing_name = dir_name
	match dir_name:
		&"up":
			facing_dir = Vector2(0.0, -1.0)
		&"down":
			facing_dir = Vector2(0.0, 1.0)
		&"left":
			facing_dir = Vector2(-1.0, 0.0)
		&"right":
			facing_dir = Vector2(1.0, 0.0)
	if sprite and sprite.sprite_frames:
		var anim := StringName("idle_" + String(facing_name))
		if sprite.sprite_frames.has_animation(anim):
			sprite.play(anim)


func set_door_cooldown(seconds: float) -> void:
	door_cooldown = maxf(door_cooldown, seconds)


func _physics_process(delta: float) -> void:
	if door_cooldown > 0.0:
		door_cooldown = maxf(0.0, door_cooldown - delta)

	var input_vec := Vector2.ZERO
	if movement_enabled and not GameState.is_transitioning and not GameState.is_dialogue_active and state != State.TRANSITION:
		if use_scripted_input:
			input_vec = scripted_input.limit_length(1.0)
		else:
			input_vec = Input.get_vector("move_left", "move_right", "move_up", "move_down")

	current_input_dir = input_vec.normalized() if input_vec.length() > 0.05 else Vector2.ZERO

	if current_input_dir.length() > 0.05:
		state = State.WALK
		_update_facing_from_vector(current_input_dir)
		velocity.x = input_vec.x * move_speed
		velocity.z = input_vec.y * move_speed
		if lock_y_to_zero:
			velocity.y = 0.0
		else:
			if not is_on_floor():
				velocity.y -= gravity * delta
			else:
				velocity.y = 0.0
		var prev_pos := global_position
		move_and_slide()
		if lock_y_to_zero:
			global_position.y = 0.0
		if walk_bounds.has_area():
			global_position.x = clampf(global_position.x, walk_bounds.position.x, walk_bounds.end.x)
			global_position.z = clampf(global_position.z, walk_bounds.position.y, walk_bounds.end.y)

		var moved := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z).length()
		_step_accum += moved
		if _step_accum >= 1.35:
			_step_accum = 0.0
			var sfx_id := &"sfx_step_wood" if surface_type == &"wood" else &"sfx_step_stone"
			AudioManager.play_sfx(sfx_id, -13.5, randf_range(0.92, 1.08))

		var walk_anim := StringName("walk_" + String(facing_name))
		if sprite.animation != walk_anim:
			sprite.play(walk_anim)
	else:
		if state == State.WALK:
			state = State.IDLE
		velocity.x = 0.0
		velocity.z = 0.0
		if lock_y_to_zero:
			velocity.y = 0.0
		else:
			if not is_on_floor():
				velocity.y -= gravity * delta
			else:
				velocity.y = 0.0
			move_and_slide()
		_step_accum = 0.4
		var idle_anim := StringName("idle_" + String(facing_name))
		if sprite.animation != idle_anim:
			sprite.play(idle_anim)


func _update_facing_from_vector(v: Vector2) -> void:
	if absf(v.x) > absf(v.y) * 1.08:
		facing_name = &"right" if v.x > 0.0 else &"left"
	else:
		facing_name = &"down" if v.y > 0.0 else &"up"
	facing_dir = v.normalized()
