class_name HD2DCameraRig
extends Node3D
## Telephoto HD-2D tilt-shift camera with dynamic CameraAttributesPractical DOF.

@export var target: Node3D
@export var default_fov: float = 24.0
@export var pitch_degrees: float = -27.5
@export var distance: float = 21.5
@export var focus_height: float = 1.05
@export var follow_speed: float = 7.0
@export var focus_margin: float = 2.4
@export var blur_amount: float = 0.135
@export var near_transition: float = 3.2
@export var far_transition: float = 5.4
@export var follow_bounds: Rect2 = Rect2()

var camera: Camera3D
var _lens: CameraAttributesPractical


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = default_fov
	camera.near = 0.2
	camera.far = 140.0
	camera.rotation_degrees.x = pitch_degrees
	camera.position = camera.basis.z * distance

	_lens = CameraAttributesPractical.new()
	var use_physical_dof := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_lens.dof_blur_near_enabled = use_physical_dof
	_lens.dof_blur_far_enabled = use_physical_dof
	_lens.dof_blur_near_transition = near_transition
	_lens.dof_blur_far_transition = far_transition
	_lens.dof_blur_amount = blur_amount
	camera.attributes = _lens

	add_child(camera)
	camera.make_current()
	snap_to_target()


func snap_to_target() -> void:
	if not is_instance_valid(target):
		_update_dof(global_position)
		return
	var aim := target.global_position + Vector3.UP * focus_height
	global_position = _apply_bounds(aim)
	_update_dof(aim)


func _apply_bounds(aim: Vector3) -> Vector3:
	if follow_bounds.has_area():
		var clamped := Vector2(aim.x, aim.z).clamp(follow_bounds.position, follow_bounds.end)
		return Vector3(clamped.x, aim.y, clamped.y)
	return aim


func _process(delta: float) -> void:
	camera.position = camera.basis.z * distance
	if is_instance_valid(target):
		var aim := target.global_position + Vector3.UP * focus_height
		global_position = global_position.lerp(_apply_bounds(aim), 1.0 - exp(-follow_speed * delta))
		_update_dof(aim)
	else:
		_update_dof(global_position)


func _update_dof(aim: Vector3) -> void:
	var depth := camera.global_basis.z.dot(camera.global_position - aim)
	_lens.dof_blur_near_distance = maxf(camera.near, depth - focus_margin)
	_lens.dof_blur_far_distance = maxf(camera.near, depth + focus_margin)
