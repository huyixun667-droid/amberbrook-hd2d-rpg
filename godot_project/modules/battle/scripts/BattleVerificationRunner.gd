extends Node
class_name BattleVerificationRunner
## Automated real-GPU playthrough & visual verification runner for Stage 5 Boss Battle.
## Executes a complete scripted tactical fight until Boss defeat, logs every turn,
## verifies signals & invariants, and captures 4 high-res (1280x720) screenshots.

const BATTLE_SCENE_PATH := "res://modules/battle/BossBattleScene.tscn"
const SCREENSHOT_DIR := "res://screenshots/stage5/"

var _battle: BossBattleController
var _captured := {
	"01": false,
	"02": false,
	"03": false,
	"04": false,
}
var _break_count: int = 0
var _battle_completed_received: bool = false
var _received_victory: bool = false
var _received_rewards: Dictionary = {}
var _turn_script: Array[Dictionary] = [
	{"action": "skill", "skill_id": "flame_slash"},     # Turn 1: Flame Slash -> captures 02_skill_cast_vfx.png
	{"action": "skill", "skill_id": "holy_barrier"},    # Turn 2: Holy Barrier (2 turns mitigation)
	{"action": "skill", "skill_id": "dawn_combo"},      # Turn 3: Dawn Combo -> BREAK #1 (cancels Spore Storm!)
	{"action": "skill", "skill_id": "flame_slash"},     # Turn 4: Flame Slash -> pushes Boss into Enrage (<50%)
	{"action": "skill", "skill_id": "starlight_heal"},  # Turn 5: Starlight Heal -> full HP recovery
	{"action": "skill", "skill_id": "dawn_combo"},      # Turn 6: Dawn Combo -> BREAK #2 (low HP!) -> captures 03_boss_break_low_hp.png
	{"action": "attack", "skill_id": ""},               # Turn 7: Normal Attack (+MP)
	{"action": "skill", "skill_id": "dawn_combo"},      # Turn 8: Finishing Dawn Combo -> Victory!
	{"action": "skill", "skill_id": "flame_slash"},     # Fallback if RNG rolls slightly low
	{"action": "attack", "skill_id": ""},
]
var _script_index: int = 0
var _elapsed: float = 0.0
var _finishing: bool = false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCREENSHOT_DIR))
	print("[STAGE5-VERIFY] Starting HD-2D Boss Battle automated verification...")

	var packed := load(BATTLE_SCENE_PATH) as PackedScene
	assert(packed != null, "Failed to load BossBattleScene.tscn")
	_battle = packed.instantiate() as BossBattleController
	add_child(_battle)

	_battle.player_turn_ready.connect(_on_player_turn_ready)
	_battle.skill_impact_peak.connect(_on_skill_impact_peak)
	_battle.boss_break_triggered.connect(_on_boss_break_triggered)
	_battle.victory_settlement_shown.connect(_on_victory_settlement_shown)
	_battle.battle_completed.connect(_on_battle_completed)


func _process(delta: float) -> void:
	if _finishing:
		return
	_elapsed += delta
	if _elapsed > 48.0:
		_finishing = true
		push_error("[STAGE5-VERIFY] TIMEOUT reached before victory!")
		_clean_exit(2)


func _clean_exit(code: int) -> void:
	_finishing = true
	if is_instance_valid(_battle):
		_battle.queue_free()
		_battle = null
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(code)


func _capture_png(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		push_error("[STAGE5-VERIFY] Viewport image is null for " + filename)
		return
	var abs_path := ProjectSettings.globalize_path(SCREENSHOT_DIR + filename)
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("[STAGE5-VERIFY] Failed to save %s (err=%d)" % [abs_path, err])
	else:
		print("[STAGE5-VERIFY] Captured %s (%dx%d)" % [filename, img.get_width(), img.get_height()])


func _on_player_turn_ready(turn_num: int) -> void:
	var eng := _battle.engine
	print("[STAGE5-VERIFY] Turn %d ready | Hero HP=%d/%d MP=%d/%d | Boss HP=%d/%d Shield=%d/%d | Intent=%s" % [
		turn_num,
		eng.hero_hp, eng.hero_max_hp,
		eng.hero_mp, eng.hero_max_mp,
		eng.boss_hp, eng.boss_max_hp,
		eng.boss_shield, eng.boss_max_shield,
		eng.get_intent_label()
	])

	if turn_num == 1 and not _captured["01"]:
		_captured["01"] = true
		await get_tree().create_timer(0.45).timeout
		await _capture_png("01_battle_start_hud.png")

	await get_tree().create_timer(0.28).timeout

	var step: Dictionary
	if _script_index < _turn_script.size():
		step = _turn_script[_script_index]
		_script_index += 1
	else:
		# Fallback finisher
		if eng.can_afford_skill("flame_slash"):
			step = {"action": "skill", "skill_id": "flame_slash"}
		else:
			step = {"action": "attack", "skill_id": ""}

	# Guard against insufficient MP if RNG varied
	if step["action"] == "skill" and not eng.can_afford_skill(step["skill_id"]):
		step = {"action": "attack", "skill_id": ""}

	print("[STAGE5-VERIFY] Executing player action: %s %s" % [step["action"], step["skill_id"]])
	_battle.execute_player_action(step["action"], step["skill_id"])


func _on_skill_impact_peak(skill_id: String, amount: int) -> void:
	print("[STAGE5-VERIFY] Skill peak: %s (amount=%d)" % [skill_id, amount])
	if skill_id == "flame_slash" and not _captured["02"]:
		_captured["02"] = true
		await get_tree().create_timer(0.06).timeout
		await _capture_png("02_skill_cast_vfx.png")


func _on_boss_break_triggered(turn_num: int) -> void:
	_break_count += 1
	var eng := _battle.engine
	print("[STAGE5-VERIFY] Boss BREAK #%d on Turn %d! Boss HP=%d/%d" % [
		_break_count, turn_num, eng.boss_hp, eng.boss_max_hp
	])
	if _break_count == 2 and not _captured["03"]:
		_captured["03"] = true
		await _capture_png("03_boss_break_low_hp.png")


func _on_battle_completed(victory: bool, rewards: Dictionary) -> void:
	_battle_completed_received = true
	_received_victory = victory
	_received_rewards = rewards
	print("[STAGE5-VERIFY] Signal battle_completed(victory=%s, exp=%d, gold=%d, turns=%d)" % [
		str(victory),
		int(rewards.get("exp", 0)),
		int(rewards.get("gold", 0)),
		int(rewards.get("turns", 0)),
	])


func _on_victory_settlement_shown(rewards: Dictionary) -> void:
	print("[STAGE5-VERIFY] Victory settlement displayed! Rewards=%s" % JSON.stringify(rewards))
	if not _captured["04"]:
		_captured["04"] = true
		# Wait for smooth modal fade-in to reach 100% opacity
		await get_tree().create_timer(0.65).timeout
		await _capture_png("04_victory_settlement.png")

	# Final assertions
	var all_ok := true
	for k in _captured.keys():
		if not _captured[k]:
			push_error("[STAGE5-VERIFY] Missing screenshot key: " + k)
			all_ok = false
	if not _battle_completed_received or not _received_victory:
		push_error("[STAGE5-VERIFY] battle_completed(true, rewards) was not received!")
		all_ok = false
	if int(_received_rewards.get("exp", 0)) <= 0 or int(_received_rewards.get("gold", 0)) <= 0:
		push_error("[STAGE5-VERIFY] Invalid victory rewards!")
		all_ok = false

	if all_ok:
		print("[STAGE5-VERIFY] ALL CHECKS PASSED! 4/4 screenshots captured, 0 errors.")
		_clean_exit(0)
	else:
		_clean_exit(1)
