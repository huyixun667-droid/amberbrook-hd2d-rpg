class_name TempTraveler
extends CharacterBody3D

## Temporary standalone HD-2D Pixel Traveler for Stage 4 Forest Trail verification.
## Designed to be seamlessly swapped out for Stage 1's main player controller on integration.

@export var move_speed: float = 5.2
@export var gravity: float = 22.0
@export var anim_fps: float = 7.5
@export var manual_control_enabled: bool = true

@onready var sprite: Sprite3D = $Sprite3D
@onready var lantern_light: OmniLight3D = $LanternLight

var facing_row: int = 1 # 0=Down(+Z), 1=Up(-Z), 2=Left(-X), 3=Right(+X)
var _anim_time: float = 0.0
var _base_lantern_energy: float = 1.05
var _flicker_t: float = 0.0
var _external_move_dir: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("player")
	if sprite != null:
		sprite.hframes = 4
		sprite.vframes = 4
		sprite.frame_coords = Vector2i(0, facing_row)


func set_external_move(dir_xz: Vector2) -> void:
	_external_move_dir = dir_xz


func face_direction(dir_xz: Vector2) -> void:
	if dir_xz.length_squared() < 0.001:
		return
	if absf(dir_xz.x) > absf(dir_xz.y):
		facing_row = 3 if dir_xz.x > 0.0 else 2
	else:
		facing_row = 0 if dir_xz.y > 0.0 else 1
	if sprite != null:
		sprite.frame_coords = Vector2i(0, facing_row)


func _physics_process(delta: float) -> void:
	_flicker_t += delta
	if lantern_light != null:
		lantern_light.light_energy = _base_lantern_energy + sin(_flicker_t * 6.3) * 0.12 + cos(_flicker_t * 11.7) * 0.06

	var input_dir := Vector2.ZERO
	if _external_move_dir.length_squared() > 0.0001:
		input_dir = _external_move_dir
	elif manual_control_enabled:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			input_dir.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			input_dir.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			input_dir.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			input_dir.x += 1.0

	if input_dir.length_squared() > 1.0:
		input_dir = input_dir.normalized()

	velocity.x = input_dir.x * move_speed
	velocity.z = input_dir.y * move_speed

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	if sprite != null:
		if input_dir.length_squared() > 0.01:
			if absf(input_dir.x) > absf(input_dir.y):
				facing_row = 3 if input_dir.x > 0.0 else 2
			else:
				facing_row = 0 if input_dir.y > 0.0 else 1
			_anim_time += delta * anim_fps
			var col_idx := int(floor(_anim_time)) % 4
			sprite.frame_coords = Vector2i(col_idx, facing_row)
		else:
			_anim_time = 0.0
			sprite.frame_coords = Vector2i(0, facing_row)
