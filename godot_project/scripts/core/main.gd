extends Node
## Bootstrap entry point. Launches Amberbrook Town and optionally attaches Stage 1 verifier.

const VERIFIER_SCRIPT := preload("res://scripts/verify/stage1_verifier.gd")


func _ready() -> void:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for arg in args:
		if arg == "--verify-stage1":
			GameState.verify_mode = true
			break

	if GameState.verify_mode:
		var verifier := Node.new()
		verifier.name = "Stage1Verifier"
		verifier.set_script(VERIFIER_SCRIPT)
		get_tree().root.add_child.call_deferred(verifier)

	SceneRouter.transition_to.call_deferred(&"town", &"town_entrance", &"right", 0.0)
