extends Node3D
class_name BossBattleController
## Main entry controller for Stage 5 Original HD-2D Turn-Based Boss Battle.
## Scene path: res://modules/battle/BossBattleScene.tscn
##
## Public Integration Signals:
##   battle_completed(victory: bool, rewards: Dictionary)
##   return_to_town_requested()
##   retry_requested()

signal battle_completed(victory: bool, rewards: Dictionary)
signal return_to_town_requested
signal retry_requested

# Internal milestone signals used by automated demo/verification runner
signal player_turn_ready(turn_number: int)
signal skill_impact_peak(skill_id: String, damage: int)
signal boss_break_triggered(turn_number: int)
signal victory_settlement_shown(rewards: Dictionary)

const HERO_SHEET := "res://modules/battle/assets/sprites/hero_sheet.png"
const BOSS_SHEET := "res://modules/battle/assets/sprites/boss_thorn_warden_sheet.png"

var stage: BattleStage3D
var audio: BattleAudioManager
var hud: BattleHUD
var engine: BattleEngine
var hero_actor: BattleActor3D
var boss_actor: BattleActor3D

var _custom_hero_stats: Dictionary = {}
var _completion_emitted: bool = false


func _ready() -> void:
	engine = BattleEngine.new()

	audio = BattleAudioManager.new()
	audio.name = "BattleAudioManager"
	add_child(audio)

	stage = BattleStage3D.new()
	stage.name = "BattleStage3D"
	add_child(stage)

	_spawn_combatants()

	hud = BattleHUD.new()
	hud.name = "BattleHUD"
	add_child(hud)
	_connect_hud_signals()

	start_battle(_custom_hero_stats)


func _spawn_combatants() -> void:
	hero_actor = BattleActor3D.new()
	hero_actor.name = "HeroActor"
	add_child(hero_actor)
	hero_actor.setup(
		HERO_SHEET,
		6,
		6,
		0.042,
		{
			"idle": {"row": 0, "frames": 6, "fps": 7.0, "loop": true},
			"attack": {"row": 1, "frames": 6, "fps": 12.0, "loop": false},
			"cast": {"row": 2, "frames": 6, "fps": 10.0, "loop": true},
			"defend": {"row": 3, "frames": 4, "fps": 6.0, "loop": true},
			"hurt": {"row": 4, "frames": 4, "fps": 10.0, "loop": false},
			"victory": {"row": 5, "frames": 6, "fps": 8.0, "loop": true},
		},
		Vector3(-2.85, 0.02, 0.45),
		false
	)

	boss_actor = BattleActor3D.new()
	boss_actor.name = "BossActor"
	add_child(boss_actor)
	boss_actor.setup(
		BOSS_SHEET,
		8,
		6,
		0.040,
		{
			"idle": {"row": 0, "frames": 6, "fps": 6.5, "loop": true},
			"charge": {"row": 1, "frames": 6, "fps": 9.0, "loop": true},
			"attack": {"row": 2, "frames": 6, "fps": 10.0, "loop": false},
			"hurt": {"row": 3, "frames": 4, "fps": 10.0, "loop": false},
			"break": {"row": 4, "frames": 4, "fps": 6.0, "loop": true},
			"defeat": {"row": 5, "frames": 8, "fps": 7.0, "loop": false},
		},
		Vector3(2.45, 0.02, -0.35),
		true
	)


func _connect_hud_signals() -> void:
	hud.command_attack_selected.connect(func(): execute_player_action("attack"))
	hud.command_skill_selected.connect(func(sid: String): execute_player_action("skill", sid))
	hud.command_defend_selected.connect(func(): execute_player_action("defend"))
	hud.command_restart_requested.connect(func():
		audio.play_sfx("sfx_ui_confirm")
		retry_requested.emit()
		start_battle(_custom_hero_stats)
	)
	hud.victory_retry_pressed.connect(func():
		audio.play_sfx("sfx_ui_confirm")
		retry_requested.emit()
		start_battle(_custom_hero_stats)
	)
	hud.victory_return_town_pressed.connect(func():
		audio.play_sfx("sfx_ui_confirm")
		if not _completion_emitted:
			_completion_emitted = true
			var won := engine.phase == BattleEngine.Phase.VICTORY
			var rew := engine.build_victory_rewards() if won else {}
			battle_completed.emit(won, rew)
		return_to_town_requested.emit()
	)


## Public entry point to configure optional Hero stats & begin/restart the Boss battle.
func start_battle(hero_stats: Dictionary = {}) -> void:
	_custom_hero_stats = hero_stats
	_completion_emitted = false
	engine.reset(hero_stats)

	hud.hide_settlement_modals()
	hud.set_input_enabled(false, engine)
	hud.set_banner("古林月影祭坛——「幽林古灵·荆棘守卫」苏醒了！准备迎战！")

	hero_actor.position = hero_actor.base_position
	hero_actor.play_animation("idle", true)
	hero_actor.set_barrier_visual(false)
	hero_actor.set_base_tint(Color.WHITE)

	boss_actor.position = boss_actor.base_position
	boss_actor.visible = true
	boss_actor.play_animation("idle", true)
	boss_actor.set_charge_visual(false)
	boss_actor.set_break_light(false)
	boss_actor.set_base_tint(Color.WHITE)

	stage.reset_camera()
	audio.play_bgm("bgm_boss_battle", -8.0)

	_begin_intro_sequence()


func _begin_intro_sequence() -> void:
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return
	engine.phase = BattleEngine.Phase.PLAYER_INPUT
	hud.sync_from_engine(engine)
	hud.set_input_enabled(true, engine)
	player_turn_ready.emit(engine.turn_number)


## Public method to trigger a player turn action (used by HUD buttons & automated verification).
func execute_player_action(action_type: String, skill_id: String = "") -> void:
	if engine.phase != BattleEngine.Phase.PLAYER_INPUT:
		return
	engine.phase = BattleEngine.Phase.ANIMATING
	hud.set_input_enabled(false, engine)
	audio.play_sfx("sfx_ui_confirm")
	_run_turn_coroutine(action_type, skill_id)


func _project_screen(world_pos: Vector3) -> Vector2:
	return stage.camera.unproject_position(world_pos)


func _run_turn_coroutine(action_type: String, skill_id: String) -> void:
	var res: Dictionary = {}
	if action_type == "attack":
		res = await _animate_hero_attack()
	elif action_type == "defend":
		res = await _animate_hero_defend()
	elif action_type == "skill":
		res = await _animate_hero_skill(skill_id)
	else:
		engine.phase = BattleEngine.Phase.PLAYER_INPUT
		hud.set_input_enabled(true, engine)
		return

	if not is_inside_tree():
		return

	hud.sync_from_engine(engine)

	# Check Boss Defeat -> Victory!
	if bool(res.get("boss_defeated", false)) or engine.boss_hp <= 0:
		await _play_victory_sequence()
		return

	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return

	# Boss Turn!
	await _animate_boss_turn()
	if not is_inside_tree():
		return

	hud.sync_from_engine(engine)

	if engine.hero_hp <= 0:
		await _play_defeat_sequence()
		return

	# Return to Player Input for Next Turn
	stage.reset_camera()
	hero_actor.play_animation("idle")
	if engine.boss_broken:
		boss_actor.play_animation("break")
	elif engine.boss_charging:
		boss_actor.play_animation("charge")
	else:
		boss_actor.play_animation("idle")

	engine.phase = BattleEngine.Phase.PLAYER_INPUT
	hud.sync_from_engine(engine)
	hud.set_input_enabled(true, engine)
	player_turn_ready.emit(engine.turn_number)


func _animate_hero_attack() -> Dictionary:
	var res := engine.resolve_player_attack()
	hud.set_banner(res["banner"])

	stage.focus_camera(Vector3(0.4, -0.45, -1.55), Vector3(0.6, 1.75, -0.1))
	var strike_pos := boss_actor.base_position + Vector3(-2.35, 0.0, 0.55)
	var tw := hero_actor.lunge_to(strike_pos, 0.22)
	await tw.finished

	hero_actor.play_animation("attack", true)
	audio.play_sfx("sfx_sword_slash")
	await get_tree().create_timer(0.16).timeout

	# Impact frame!
	var boss_center := boss_actor.get_center_world_pos()
	stage.spawn_slash_vfx(boss_center, Color(0.95, 0.96, 1.0), 1.15)
	stage.add_camera_shake(0.35)
	audio.play_sfx("sfx_boss_hit")
	boss_actor.trigger_hit_flash(Color(3.6, 3.6, 3.6, 1.0), 0.14)
	boss_actor.shake_recoil(0.38, 0.22)
	if not engine.boss_broken:
		boss_actor.play_animation("hurt", true)

	var dmg: int = res["total_damage"]
	var is_crit: bool = res["is_crit"]
	hud.spawn_floating_text(
		_project_screen(boss_center + Vector3(0.0, 0.8, 0.0)),
		("暴击! -%d" % dmg) if is_crit else ("-%d" % dmg),
		Color(1.0, 0.84, 0.24) if is_crit else Color(1.0, 0.97, 0.92),
		38 if is_crit else 32
	)
	if int(res["mp_gain"]) > 0:
		hud.spawn_floating_text(
			_project_screen(hero_actor.get_top_world_pos()),
			"+%d MP" % int(res["mp_gain"]),
			Color(0.45, 0.82, 1.0),
			22,
			46.0
		)
	hud.sync_from_engine(engine)

	await get_tree().create_timer(0.34).timeout
	var ret_tw := hero_actor.return_home(0.24)
	await ret_tw.finished
	hero_actor.play_animation("idle")
	if engine.boss_hp > 0 and not engine.boss_broken:
		boss_actor.play_animation("charge" if engine.boss_charging else "idle")
	return res


func _animate_hero_defend() -> Dictionary:
	var res := engine.resolve_player_defend()
	hud.set_banner(res["banner"])
	stage.focus_camera(Vector3(-0.9, -0.35, -1.3), hero_actor.get_center_world_pos())
	hero_actor.play_animation("defend", true)
	audio.play_sfx("sfx_defend")
	hud.spawn_floating_text(
		_project_screen(hero_actor.get_top_world_pos()),
		"防御姿态  +%d MP" % int(res["mp_gain"]),
		Color(0.55, 0.88, 1.0),
		24,
		52.0
	)
	hud.sync_from_engine(engine)
	await get_tree().create_timer(0.55).timeout
	return res


func _animate_hero_skill(skill_id: String) -> Dictionary:
	var res := engine.resolve_player_skill(skill_id)
	if res.has("error"):
		hud.set_banner(res["error"])
		return res

	hud.set_banner(res["banner"])

	if skill_id == "starlight_heal":
		stage.focus_camera(Vector3(-1.1, -0.35, -1.6), hero_actor.get_center_world_pos())
		hero_actor.play_animation("cast", true)
		audio.play_sfx("sfx_heal")
		stage.spawn_heal_pillar_vfx(hero_actor.global_position)
		await get_tree().create_timer(0.26).timeout
		hud.spawn_floating_text(
			_project_screen(hero_actor.get_top_world_pos()),
			"+%d HP" % int(res["heal"]),
			Color(0.42, 1.0, 0.72),
			36
		)
		hud.sync_from_engine(engine)
		skill_impact_peak.emit(skill_id, int(res["heal"]))
		await get_tree().create_timer(0.62).timeout
		hero_actor.play_animation("idle")
		return res

	if skill_id == "holy_barrier":
		stage.focus_camera(Vector3(-1.1, -0.35, -1.6), hero_actor.get_center_world_pos())
		hero_actor.play_animation("cast", true)
		audio.play_sfx("sfx_barrier")
		stage.spawn_barrier_cast_vfx(hero_actor.global_position)
		hero_actor.set_barrier_visual(true)
		await get_tree().create_timer(0.25).timeout
		hud.spawn_floating_text(
			_project_screen(hero_actor.get_top_world_pos()),
			"圣光壁垒! 2回合减伤",
			Color(1.0, 0.92, 0.48),
			28
		)
		hud.sync_from_engine(engine)
		skill_impact_peak.emit(skill_id, 0)
		await get_tree().create_timer(0.58).timeout
		hero_actor.play_animation("idle")
		return res

	# Offensive skills: Flame Slash & Dawn Combo
	var boss_center := boss_actor.get_center_world_pos()
	stage.focus_camera(Vector3(0.55, -0.55, -2.1), Vector3(0.75, 1.85, -0.15))

	# Brief dramatic cast glow before dash
	hero_actor.play_animation("cast", true)
	await get_tree().create_timer(0.24).timeout

	var strike_pos := boss_actor.base_position + Vector3(-2.35, 0.0, 0.55)
	var tw := hero_actor.lunge_to(strike_pos, 0.20)
	await tw.finished

	var hits: Array = res["hits"]
	if skill_id == "flame_slash":
		hero_actor.play_animation("attack", true)
		audio.play_sfx("sfx_flame_slash")
		await get_tree().create_timer(0.14).timeout
		stage.spawn_flame_slash_vfx(boss_center)
		stage.flash_screen(Color(1.0, 0.58, 0.22), 0.28)
		stage.add_camera_shake(0.65)
		boss_actor.trigger_hit_flash(Color(4.0, 2.2, 1.2, 1.0), 0.18)
		boss_actor.shake_recoil(0.55, 0.28)
		if not engine.boss_broken:
			boss_actor.play_animation("hurt", true)

		var dmg := int(hits[0])
		hud.spawn_floating_text(
			_project_screen(boss_center + Vector3(-0.2, 0.35, 0.0)),
			"炽炎斩! -%d" % dmg,
			Color(1.0, 0.62, 0.18),
			44,
			46.0
		)
		hud.sync_from_engine(engine)
		skill_impact_peak.emit(skill_id, dmg)
		await get_tree().create_timer(0.24).timeout

	elif skill_id == "dawn_combo":
		audio.play_sfx("sfx_dawn_combo")
		for idx in range(hits.size()):
			hero_actor.play_animation("attack", true)
			stage.spawn_dawn_combo_hit_vfx(boss_center, idx)
			stage.add_camera_shake(0.42 if idx < 2 else 0.72)
			boss_actor.trigger_hit_flash(Color(4.0, 3.6, 1.8, 1.0), 0.12)
			boss_actor.shake_recoil(0.35 + idx * 0.1, 0.16)
			if not engine.boss_broken:
				boss_actor.play_animation("hurt", true)
			var h_pos := _project_screen(boss_center + Vector3((idx - 1) * 0.75, 0.5 + idx * 0.4, 0.0))
			hud.spawn_floating_text(
				h_pos,
				"-%d" % int(hits[idx]),
				Color(1.0, 0.92, 0.36) if idx < 2 else Color(1.0, 0.98, 0.65),
				34 if idx < 2 else 44
			)
			if idx == 1:
				skill_impact_peak.emit(skill_id, int(res["total_damage"]))
			await get_tree().create_timer(0.18).timeout
		hud.sync_from_engine(engine)

	# Trigger Shield Break spectacle if broken!
	if bool(res.get("triggered_break", false)):
		audio.play_sfx("sfx_shield_break")
		stage.spawn_break_shatter_vfx(boss_center)
		boss_actor.set_charge_visual(false)
		boss_actor.set_break_light(true)
		boss_actor.play_animation("break", true)
		hud.spawn_floating_text(
			_project_screen(boss_center + Vector3(-0.2, 0.7, 0.0)),
			"BREAK!! 破防眩晕！",
			Color(1.0, 0.88, 0.24),
			44,
			52.0
		)
		hud.sync_from_engine(engine)
		await get_tree().create_timer(0.45).timeout
		boss_break_triggered.emit(engine.turn_number)

	await get_tree().create_timer(0.28).timeout
	var ret_tw := hero_actor.return_home(0.22)
	await ret_tw.finished
	hero_actor.play_animation("idle")
	if engine.boss_hp > 0:
		if engine.boss_broken:
			boss_actor.play_animation("break")
		elif engine.boss_charging:
			boss_actor.play_animation("charge")
		else:
			boss_actor.play_animation("idle")
	return res


func _animate_boss_turn() -> void:
	var res := engine.resolve_boss_turn()
	hud.set_banner(res["banner"])
	var act: String = res["action"]

	if act == "stunned_recover":
		stage.focus_camera(Vector3(1.1, -0.3, -1.4), boss_actor.get_center_world_pos())
		hud.spawn_floating_text(
			_project_screen(boss_actor.get_top_world_pos()),
			"眩晕中… 护盾再生!",
			Color(0.70, 0.92, 1.0),
			28
		)
		await get_tree().create_timer(0.75).timeout
		boss_actor.set_break_light(false)
		boss_actor.play_animation("idle", true)
		hud.sync_from_engine(engine)
		await get_tree().create_timer(0.35).timeout
		return

	if act == "charge":
		stage.focus_camera(Vector3(1.3, -0.45, -1.9), boss_actor.get_center_world_pos())
		boss_actor.play_animation("charge", true)
		boss_actor.set_charge_visual(true)
		audio.play_sfx("sfx_boss_charge")
		stage.add_camera_shake(0.32)
		hud.spawn_floating_text(
			_project_screen(boss_actor.get_top_world_pos()),
			"蓄力中!! 幽冥孢子风暴",
			Color(1.0, 0.36, 0.42),
			32
		)
		hud.sync_from_engine(engine)
		await get_tree().create_timer(0.88).timeout
		hero_actor.set_barrier_visual(engine.hero_barrier_turns > 0)
		return

	# Attack or Ultimate
	var is_ult := act == "ultimate"
	stage.focus_camera(Vector3(-0.35, -0.45, -1.75), Vector3(-0.5, 1.65, 0.1))
	boss_actor.set_charge_visual(false)
	var lunge_target := boss_actor.base_position + Vector3(-1.35, 0.0, 0.25)
	var ltw := boss_actor.lunge_to(lunge_target, 0.22)
	await ltw.finished

	boss_actor.play_animation("attack", true)
	audio.play_sfx("sfx_boss_ultimate" if is_ult else "sfx_boss_attack")
	await get_tree().create_timer(0.20).timeout

	var hero_center := hero_actor.get_center_world_pos()
	if is_ult:
		stage.spawn_boss_spore_storm_vfx(hero_actor.global_position)
	else:
		stage.spawn_slash_vfx(hero_center, Color(0.95, 0.32, 0.46), 1.3)
		stage.add_camera_shake(0.48)

	hero_actor.trigger_hit_flash(Color(3.8, 1.6, 1.6, 1.0), 0.16)
	hero_actor.shake_recoil(-0.42, 0.24)
	hero_actor.play_animation("hurt", true)

	var dmg: int = int(res["damage"])
	var mit: bool = bool(res.get("mitigated", false))
	hud.spawn_floating_text(
		_project_screen(hero_center + Vector3(0.0, 0.9, 0.0)),
		("抵挡! -%d" % dmg) if mit else ("-%d" % dmg),
		Color(0.82, 0.88, 1.0) if mit else Color(1.0, 0.32, 0.38),
		34 if is_ult else 30
	)
	hud.sync_from_engine(engine)

	await get_tree().create_timer(0.45).timeout
	var rtw := boss_actor.return_home(0.24)
	await rtw.finished
	boss_actor.play_animation("idle")
	hero_actor.set_barrier_visual(engine.hero_barrier_turns > 0)


func _play_victory_sequence() -> void:
	engine.phase = BattleEngine.Phase.VICTORY
	engine.boss_charging = false
	engine.boss_broken = false
	hud.set_input_enabled(false, engine)
	hud.set_banner("「幽林古灵·荆棘守卫」化作林间星尘消散——战斗胜利！")

	# Focus Boss crumbling & spirit dissolve
	stage.focus_camera(Vector3(1.1, -0.45, -1.8), boss_actor.get_center_world_pos())
	boss_actor.set_charge_visual(false)
	boss_actor.set_break_light(true)
	boss_actor.play_animation("defeat", true)
	audio.play_sfx("sfx_boss_defeat")
	stage.spawn_boss_defeat_vfx(boss_actor.get_center_world_pos())

	await get_tree().create_timer(1.25).timeout
	if not is_inside_tree():
		return
	boss_actor.visible = false

	# Hero triumphant sword raise + Victory Fanfare BGM!
	audio.play_bgm("bgm_victory", -6.5)
	stage.focus_camera(Vector3(-1.35, -0.45, -1.85), hero_actor.get_center_world_pos() + Vector3(0.5, 0.3, 0.0))
	hero_actor.play_animation("victory", true)

	await get_tree().create_timer(0.65).timeout
	if not is_inside_tree():
		return

	var rewards := engine.build_victory_rewards()
	hud.show_victory_settlement(rewards)
	if not _completion_emitted:
		_completion_emitted = true
		battle_completed.emit(true, rewards)
	victory_settlement_shown.emit(rewards)


func _play_defeat_sequence() -> void:
	engine.phase = BattleEngine.Phase.DEFEAT
	hud.set_input_enabled(false, engine)
	hud.set_banner("旅人倒在了月影祭坛……")
	audio.stop_bgm()
	await get_tree().create_timer(0.75).timeout
	if not is_inside_tree():
		return
	hud.show_defeat_modal()
	if not _completion_emitted:
		_completion_emitted = true
		battle_completed.emit(false, {})
