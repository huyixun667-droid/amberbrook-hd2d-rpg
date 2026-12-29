class_name StageTestPlayer
extends CharacterBody3D
## Lightweight HD-2D pixel traveler controller used ONLY by standalone Stage 2/3 verification scenes.
## Zero dependency on project.godot InputMap: uses raw WASD / Arrow keys (and InputMap if defined).

const PLAYER_SHEET := "res://modules/npcs/assets/npc_player_sheet.png"
const SHADOW_TEX := "res://modules/npcs/assets/npc_shadow.png"

@export var move_speed: float = 4.2
@export var dialogue_ui: DialogueUI = null

var _sprite: Sprite3D
var _anim_t: float = 0.0
var _step_bob: float = 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	collision_mask = 1

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.34
	cyl.height = 1.4
	col.shape = cyl
	col.position = Vector3(0, 0.7, 0)
	add_child(col)

	var shadow := Sprite3D.new()
	if ResourceLoader.exists(SHADOW_TEX):
		shadow.texture = load(SHADOW_TEX)
	shadow.pixel_size = 0.032
	shadow.axis = Vector3.AXIS_Y
	shadow.position = Vector3(0, 0.018, 0)
	shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow.shaded = false
	shadow.transparent = true
	add_child(shadow)

	_sprite = Sprite3D.new()
	if ResourceLoader.exists(PLAYER_SHEET):
		_sprite.texture = load(PLAYER_SHEET)
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.pixel_size = 0.036
	_sprite.position = Vector3(0, 20.0 * 0.036, 0)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	if dialogue_ui != null and dialogue_ui.is_active():
		velocity = Vector3.ZERO
		return

	var ix := 0.0
	var iz := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		ix -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		ix += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		iz -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		iz += 1.0

	var dir := Vector3(ix, 0.0, iz)
	if dir.length() > 0.01:
		dir = dir.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		if ix < -0.1:
			_sprite.flip_h = true
		elif ix > 0.1:
			_sprite.flip_h = false
		_step_bob += delta * 14.0
		_sprite.position.y = 20.0 * 0.036 + abs(sin(_step_bob)) * 0.08
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 10.0 * delta)
		_sprite.position.y = move_toward(_sprite.position.y, 20.0 * 0.036, delta * 1.5)

	velocity.y = 0.0
	move_and_slide()

	_anim_t += delta
	_sprite.frame = int(_anim_t * 2.5) % 4
