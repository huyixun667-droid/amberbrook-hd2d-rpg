extends Node
## Bootstrap entry point. Launches Amberbrook Town and optionally attaches automated verifiers.


func _ready() -> void:
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for arg in args:
		if arg == "--verify-stage1":
			GameState.verify_mode = true
		elif arg == "--verify-full":
			GameState.verify_full_mode = true

	if GameState.verify_full_mode and ResourceLoader.exists("res://scripts/verify/full_integrated_verifier.gd"):
		var v := Node.new()
		v.name = "FullIntegratedVerifier"
		v.set_script(load("res://scripts/verify/full_integrated_verifier.gd"))
		get_tree().root.add_child.call_deferred(v)
	elif GameState.verify_mode and ResourceLoader.exists("res://scripts/verify/stage1_verifier.gd"):
		var verifier := Node.new()
		verifier.name = "Stage1Verifier"
		verifier.set_script(load("res://scripts/verify/stage1_verifier.gd"))
		get_tree().root.add_child.call_deferred(verifier)

	SceneRouter.transition_to.call_deferred(&"town", &"town_entrance", &"right", 0.0)
