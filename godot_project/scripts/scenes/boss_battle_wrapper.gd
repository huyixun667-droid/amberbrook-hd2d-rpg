extends Node3D
## Integrated Stage 5 Boss Battle Wrapper.
## Mounts Stage 5's BossBattleScene, records victory rewards & honor state in GameState + StoryProgress,
## and routes "返回小镇" cleanly back to Amberbrook Town.

const BOSS_BATTLE_SCENE := preload("res://modules/battle/BossBattleScene.tscn")

var battle: BossBattleController


func _ready() -> void:
	battle = BOSS_BATTLE_SCENE.instantiate() as BossBattleController
	battle.name = "Stage5BossBattle"
	add_child(battle)

	battle.battle_completed.connect(_on_battle_completed)
	battle.return_to_town_requested.connect(_on_return_to_town)
	battle.retry_requested.connect(_on_retry_requested)

	GameState.current_scene_id = &"battle"


func _on_battle_completed(victory: bool, rewards: Dictionary) -> void:
	if victory:
		GameState.mark_boss_defeated(rewards)


func _on_return_to_town() -> void:
	if GameState.is_transitioning:
		return
	SceneRouter.transition_to(&"town", &"forest_return", &"down", 0.40)


func _on_retry_requested() -> void:
	pass
