extends Node
## Automated graphical Stage 1 verification runner (--verify-stage1).
## Drives the protagonist through all 5 acceptance milestones, asserts physics & door rules,
## and saves 1280x720 screenshots to <repo>/screenshots/stage1/.

var _shot_dir: String = ""
var _door_opened_flag: bool = false
var _door_shot_captured: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var proj_dir := ProjectSettings.globalize_path("res://")
	_shot_dir = proj_dir.path_join("../screenshots/stage1").simplify_path()
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	call_deferred("_run_suite")


func _fail(reason: String) -> void:
	push_error("[VERIFY_FAIL] " + reason)
	print("[VERIFY_FAIL] " + reason)
	get_tree().quit(1)


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := _shot_dir.path_join(filename)
	var err := img.save_png(full_path)
	if err != OK:
		_fail("Failed to save screenshot %s (err=%d)" % [full_path, err])
		return
	print("[VERIFY_SHOT] %s (%dx%d)" % [full_path, img.get_width(), img.get_height()])


func _wait_for_scene(expected_id: StringName, timeout_sec: float = 8.0) -> Node:
	var elapsed := 0.0
	while elapsed < timeout_sec:
		var cur := get_tree().current_scene
		if cur != null and GameState.current_scene_id == expected_id and not GameState.is_transitioning:
			return cur
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	_fail("Timeout waiting for scene '%s' (current='%s', transitioning=%s)" % [
		String(expected_id), String(GameState.current_scene_id), str(GameState.is_transitioning)])
	return null


func _walk_to(player: PlayerController, target_xz: Vector2, tolerance: float = 0.16, timeout_sec: float = 8.0) -> bool:
	player.use_scripted_input = true
	var elapsed := 0.0
	while elapsed < timeout_sec:
		if not is_instance_valid(player) or GameState.is_transitioning:
			return false
		var cur := Vector2(player.global_position.x, player.global_position.z)
		var delta := target_xz - cur
		if delta.length() <= tolerance:
			player.scripted_input = Vector2.ZERO
			return true
		player.scripted_input = delta.normalized()
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
	player.scripted_input = Vector2.ZERO
	return false


func _run_suite() -> void:
	print("[VERIFY] Starting Stage 1 automated verification...")

	# ── 1. Town Entrance ──
	var town := await _wait_for_scene(&"town")
	if town == null:
		return
	var player: PlayerController = town.get_node("Player")
	await get_tree().create_timer(0.65).timeout
	print("[VERIFY] Step 1 Town Entrance pos=%s" % str(player.global_position))
	await _capture("01_town_entrance.png")

	# ── 2. Walk across bridge to Tavern front wall & slide sideways across doorway ──
	if not await _walk_to(player, Vector2(0.85, 1.45), 0.20, 6.0):
		_fail("Could not cross stone bridge to town square (pos=%s)" % str(player.global_position))
		return
	if not await _walk_to(player, Vector2(0.85, -3.55), 0.18, 6.0):
		_fail("Could not approach tavern left front wall (pos=%s)" % str(player.global_position))
		return

	# Press against front wall (Z=-4.10) to verify zero wall clipping
	player.use_scripted_input = true
	var wall_press_t := 0.0
	while wall_press_t < 0.35:
		player.scripted_input = Vector2(0.0, -1.0)
		await get_tree().physics_frame
		wall_press_t += get_physics_process_delta_time()
	var hugged_z := player.global_position.z
	if hugged_z < -4.02:
		_fail("Wall clipping detected against tavern front wall! z=%.3f" % hugged_z)
		return
	print("[VERIFY] Hugged tavern front wall at z=%.3f (wall face at -4.10)" % hugged_z)

	# Wall-slide RIGHT across the recessed doorway while gently pushing against the wall
	var min_z_solid_wall := 99.0
	var min_z_alcove := 99.0
	var slide_shot_done := false
	var slide_t := 0.0
	while player.global_position.x < 5.75 and slide_t < 5.5:
		player.scripted_input = Vector2(1.0, -0.22).normalized()
		await get_tree().physics_frame
		slide_t += get_physics_process_delta_time()
		var px := player.global_position.x
		var pz := player.global_position.z
		if px < 2.75 or px > 4.25:
			min_z_solid_wall = minf(min_z_solid_wall, pz)
		else:
			min_z_alcove = minf(min_z_alcove, pz)
		if GameState.is_transitioning or GameState.current_scene_id != &"town":
			_fail("Wall-slide RIGHT accidentally triggered tavern door at pos=%s!" % str(player.global_position))
			return
		if not slide_shot_done and player.global_position.x >= 3.45:
			slide_shot_done = true
			await _capture("02_wall_slide_no_trigger.png")

	# Also slide LEFT back across the doorway hugged against the wall
	slide_t = 0.0
	while player.global_position.x > 1.40 and slide_t < 5.5:
		player.scripted_input = Vector2(-1.0, -0.22).normalized()
		await get_tree().physics_frame
		slide_t += get_physics_process_delta_time()
		var px := player.global_position.x
		var pz := player.global_position.z
		if px < 2.75 or px > 4.25:
			min_z_solid_wall = minf(min_z_solid_wall, pz)
		else:
			min_z_alcove = minf(min_z_alcove, pz)
		if GameState.is_transitioning or GameState.current_scene_id != &"town":
			_fail("Wall-slide LEFT accidentally triggered tavern door at pos=%s!" % str(player.global_position))
			return
	player.scripted_input = Vector2.ZERO

	if min_z_solid_wall < -3.86:
		_fail("Wall-slide clipped into solid tavern front wall! min_z_solid_wall=%.3f" % min_z_solid_wall)
		return
	if min_z_alcove < -4.52:
		_fail("Wall-slide clipped past closed recessed door! min_z_alcove=%.3f" % min_z_alcove)
		return
	print("[VERIFY] Step 2 Wall-Slide PASS: traversed X=[0.85..5.75..1.40], min_z_wall=%.3f, min_z_alcove=%.3f, triggered=false" % [
		min_z_solid_wall, min_z_alcove])

	# ── 3. Center on Tavern Doorway & Push Inward (capture door open moment!) ──
	if not await _walk_to(player, Vector2(3.50, -3.20), 0.14, 5.0):
		_fail("Could not center in front of tavern doorway (pos=%s)" % str(player.global_position))
		return

	var portal: DoorPortal = town.tavern_portal
	portal.pre_fade_hold = 0.35
	_door_opened_flag = false
	_door_shot_captured = false
	portal.door_opening.connect(func(_p):
		_door_opened_flag = true
		call_deferred("_capture_door_moment")
	, CONNECT_ONE_SHOT)

	# Push straight north into the recessed doorway
	player.use_scripted_input = true
	var push_t := 0.0
	while not _door_opened_flag and push_t < 4.5:
		player.scripted_input = Vector2(0.0, -1.0)
		await get_tree().physics_frame
		push_t += get_physics_process_delta_time()
	player.scripted_input = Vector2.ZERO

	if not _door_opened_flag:
		_fail("Tavern door failed to open when pushing inward at pos=%s!" % str(player.global_position))
		return

	while not _door_shot_captured:
		await get_tree().process_frame
	print("[VERIFY] Step 3 Door Push PASS: door swung open smoothly")

	# ── 4. Inside Tavern Interior ──
	var tavern := await _wait_for_scene(&"tavern", 8.0)
	if tavern == null:
		return
	var t_player: PlayerController = tavern.get_node("Player")
	# Walk a short step into the warm tavern hall so framing shows bar, hearth, tables, and exit rug
	await _walk_to(t_player, Vector2(0.0, 1.35), 0.16, 4.0)
	t_player.scripted_input = Vector2.ZERO
	t_player.set_facing(&"up")
	await get_tree().create_timer(0.45).timeout
	print("[VERIFY] Step 4 Tavern Interior PASS: pos=%s" % str(t_player.global_position))
	await _capture("04_tavern_interior.png")

	# ── 5. Walk back to South Exit Door & Return Outside Tavern in Town ──
	if not await _walk_to(t_player, Vector2(0.0, 3.25), 0.16, 5.0):
		_fail("Could not approach tavern interior exit (pos=%s)" % str(t_player.global_position))
		return

	t_player.use_scripted_input = true
	var exit_t := 0.0
	while GameState.current_scene_id == &"tavern" and exit_t < 5.0:
		t_player.scripted_input = Vector2(0.0, 1.0)
		await get_tree().physics_frame
		exit_t += get_physics_process_delta_time()
	if is_instance_valid(t_player):
		t_player.scripted_input = Vector2.ZERO

	var town_after := await _wait_for_scene(&"town", 8.0)
	if town_after == null:
		return
	var p_after: PlayerController = town_after.get_node("Player")
	# Wait past cooldown (0.95s) to prove no accidental re-entry or wall-clip
	await get_tree().create_timer(1.15).timeout
	if GameState.current_scene_id != &"town" or GameState.is_transitioning:
		_fail("Unexpected re-trigger after returning to town!")
		return
	var pos_after := p_after.global_position
	if absf(pos_after.x - 3.50) > 0.35 or pos_after.z < -3.35 or pos_after.z > -2.40:
		_fail("Invalid return spawn position outside tavern: %s" % str(pos_after))
		return
	if p_after.facing_name != &"down":
		_fail("Expected hero facing 'down' outside tavern, got '%s'" % String(p_after.facing_name))
		return

	print("[VERIFY] Step 5 Exit Back to Town PASS: pos=%s, facing=%s, re_triggered=false" % [
		str(pos_after), String(p_after.facing_name)])
	await _capture("05_tavern_exit_back_to_town.png")

	print("[VERIFY_PASS] ALL 5 STAGE 1 CHECKS SUCCEEDED WITH ZERO ERRORS.")
	get_tree().quit(0)


func _capture_door_moment() -> void:
	await _capture("03_tavern_door_push.png")
	_door_shot_captured = true
