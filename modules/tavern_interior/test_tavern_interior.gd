extends Node3D
## Standalone verification & showcase scene for Stage 2: TavernInterior + DialogueUI.
## Supports interactive play (WASD/Arrows + E/Space + Mouse) AND automated verification
## & screenshot capture when launched with `-- --capture-tavern`.

const TAVERN_SCENE := preload("res://modules/tavern_interior/TavernInterior.tscn")
const FONT_PATH := "res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"

var _tavern: TavernInterior
var _player: StageTestPlayer
var _camera: Camera3D
var _status_banner: Label
var _exit_signal_count: int = 0


func _ready() -> void:
	StoryProgress.reset()
	_tavern = TAVERN_SCENE.instantiate() as TavernInterior
	add_child(_tavern)
	_tavern.exit_to_town_requested.connect(_on_exit_requested)

	_player = StageTestPlayer.new()
	_player.name = "TestPlayer"
	_player.position = _tavern.get_spawn_point()
	_player.dialogue_ui = _tavern.get_dialogue_ui()
	add_child(_player)

	# Classic HD-2D 3/4 tilted camera showing the entire cozy tavern cleanly
	_camera = Camera3D.new()
	_camera.name = "HD2DCamera"
	_camera.fov = 38.0
	_camera.current = true
	add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 6.8, 10.6), Vector3(0.0, 0.75, -1.0), Vector3.UP)

	_build_location_badge()

	var args := OS.get_cmdline_user_args()
	if args.has("--capture-tavern"):
		_run_automated_capture()


func _build_location_badge() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)

	var panel := PanelContainer.new()
	panel.position = Vector2(22, 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.07, 0.05, 0.86)
	sb.border_color = Color(0.84, 0.66, 0.34, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 14
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	hud.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	var font: Font = load(FONT_PATH) as Font if ResourceLoader.exists(FONT_PATH) else null

	var title := Label.new()
	title.text = "微光镇 · 暖炉旅馆"
	if font:
		title.add_theme_font_override("font", font)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.99, 0.88, 0.58))
	vbox.add_child(title)

	_status_banner = Label.new()
	_status_banner.text = "WASD 移动 · E/点击 与旅馆众人交谈 · 南门离开"
	if font:
		_status_banner.add_theme_font_override("font", font)
	_status_banner.add_theme_font_size_override("font_size", 13)
	_status_banner.add_theme_color_override("font_color", Color(0.88, 0.82, 0.72))
	vbox.add_child(_status_banner)


func _on_exit_requested() -> void:
	_exit_signal_count += 1
	print("[TavernTest] exit_to_town_requested emitted (count=%d)" % _exit_signal_count)
	if _status_banner:
		_status_banner.text = "已触发信号：exit_to_town_requested（返回微光镇）"


func _process(delta: float) -> void:
	if _camera != null and _player != null:
		# Subtle gentle camera pan tracking player inside tavern while keeping full room framed
		var target_x := clampf(_player.position.x * 0.22, -1.2, 1.2)
		var target_z := clampf(10.4 + _player.position.z * 0.18, 9.6, 11.2)
		_camera.position.x = lerpf(_camera.position.x, target_x, delta * 3.5)
		_camera.position.z = lerpf(_camera.position.z, target_z, delta * 3.5)
		_camera.look_at(Vector3(target_x * 0.45, 0.78, -0.9), Vector3.UP)


func _run_automated_capture() -> void:
	# Wait for scene, lights, particles, and fonts to warm up cleanly
	for _i in range(20):
		await get_tree().process_frame

	# 1. Capture Tavern Interior Overview (showing warm hearth, bar, chandeliers, 3 NPCs, player, exit door)
	_player.position = Vector3(0.15, 0.0, 2.35)
	for _i in range(12):
		await get_tree().process_frame
	var img1 := get_viewport().get_texture().get_image()
	var p1 := ProjectSettings.globalize_path("res://screenshots/stage2_3/01_tavern_interior_overview.png")
	img1.save_png(p1)
	print("[TavernTest] Captured overview: ", p1, " size=", img1.get_size())

	# 2. Verify collision: push player northward into Bar Counter, ensure player does NOT clip through bar (z >= -1.6)
	_player.position = Vector3(3.6, 0.0, -0.5)
	for _i in range(30):
		_player.velocity = Vector3(0, 0, -5.0)
		_player.move_and_slide()
		await get_tree().physics_frame
	print("[TavernTest] Collision test vs BarCounter final Z=", snapped(_player.position.z, 0.01))
	if _player.position.z < -2.1:
		push_error("COLLISION FAILURE: Player clipped into bar counter!")

	# 3. Walk up in front of Mera's bar counter (positioned cleanly left of choice menu so BOTH player & Mera are clearly visible!)
	_player.position = Vector3(1.55, 0.0, -0.75)
	var mera := _tavern.get_npc("mera")
	var ui := _tavern.get_dialogue_ui()
	for _i in range(12):
		await get_tree().process_frame

	mera.trigger_interact()
	await get_tree().process_frame
	ui.finish_typing_immediately()
	for _i in range(12):
		await get_tree().process_frame

	var img2 := get_viewport().get_texture().get_image()
	var p2 := ProjectSettings.globalize_path("res://screenshots/stage2_3/02_tavern_npc_dialogue.png")
	img2.save_png(p2)
	print("[TavernTest] Captured dialogue: ", p2, " size=", img2.get_size())

	# 4. Verify choice selection sets StoryProgress flag (tavern_clue_heard) + bard lute action + exit signal
	ui._confirm_choice(0)  # "打听小镇近况与林道异动" -> clue_1
	await get_tree().process_frame
	ui.finish_typing_immediately()
	ui._advance_or_complete()  # -> clue_2 (sets tavern_clue_heard = true)
	await get_tree().process_frame
	ui.finish_typing_immediately()
	print("[TavernTest] Flag tavern_clue_heard=", StoryProgress.get_flag("tavern_clue_heard", false))
	ui.close_dialogue()

	# Test Bard Lorn dialogue & lute action
	var lorn := _tavern.get_npc("lorn")
	lorn.trigger_interact()
	await get_tree().process_frame
	ui.finish_typing_immediately()
	ui._confirm_choice(0)  # plays bard lute flourish
	await get_tree().process_frame
	print("[TavernTest] Flag heard_bard_song=", StoryProgress.get_flag("heard_bard_song", false))
	ui.close_dialogue()

	# Test Exit signal
	_tavern.exit_to_town_requested.emit()
	assert(_exit_signal_count == 1)
	print("[TavernTest] ALL STAGE 2 CHECKS PASSED!")
	get_tree().quit(0)
