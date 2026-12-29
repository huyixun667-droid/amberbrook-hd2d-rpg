extends Node
## Global runtime state and story progression bridge across all 6 stages.

signal scene_changed(scene_id: StringName)
signal boss_defeated_changed(defeated: bool)

var current_scene_id: StringName = &""
var next_spawn_id: StringName = &"town_entrance"
var next_facing: StringName = &"right"
var is_transitioning: bool = false
var is_dialogue_active: bool = false
var story_flags: Dictionary = {}
var verify_mode: bool = false
var verify_full_mode: bool = false
var boss_defeated: bool = false
var last_battle_rewards: Dictionary = {}


func set_flag(flag_name: StringName, value: Variant = true) -> void:
	story_flags[flag_name] = value
	StoryProgress.set_flag(String(flag_name), value)


func get_flag(flag_name: StringName, default_value: Variant = false) -> Variant:
	if story_flags.has(flag_name):
		return story_flags[flag_name]
	return StoryProgress.get_flag(String(flag_name), default_value)


func mark_boss_defeated(rewards: Dictionary = {}) -> void:
	boss_defeated = true
	last_battle_rewards = rewards.duplicate(true)
	set_flag(&"boss_defeated", true)
	boss_defeated_changed.emit(true)
