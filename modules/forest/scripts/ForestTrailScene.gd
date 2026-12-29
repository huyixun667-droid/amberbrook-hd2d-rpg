class_name ForestTrailScene
extends Node3D

## Stage 4: Original Bioluminescent Mystic Forest Trail Exploration Scene Controller.
## Emits clean transition signals for Stage 1 (Town) and Stage 5 (Boss Altar).

signal exit_to_town_requested()
signal enter_boss_battle_requested()
signal zone_changed(zone_name: String)

@export var camera_offset: Vector3 = Vector3(0.0, 5.2, 8.6)
@export var camera_look_offset: Vector3 = Vector3(0.0, 1.35, -2.2)
@export var camera_follow_speed: float = 5.5
@export var autoplay_bgm: bool = true
@export var show_zone_banner: bool = true

@onready var render_rig: HD2DRenderRig = $HD2DRenderRig
@onready var camera: Camera3D = $MainCamera
@onready var spawn_from_town: Marker3D = $Spawns/SpawnFromTown
@onready var spawn_from_altar: Marker3D = $Spawns/SpawnFromAltar
@onready var exit_town_area: Area3D = $Triggers/ExitToTownArea
@onready var enter_boss_area: Area3D = $Triggers/EnterBossAltarArea
@onready var bgm_player: AudioStreamPlayer = $ForestBGMPlayer
@onready var zone_label: Label = $UI/ZoneBanner/ZoneLabel

var active_player: Node3D
var current_zone: String = ""
var _town_triggered: bool = false
var _boss_triggered: bool = false
var _camera_override: bool = false
var _lantern_lights: Array[OmniLight3D] = []
var _lantern_base_energies: Array[float] = []
var _time_accum: float = 0.0


func _ready() -> void:
	active_player = get_node_or_null("TempTraveler")
	if render_rig != null and camera != null:
		render_rig.bind_camera(camera)
		render_rig.apply_preset(HD2DRenderRig.Preset.FOREST_MYSTIC)

	if exit_town_area != null:
		exit_town_area.body_entered.connect(_on_exit_town_body_entered)
		exit_town_area.body_exited.connect(_on_exit_town_body_exited)
	if enter_boss_area != null:
		enter_boss_area.body_entered.connect(_on_enter_boss_body_entered)
		enter_boss_area.body_exited.connect(_on_enter_boss_body_exited)

	_collect_lantern_lights()

	if autoplay_bgm and bgm_player != null and bgm_player.stream != null:
		if not bgm_player.playing:
			bgm_player.play()

	if active_player != null:
		_snap_camera_to_player()
		_update_zone(active_player.global_position.z, true)


func _collect_lantern_lights() -> void:
	_lantern_lights.clear()
	_lantern_base_energies.clear()
	var lights_root := get_node_or_null("Lighting/WarmLanternLights")
	if lights_root == null:
		return
	for child in lights_root.get_children():
		if child is OmniLight3D:
			_lantern_lights.append(child)
			_lantern_base_energies.append(child.light_energy)


func replace_player(new_player: Node3D, spawn_at: String = "town") -> void:
	var old_temp := get_node_or_null("TempTraveler")
	if old_temp != null and old_temp != new_player:
		old_temp.queue_free()
	if new_player.get_parent() == null:
		add_child(new_player)
	active_player = new_player
	var marker := spawn_from_altar if spawn_at == "altar" else spawn_from_town
	if marker != null:
		active_player.global_position = marker.global_position
	_snap_camera_to_player()
	_update_zone(active_player.global_position.z, true)


func set_camera_override(enabled: bool, cam_pos: Vector3 = Vector3.ZERO, look_target: Vector3 = Vector3.ZERO, fov: float = 34.0) -> void:
	_camera_override = enabled
	if enabled and camera != null:
		camera.global_position = cam_pos
		camera.look_at(look_target, Vector3.UP)
		camera.fov = fov


func set_zone_banner_visible(vis: bool) -> void:
	show_zone_banner = vis
	var banner := get_node_or_null("UI/ZoneBanner")
	if banner != null:
		banner.visible = vis


func _snap_camera_to_player() -> void:
	if active_player == null or camera == null:
		return
	var p := active_player.global_position
	camera.global_position = Vector3(p.x * 0.48 + camera_offset.x, p.y + camera_offset.y, p.z + camera_offset.z)
	camera.look_at(Vector3(p.x * 0.52, p.y + camera_look_offset.y, p.z + camera_look_offset.z), Vector3.UP)


func _process(delta: float) -> void:
	_time_accum += delta
	# Subtle organic firelight flicker on stone lanterns and altar braziers
	for i in range(_lantern_lights.size()):
		var l := _lantern_lights[i]
		var base_e := _lantern_base_energies[i]
		var phase := float(i) * 1.73
		l.light_energy = base_e * (1.0 + 0.085 * sin(_time_accum * 4.8 + phase) + 0.045 * cos(_time_accum * 9.1 + phase * 1.4))

	if active_player == null:
		return

	if not _camera_override and camera != null:
		var p := active_player.global_position
		var target_pos := Vector3(p.x * 0.48 + camera_offset.x, p.y + camera_offset.y, p.z + camera_offset.z)
		camera.global_position = camera.global_position.lerp(target_pos, clampf(delta * camera_follow_speed, 0.0, 1.0))
		camera.look_at(Vector3(p.x * 0.52, p.y + camera_look_offset.y, p.z + camera_look_offset.z), Vector3.UP)

	_update_zone(active_player.global_position.z, false)


func _update_zone(z_pos: float, instant: bool) -> void:
	var next_zone := "Misty Forest Entrance"
	var desired_preset := HD2DRenderRig.Preset.FOREST_MYSTIC
	if z_pos < -12.5:
		next_zone = "Ancient Forest Spirit Altar"
		desired_preset = HD2DRenderRig.Preset.ALTAR_DRAMATIC
	elif z_pos < 8.5:
		next_zone = "Bioluminescent Stream"
		desired_preset = HD2DRenderRig.Preset.FOREST_MYSTIC

	if next_zone != current_zone:
		current_zone = next_zone
		if zone_label != null:
			zone_label.text = current_zone
		zone_changed.emit(current_zone)
		if render_rig != null:
			if instant:
				render_rig.apply_preset(desired_preset)
			else:
				render_rig.transition_to_preset(desired_preset, 1.4)


func _on_exit_town_body_entered(body: Node3D) -> void:
	if _town_triggered:
		return
	if body == active_player or body.is_in_group("player"):
		_town_triggered = true
		exit_to_town_requested.emit()


func _on_exit_town_body_exited(body: Node3D) -> void:
	if body == active_player or body.is_in_group("player"):
		_town_triggered = false


func _on_enter_boss_body_entered(body: Node3D) -> void:
	if _boss_triggered:
		return
	if body == active_player or body.is_in_group("player"):
		_boss_triggered = true
		enter_boss_battle_requested.emit()


func _on_enter_boss_body_exited(body: Node3D) -> void:
	if body == active_player or body.is_in_group("player"):
		_boss_triggered = false
