class_name DoorPortal
extends Area3D
## Intentional push-to-enter recessed doorway trigger.
## Prevents accidental triggering when sliding sideways along the exterior wall.

signal door_opening(portal: DoorPortal)

@export var target_scene: StringName = &"tavern"
@export var target_spawn: StringName = &"tavern_entry"
@export var target_facing: StringName = &"up"
@export var inward_direction: Vector2 = Vector2(0.0, -1.0)
@export var min_alignment_dot: float = 0.68
@export var required_push_time: float = 0.16
@export var open_angle_deg: float = -82.0
@export var open_duration: float = 0.42
@export var pre_fade_hold: float = 0.18

var door_pivot: Node3D = null
var door_blocker: StaticBody3D = null

var _player_inside: PlayerController = null
var _push_timer: float = 0.0
var _triggered: bool = false


func _ready() -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		_player_inside = body
		_push_timer = 0.0


func _on_body_exited(body: Node3D) -> void:
	if body == _player_inside:
		_player_inside = null
		_push_timer = 0.0


func _physics_process(delta: float) -> void:
	if _triggered or _player_inside == null:
		return
	if GameState.is_transitioning or _player_inside.door_cooldown > 0.0:
		_push_timer = 0.0
		return

	var push_dir := _player_inside.current_input_dir
	var inward := inward_direction.normalized()
	# Require player to actively push inward (not sliding sideways past the wall!)
	if push_dir.length() > 0.1 and push_dir.dot(inward) >= min_alignment_dot:
		_push_timer += delta
		if _push_timer >= required_push_time:
			_trigger_door(_player_inside)
	else:
		_push_timer = 0.0


func _trigger_door(player: PlayerController) -> void:
	_triggered = true
	player.movement_enabled = false
	player.state = PlayerController.State.TRANSITION
	AudioManager.play_sfx(&"sfx_door_push", -2.5, 1.0)

	if is_instance_valid(door_blocker):
		for child in door_blocker.get_children():
			if child is CollisionShape3D:
				child.set_deferred("disabled", true)

	if is_instance_valid(door_pivot):
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(door_pivot, "rotation_degrees:y", open_angle_deg, open_duration)
		# Gently step the hero slightly into the doorway as the door swings open
		var step_target := player.global_position + Vector3(inward_direction.x, 0.0, inward_direction.y).normalized() * 0.42
		tw.parallel().tween_property(player, "global_position", step_target, open_duration)
		await tw.finished

	door_opening.emit(self)

	if pre_fade_hold > 0.0:
		await get_tree().create_timer(pre_fade_hold).timeout

	SceneRouter.transition_to(target_scene, target_spawn, target_facing, 0.36)
