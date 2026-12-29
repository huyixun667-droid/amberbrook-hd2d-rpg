class_name Interactable
extends Area3D
## Reserved interaction interface for Stage 2 & Stage 3 NPCs and inspectable props.

signal interacted(actor: Node3D)

@export var prompt_text: String = "交谈"
@export var interact_id: StringName = &""


func can_interact(_actor: Node3D) -> bool:
	return not GameState.is_transitioning and not GameState.is_dialogue_active


func interact(actor: Node3D) -> void:
	if can_interact(actor):
		interacted.emit(actor)
