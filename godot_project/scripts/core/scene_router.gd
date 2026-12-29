extends Node
## Manages smooth fade-to-black scene transitions across all 4 playable HD-2D stages:
## Town (Stage 1+3) <-> Tavern (Stage 2) <-> Forest Trail (Stage 4) <-> Boss Battle (Stage 5).

signal transition_started(target_scene: StringName)
signal transition_completed(target_scene: StringName)

const SCENES := {
	&"town": "res://scenes/Town.tscn",
	&"tavern": "res://scenes/TavernInterior.tscn",
	&"forest": "res://scenes/ForestScene.tscn",
	&"battle": "res://scenes/BossBattleWrapper.tscn",
}

const SCENE_BGM := {
	&"town": &"bgm_town",
	&"tavern": &"", # Managed by Stage 2 TavernInterior lute BGM
	&"forest": &"", # Managed by Stage 4 ForestTrailScene mystic BGM
	&"battle": &"", # Managed by Stage 5 BattleAudioManager boss/victory BGM
}

var _layer: CanvasLayer
var _curtain: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.name = "TransitionLayer"
	_layer.layer = 100
	add_child(_layer)

	_curtain = ColorRect.new()
	_curtain.name = "FadeCurtain"
	_curtain.color = Color(0.03, 0.025, 0.035, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_curtain)


func transition_to(scene_id: StringName, spawn_id: StringName = &"default", facing: StringName = &"down", fade_sec: float = 0.34) -> void:
	if GameState.is_transitioning:
		return
	if not SCENES.has(scene_id):
		push_error("SceneRouter: unknown scene_id '%s'" % String(scene_id))
		return

	GameState.is_transitioning = true
	GameState.is_dialogue_active = false
	GameState.next_spawn_id = spawn_id
	GameState.next_facing = facing
	transition_started.emit(scene_id)

	if fade_sec > 0.0:
		var fade_out := create_tween()
		fade_out.tween_property(_curtain, "color:a", 1.0, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await fade_out.finished
	else:
		_curtain.color.a = 1.0

	if SCENE_BGM.has(scene_id):
		AudioManager.play_bgm(SCENE_BGM[scene_id], 0.45)

	var err := get_tree().change_scene_to_file(SCENES[scene_id])
	if err != OK:
		push_error("SceneRouter: failed to load '%s' (err=%d)" % [SCENES[scene_id], err])
		GameState.is_transitioning = false
		_curtain.color.a = 0.0
		return

	GameState.current_scene_id = scene_id

	# Allow 2 frames for the new scene's camera & lighting to settle before revealing
	await get_tree().process_frame
	await get_tree().process_frame

	if fade_sec > 0.0:
		var fade_in := create_tween()
		fade_in.tween_property(_curtain, "color:a", 0.0, fade_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await fade_in.finished
	else:
		_curtain.color.a = 0.0

	GameState.is_transitioning = false
	GameState.scene_changed.emit(scene_id)
	transition_completed.emit(scene_id)
