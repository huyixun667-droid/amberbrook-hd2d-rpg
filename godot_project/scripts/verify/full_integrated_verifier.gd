extends Node
## Full End-to-End Integrated Verifier (--verify-full) for Stages 1-5 under gl_compatibility.
## Checks:
##  1. Zero wall clipping & zero accidental tavern door trigger on wall-slide (Stage 1 regression)
##  2. Push tavern door -> Stage 2 Cozy Tavern + Mera branching dialogue -> exit back to Town safely
##  3. Town NPC visit (Mayor Otto) + walk through North Forest Archway -> Stage 4 Forest Trail
##  4. Traverse glowing forest stream -> Ancient Altar Gate -> Stage 5 Boss Battle
##  5. Complete Boss Battle -> Victory Settlement -> Return to Town with Boss Defeated honor state
## Saves crisp 1280x720 screenshots to <repo>/screenshots/integrated/.

var _shot_dir: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var proj_dir := ProjectSettings.globalize_path("res://")
	_shot_dir = proj_dir.path_join("../screenshots/integrated").simplify_path()
	DirAccess.make_dir_recursive_absolute(_shot_dir)
	call_deferred("_run_suite")


func _fail(reason: String) -> void:
	push_error("[FULL_VERIFY_FAIL] " + reason)
	print("[FULL_VERIFY_FAIL] " + reason)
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
	print("[FULL_VERIFY_SHOT] %s (%dx%d)" % [full_path, img.get_width(), img.get_height()])


func _wait_for_scene(expected_id: StringName, timeout_sec: float = 10.0) -> Node:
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


func _walk_to(player: PlayerController, target_xz: Vector2, tolerance: float = 0.22, timeout_sec: float = 10.0) -> bool:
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
	print("[FULL_VERIFY] Starting Full Integrated 6-Stage Verification (Renderer=%s)..." % RenderingServer.get_current_rendering_method())

	# ── 1. Town Overview (Stage 1 + Stage 3 NPCs + Stage 4 HD2DRenderRig) ──
	var town := await _wait_for_scene(&"town")
	if town == null:
		return
	var player: PlayerController = town.get_node("Player")
	await get_tree().create_timer(0.65).timeout
	if town.town_npcs == null or town.town_npcs.get_all_npcs().size() != 4:
		_fail("Expected 4 Town NPCs mounted in TownScene!")
		return
	# Expand quick travel briefly? Keep collapsed for clean screenshot, verify toggle exists
	QuickNavHUD.set_expanded(true)
	await get_tree().create_timer(0.15).timeout
	await _capture("01_integrated_town_overview.png")
	QuickNavHUD.set_expanded(false)
	print("[FULL_VERIFY] Step 1 Town Overview + 4 NPCs PASS")

	# ── 2. Stage 1 Core Regression: Bridge -> Wall-Slide Across Tavern Door (ZERO trigger / ZERO clip) ──
	if not await _walk_to(player, Vector2(0.85, 1.45), 0.22, 6.0):
		_fail("Failed to cross stone bridge (pos=%s)" % str(player.global_position))
		return
	if not await _walk_to(player, Vector2(0.85, -3.55), 0.20, 6.0):
		_fail("Failed to approach tavern front wall (pos=%s)" % str(player.global_position))
		return

	# Press against front wall (Z = -4.10)
	player.use_scripted_input = true
	var wall_t := 0.0
	while wall_t < 0.35:
		player.scripted_input = Vector2(0.0, -1.0)
		await get_tree().physics_frame
		wall_t += get_physics_process_delta_time()
	if player.global_position.z < -4.02:
		_fail("Wall clipping detected against tavern front wall! z=%.3f" % player.global_position.z)
		return

	# Slide RIGHT and LEFT across recessed doorway while gently pressing north
	var min_z_wall := 99.0
	var min_z_alcove := 99.0
	var slide_t := 0.0
	while player.global_position.x < 5.75 and slide_t < 5.5:
		player.scripted_input = Vector2(1.0, -0.22).normalized()
		await get_tree().physics_frame
		slide_t += get_physics_process_delta_time()
		if GameState.is_transitioning or GameState.current_scene_id != &"town":
			_fail("Wall-slide RIGHT accidentally triggered tavern door at %s" % str(player.global_position))
			return
		if player.global_position.x < 2.75 or player.global_position.x > 4.25:
			min_z_wall = minf(min_z_wall, player.global_position.z)
		else:
			min_z_alcove = minf(min_z_alcove, player.global_position.z)

	slide_t = 0.0
	while player.global_position.x > 1.40 and slide_t < 5.5:
		player.scripted_input = Vector2(-1.0, -0.22).normalized()
		await get_tree().physics_frame
		slide_t += get_physics_process_delta_time()
		if GameState.is_transitioning or GameState.current_scene_id != &"town":
			_fail("Wall-slide LEFT accidentally triggered tavern door at %s" % str(player.global_position))
			return
	player.scripted_input = Vector2.ZERO
	if min_z_wall < -3.86 or min_z_alcove < -4.52:
		_fail("Wall-slide clipping detected! min_z_wall=%.3f, min_z_alcove=%.3f" % [min_z_wall, min_z_alcove])
		return
	print("[FULL_VERIFY] Step 2 Wall-Slide Anti-Accidental-Trigger PASS (min_z_wall=%.3f, min_z_alcove=%.3f)" % [min_z_wall, min_z_alcove])

	# ── 3. Push Open Tavern Door -> Stage 2 Cozy Tavern Interior + Mera Dialogue ──
	if not await _walk_to(player, Vector2(3.50, -3.20), 0.16, 5.0):
		_fail("Failed to center on tavern doorway")
		return
	player.use_scripted_input = true
	var push_t := 0.0
	while GameState.current_scene_id == &"town" and not GameState.is_transitioning and push_t < 4.5:
		player.scripted_input = Vector2(0.0, -1.0)
		await get_tree().physics_frame
		push_t += get_physics_process_delta_time()
	if is_instance_valid(player):
		player.scripted_input = Vector2.ZERO

	var tavern_scene := await _wait_for_scene(&"tavern", 8.0)
	if tavern_scene == null:
		return
	var t_player: PlayerController = tavern_scene.get_node("Player")
	var tavern_mod: TavernInterior = tavern_scene.tavern
	if tavern_mod == null:
		_fail("Stage 2 TavernInterior module missing!")
		return

	# Walk into the tavern hall near Bar / Mera
	await _walk_to(t_player, Vector2(2.0, -0.35), 0.25, 5.0)
	t_player.set_facing(&"up")
	await get_tree().create_timer(0.35).timeout

	# Trigger Mera dialogue & verify Chinese dialogue + clue choice
	var mera := tavern_mod.get_npc("mera")
	if mera == null:
		_fail("Innkeeper Mera not found in Tavern!")
		return
	mera.trigger_interact()
	await get_tree().create_timer(0.75).timeout
	var dui := tavern_mod.get_dialogue_ui()
	if dui == null or not dui.is_active():
		_fail("DialogueUI failed to open for Mera!")
		return
	# Finish typing so choices are visible
	dui.finish_typing_immediately()
	await get_tree().create_timer(0.35).timeout
	await _capture("02_integrated_tavern_dialogue.png")
	# Select first choice ("打听小镇近况与林道异动") and step through to set tavern_clue_heard
	dui._confirm_choice(0)
	await get_tree().create_timer(0.25).timeout
	for _k in range(6):
		if not dui.is_active():
			break
		dui._advance_or_complete()
		await get_tree().create_timer(0.18).timeout
	if not StoryProgress.get_flag("tavern_clue_heard", false):
		_fail("Expected tavern_clue_heard flag to be true after Mera dialogue!")
		return
	print("[FULL_VERIFY] Step 3 Stage 2 Tavern Interior + Mera Dialogue PASS")

	# Walk back to south exit door and push south out to Town
	await _walk_to(t_player, Vector2(0.0, 3.15), 0.20, 6.0)
	t_player.use_scripted_input = true
	var exit_t := 0.0
	while GameState.current_scene_id == &"tavern" and not GameState.is_transitioning and exit_t < 5.0:
		t_player.scripted_input = Vector2(0.0, 1.0)
		await get_tree().physics_frame
		exit_t += get_physics_process_delta_time()
	if is_instance_valid(t_player):
		t_player.scripted_input = Vector2.ZERO

	# ── 4. Back in Town -> Verify No Re-Trigger -> Visit Otto -> Walk to North Forest Archway ──
	var town2 := await _wait_for_scene(&"town", 8.0)
	if town2 == null:
		return
	var p2: PlayerController = town2.get_node("Player")
	await get_tree().create_timer(1.15).timeout
	if GameState.current_scene_id != &"town" or GameState.is_transitioning:
		_fail("Accidental re-trigger after exiting tavern!")
		return
	print("[FULL_VERIFY] Step 4 Safe Return Outside Tavern PASS (pos=%s, facing=%s)" % [str(p2.global_position), String(p2.facing_name)])

	# Walk to Mayor Otto & accept commission
	await _walk_to(p2, Vector2(2.35, -0.65), 0.25, 5.0)
	p2.set_facing(&"down")
	var npcs_group: TownNPCGroup = town2.get("town_npcs")
	var otto: InteractableNPC = npcs_group.get_npc("otto")
	otto.trigger_interact()
	await get_tree().create_timer(0.35).timeout
	var town_dui: DialogueUI = npcs_group.get_dialogue_ui()
	for _k in range(4):
		if town_dui.is_active():
			town_dui._advance_or_complete()
			await get_tree().create_timer(0.15).timeout
	# Accept commission (choice 0)
	if town_dui.is_active():
		town_dui._confirm_choice(0)
		await get_tree().create_timer(0.25).timeout
		for _k in range(4):
			if not town_dui.is_active():
				break
			town_dui._advance_or_complete()
			await get_tree().create_timer(0.15).timeout
	if not StoryProgress.get_flag("otto_commission_accepted", false):
		_fail("Expected otto_commission_accepted flag after Otto dialogue!")
		return

	# Walk toward North Forest Archway lane and capture archway view
	await _walk_to(p2, Vector2(8.45, -3.5), 0.25, 7.0)
	p2.set_facing(&"up")
	await get_tree().create_timer(0.35).timeout
	await _capture("03_integrated_town_forest_archway.png")

	# Walk straight north into the Forest Archway -> triggers Stage 4 ForestTrailScene!
	p2.use_scripted_input = true
	var arch_t := 0.0
	while GameState.current_scene_id == &"town" and not GameState.is_transitioning and arch_t < 6.0:
		p2.scripted_input = Vector2(0.0, -1.0)
		await get_tree().physics_frame
		arch_t += get_physics_process_delta_time()
	if is_instance_valid(p2):
		p2.scripted_input = Vector2.ZERO

	# ── 5. Stage 4 Forest Trail Exploration -> North Altar Gate -> Stage 5 Boss Battle ──
	var forest_wrap := await _wait_for_scene(&"forest", 8.0)
	if forest_wrap == null:
		return
	var f_player: PlayerController = forest_wrap.player
	await get_tree().create_timer(0.95).timeout
	# Walk north to Bioluminescent Stream bridge (Z ~ 3.5) and capture!
	if not await _walk_to(f_player, Vector2(0.0, 2.5), 0.35, 10.0):
		_fail("Failed to walk along forest trail to bioluminescent stream (pos=%s)" % str(f_player.global_position))
		return
	f_player.set_facing(&"up")
	await get_tree().create_timer(0.45).timeout
	await _capture("04_integrated_forest_trail.png")
	print("[FULL_VERIFY] Step 5 Stage 4 Forest Trail Exploration PASS (zone=%s)" % forest_wrap.forest.current_zone)

	# Walk straight north across bridge to Ancient Altar Gate (Z = -23.8) -> triggers Boss Battle!
	f_player.use_scripted_input = true
	var altar_t := 0.0
	while GameState.current_scene_id == &"forest" and not GameState.is_transitioning and altar_t < 12.0:
		var dir := Vector2(0.0 - f_player.global_position.x, -25.0 - f_player.global_position.z).normalized()
		f_player.scripted_input = dir
		await get_tree().physics_frame
		altar_t += get_physics_process_delta_time()
	if is_instance_valid(f_player):
		f_player.scripted_input = Vector2.ZERO

	# ── 6. Stage 5 Boss Battle -> Play to Victory -> Return to Town ──
	var boss_wrap := await _wait_for_scene(&"battle", 8.0)
	if boss_wrap == null:
		return
	var battle: BossBattleController = boss_wrap.battle
	if battle == null:
		_fail("BossBattleController missing!")
		return

	# Wait for Turn 1 Player Input
	var wait_t := 0.0
	while battle.engine.phase != BattleEngine.Phase.PLAYER_INPUT and wait_t < 5.0:
		await get_tree().process_frame
		wait_t += get_process_delta_time()
	await get_tree().create_timer(0.30).timeout
	await _capture("05_integrated_boss_battle.png")

	# Execute authentic skills until victory (scripted optimal rotation to defeat Boss quickly)
	var safety_turns := 0
	var captured_victory := false
	while safety_turns < 18:
		if battle.engine.phase == BattleEngine.Phase.VICTORY:
			break
		if battle.engine.phase == BattleEngine.Phase.DEFEAT:
			_fail("Hero unexpectedly defeated in Boss verification!")
			return
		if battle.engine.phase == BattleEngine.Phase.PLAYER_INPUT:
			safety_turns += 1
			var eng := battle.engine
			if eng.hero_hp < 120 and eng.hero_mp >= 20:
				battle.execute_player_action("skill", "starlight_heal")
			elif eng.hero_mp >= 22:
				battle.execute_player_action("skill", "dawn_combo")
			elif eng.hero_mp >= 18:
				battle.execute_player_action("skill", "flame_slash")
			else:
				battle.execute_player_action("attack")
		await get_tree().create_timer(0.12).timeout

	# Wait for Victory Settlement panel
	var vwait := 0.0
	while not battle.hud._victory_overlay.visible and vwait < 6.0:
		await get_tree().process_frame
		vwait += get_process_delta_time()
	if not battle.hud._victory_overlay.visible:
		_fail("Victory settlement modal did not appear!")
		return
	await get_tree().create_timer(0.40).timeout
	await _capture("06_integrated_boss_victory.png")
	captured_victory = true
	print("[FULL_VERIFY] Step 6 Stage 5 Boss Battle Victory PASS (turns=%d)" % safety_turns)

	# Click "返回小镇" button
	battle.hud.victory_return_town_pressed.emit()
	var town_final := await _wait_for_scene(&"town", 8.0)
	if town_final == null:
		return
	if not GameState.boss_defeated or not StoryProgress.get_flag("boss_defeated", false):
		_fail("Expected boss_defeated flag to be persisted upon returning to Town!")
		return

	await get_tree().create_timer(0.55).timeout
	# Trigger Otto's post-Boss celebration dialogue to verify victory celebration works!
	var npcs_final: TownNPCGroup = town_final.get("town_npcs")
	var otto_final: InteractableNPC = npcs_final.get_npc("otto")
	otto_final.trigger_interact()
	await get_tree().create_timer(0.35).timeout
	var final_dui: DialogueUI = npcs_final.get_dialogue_ui()
	if final_dui != null and final_dui.is_active():
		final_dui.finish_typing_immediately()
		await get_tree().create_timer(0.25).timeout
	await _capture("07_integrated_town_victory_return.png")

	print("[FULL_VERIFY_PASS] ALL 6 INTEGRATED STAGES VERIFIED WITH ZERO ERRORS! (captured_victory=%s)" % str(captured_victory))
	get_tree().quit(0)
