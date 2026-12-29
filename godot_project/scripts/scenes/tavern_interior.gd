extends Node3D
## Integrated Stage 2 Cozy Tavern Interior ("暖炉旅馆 · 金穗酒馆").
## Hosts Stage 2's full TavernInterior module (3 NPCs, hearth, bar, lute BGM, DialogueUI),
## Stage 1's PlayerController & HD2DCameraRig, and Stage 4's HD2DRenderRig (TAVERN_COZY preset).

const TAVERN_MODULE_SCENE := preload("res://modules/tavern_interior/TavernInterior.tscn")
const RENDER_RIG_SCENE := preload("res://modules/rendering/HD2DRenderRig.tscn")

@onready var player: PlayerController = $Player
@onready var camera_rig: HD2DCameraRig = $CameraRig
@onready var hud: TownHUD = $TownHUD

var tavern: TavernInterior
var render_rig: HD2DRenderRig
var _exit_push_timer: float = 0.0
var _exiting: bool = false


func _ready() -> void:
	# Mount Stage 2's richly furnished tavern interior
	tavern = TAVERN_MODULE_SCENE.instantiate() as TavernInterior
	tavern.name = "Stage2TavernInterior"
	tavern.auto_create_dialogue_ui = true
	tavern.auto_play_bgm = true
	add_child(tavern)

	# Remove duplicate WorldEnvironment from module and unify with HD2DRenderRig (TAVERN_COZY)
	var old_env := tavern.get_node_or_null("TavernEnvironment")
	if old_env != null:
		old_env.queue_free()

	render_rig = RENDER_RIG_SCENE.instantiate() as HD2DRenderRig
	render_rig.name = "HD2DRenderRig"
	render_rig.active_preset = HD2DRenderRig.Preset.TAVERN_COZY
	add_child(render_rig)
	render_rig.apply_preset(HD2DRenderRig.Preset.TAVERN_COZY)

	# Wire NPC dialogue freeze & exit-to-town signal
	tavern.npc_dialogue_started.connect(func(_npc_id: String):
		GameState.is_dialogue_active = true
	)
	tavern.npc_dialogue_ended.connect(func(_npc_id: String):
		GameState.is_dialogue_active = false
	)
	tavern.exit_to_town_requested.connect(_on_exit_to_town)

	# Position Stage 1 unified pixel traveler inside the tavern entrance
	player.global_position = tavern.get_spawn_point()
	player.surface_type = &"wood"
	player.walk_bounds = Rect2(-6.5, -4.4, 13.0, 9.0)
	player.set_facing(&"up")
	player.set_door_cooldown(0.75)

	camera_rig.follow_bounds = Rect2(-2.2, -1.6, 4.4, 3.6)
	camera_rig.snap_to_target()
	if camera_rig.camera != null:
		render_rig.bind_camera(camera_rig.camera)

	hud.set_location("暖炉旅馆 · 金穗酒馆", "琥珀溪镇室内 · 梅拉 / 洛恩 / 巴顿")
	GameState.current_scene_id = &"tavern"


func _physics_process(delta: float) -> void:
	if _exiting or GameState.is_transitioning or GameState.is_dialogue_active:
		_exit_push_timer = 0.0
		return
	if player.door_cooldown > 0.0:
		_exit_push_timer = 0.0
		return

	# Support intuitive walk-south-out-the-door exit in addition to [E] / click on ExitDoor
	var p := player.global_position
	var pushing_south := player.current_input_dir.length() > 0.1 and player.current_input_dir.y >= 0.65
	if absf(p.x) <= 1.20 and p.z >= 3.85 and pushing_south:
		_exit_push_timer += delta
		if _exit_push_timer >= 0.14:
			_on_exit_to_town()
	else:
		_exit_push_timer = 0.0


func _on_exit_to_town() -> void:
	if _exiting or GameState.is_transitioning:
		return
	if player.door_cooldown > 0.0:
		return
	_exiting = true
	player.movement_enabled = false
	player.state = PlayerController.State.TRANSITION
	AudioManager.play_sfx(&"sfx_door_push", -2.5, 0.96)
	SceneRouter.transition_to(&"town", &"tavern_exit", &"down", 0.36)
