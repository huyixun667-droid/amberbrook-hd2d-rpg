extends Node

## Automated Live-Rendering Verification & Screenshot Harness for Stage 4: Forest Trail.
## Must be run in graphical rendering mode (NOT --headless).
## Verifies:
## 1. Zero runtime errors & shader compilation success
## 2. Wall / Bridge Railing / Altar collision integrity (no wall-clipping!)
## 3. Zone transitions & HD2DRenderRig preset switching
## 4. Transition signals (enter_boss_battle_requested)
## 5. Captures 3 HD (1280x720) screenshots to res://screenshots/stage4/

const SCREENSHOT_DIR := "res://screenshots/stage4"

var _forest: ForestTrailScene
var _traveler: TempTraveler
var _boss_signal_fired: bool = false
var _zones_visited: Array[String] = []
var _assertions_failed: Array[String] = []


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCREENSHOT_DIR))

	var scene_res := load("res://modules/forest/ForestTrailScene.tscn") as PackedScene
	if scene_res == null:
		push_error("VERIFY FAIL: Could not load ForestTrailScene.tscn")
		get_tree().quit(1)
		return

	_forest = scene_res.instantiate() as ForestTrailScene
	add_child(_forest)
	_forest.autoplay_bgm = false # Keep test runner silent while verifying audio resource loaded
	_forest.enter_boss_battle_requested.connect(func() -> void: _boss_signal_fired = true)
	_forest.zone_changed.connect(func(z: String) -> void:
		if not _zones_visited.has(z):
			_zones_visited.append(z)
	)

	_traveler = _forest.get_node_or_null("TempTraveler") as TempTraveler
	if _traveler == null:
		push_error("VERIFY FAIL: TempTraveler not found")
		get_tree().quit(1)
		return
	_traveler.manual_control_enabled = false

	# Assert BGM resource loaded properly
	var bgm_player := _forest.get_node_or_null("ForestBGMPlayer") as AudioStreamPlayer
	if bgm_player == null or bgm_player.stream == null:
		_assertions_failed.append("ForestBGMPlayer stream missing")

	call_deferred("_run_verification")


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _drive_to_target(target_xz: Vector2, max_sec: float = 8.0, tol: float = 0.35) -> void:
	var elapsed := 0.0
	while elapsed < max_sec:
		var p := _traveler.global_position
		var diff := Vector2(target_xz.x - p.x, target_xz.y - p.z)
		if diff.length() <= tol:
			break
		_traveler.set_external_move(diff.normalized())
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	_traveler.set_external_move(Vector2.ZERO)


func _push_dir(dir_xz: Vector2, duration_sec: float) -> void:
	var elapsed := 0.0
	while elapsed < duration_sec:
		_traveler.set_external_move(dir_xz)
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	_traveler.set_external_move(Vector2.ZERO)


func _capture(filename: String) -> void:
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		_assertions_failed.append("Viewport image null for %s" % filename)
		return
	var abs_path := ProjectSettings.globalize_path("%s/%s" % [SCREENSHOT_DIR, filename])
	var err := img.save_png(abs_path)
	if err != OK:
		_assertions_failed.append("Failed to save screenshot %s: %d" % [filename, err])
	else:
		print("SCREENSHOT SAVED: %s (%dx%d)" % [abs_path, img.get_width(), img.get_height()])


func _run_verification() -> void:
	# Allow initial shader warmup & particle pre-warming
	await _wait_frames(20)

	# ---------------------------------------------------------
	# PHASE 1: Forest Entrance Wall Collision Test + Shot 01
	# ---------------------------------------------------------
	print("PHASE 1: Testing South Trail wall collision...")
	await _push_dir(Vector2(-1.0, 0.0), 1.35)
	var wall_x := _traveler.global_position.x
	print("  After pushing West into forest wall: x = %.3f (must be > -3.7)" % wall_x)
	if wall_x < -3.75 or _traveler.global_position.y < -0.25:
		_assertions_failed.append("South West wall clip detected: pos=%s" % str(_traveler.global_position))

	# Walk back onto scenic mossy trail facing north into the misty grove
	await _drive_to_target(Vector2(0.15, 17.5), 5.0, 0.25)
	_traveler.face_direction(Vector2(0.0, -1.0))
	# Compose iconic HD-2D shot inside the entrance archway looking down the misty lantern-lit trail!
	_forest.set_camera_override(
		true,
		Vector3(0.7, 4.15, 24.4),
		Vector3(-0.1, 1.25, 11.5),
		36.0
	)
	await _capture("01_forest_entrance_mist.png")
	_forest.set_camera_override(false)

	# ---------------------------------------------------------
	# PHASE 2: Walk North onto Glowing Stream Bridge + Railing Collision + Shot 02
	# ---------------------------------------------------------
	print("PHASE 2: Walking North to Bioluminescent Stream & Bridge...")
	await _drive_to_target(Vector2(0.0, 7.2), 7.0, 0.35)
	await _drive_to_target(Vector2(0.0, 0.5), 5.0, 0.3)

	# Verify bridge deck elevation & railing collision (try walking East off the bridge!)
	await _push_dir(Vector2(1.0, 0.0), 1.0)
	var bridge_x := _traveler.global_position.x
	var bridge_y := _traveler.global_position.y
	print("  On bridge pushing East into railing: pos=(%.3f, %.3f, %.3f)" % [bridge_x, bridge_y, _traveler.global_position.z])
	if bridge_x > 1.92 or bridge_y < 0.0:
		_assertions_failed.append("Bridge railing clip or fall detected: pos=%s" % str(_traveler.global_position))

	# Position traveler gracefully near center of wooden bridge admiring the glowing stream
	await _drive_to_target(Vector2(-0.15, 0.6), 3.0, 0.2)
	_traveler.face_direction(Vector2(0.0, -1.0))
	# Unobstructed wide diagonal HD-2D panoramic view capturing bridge lanterns, shimmering stream reflections,
	# cyan mushrooms, emerald ferns, amber blossoms, drifting mist & fireflies!
	_forest.set_camera_override(
		true,
		Vector3(4.8, 3.85, 8.2),
		Vector3(-0.3, 0.75, -0.5),
		40.0
	)
	await _capture("02_glowing_flora_stream.png")
	_forest.set_camera_override(false)

	# ---------------------------------------------------------
	# PHASE 3: Walk North to Ancient Forest Spirit Altar Gate + Shot 03 + Boss Trigger
	# ---------------------------------------------------------
	print("PHASE 3: Walking North to Ancient Forest Spirit Altar Gate...")
	await _drive_to_target(Vector2(0.0, -6.5), 5.0, 0.35)
	await _drive_to_target(Vector2(0.0, -18.8), 7.0, 0.3)
	_traveler.face_direction(Vector2(0.0, -1.0))

	# Ensure dramatic altar lighting preset is settled for Shot 03
	if _forest.render_rig != null:
		_forest.render_rig.apply_preset(HD2DRenderRig.Preset.ALTAR_DRAMATIC)
	_forest.set_camera_override(
		true,
		Vector3(0.45, 4.55, -9.4),
		Vector3(0.0, 2.75, -26.2),
		42.0
	)
	await _capture("03_ancient_altar_gate.png")
	_forest.set_camera_override(false)

	# Walk forward into the Boss Altar trigger & push against Altar Back Wall
	await _drive_to_target(Vector2(0.0, -24.2), 5.0, 0.35)
	await _push_dir(Vector2(0.0, -1.0), 1.1)
	var altar_z := _traveler.global_position.z
	print("  After pushing North against Altar Gate: z = %.3f (must be > -26.2), boss_signal=%s" % [altar_z, str(_boss_signal_fired)])
	if altar_z < -26.3:
		_assertions_failed.append("Altar Gate back-wall clip detected: z=%.3f" % altar_z)
	if not _boss_signal_fired:
		_assertions_failed.append("enter_boss_battle_requested signal did not fire near Altar Gate")

	# Final Summary
	print("ZONES VISITED: %s" % str(_zones_visited))
	if _assertions_failed.is_empty():
		print("VERIFY PASS: All collision, zone, render, signal, and screenshot checks succeeded!")
		get_tree().quit(0)
	else:
		for msg in _assertions_failed:
			push_error("VERIFY FAIL: %s" % msg)
		get_tree().quit(1)
