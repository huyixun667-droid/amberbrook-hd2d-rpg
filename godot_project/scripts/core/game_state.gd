extends Node
## Global runtime state and extension hooks for future stages (NPCs, dialogue, party, flags).

signal scene_changed(scene_id: StringName)

var current_scene_id: StringName = &""
var next_spawn_id: StringName = &"town_entrance"
var next_facing: StringName = &"right"
var is_transitioning: bool = false
var is_dialogue_active: bool = false
var story_flags: Dictionary = {}
var verify_mode: bool = false


func set_flag(flag_name: StringName, value: Variant = true) -> void:
	story_flags[flag_name] = value


func get_flag(flag_name: StringName, default_value: Variant = false) -> Variant:
	return story_flags.get(flag_name, default_value)
