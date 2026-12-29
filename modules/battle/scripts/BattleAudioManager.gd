extends Node
class_name BattleAudioManager
## Manages original Boss Battle BGM, Victory Fanfare, and combat/UI SFX.

const AUDIO_DIR := "res://modules/battle/assets/audio/"

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _current_bgm: String = ""
var _sfx_index: int = 0


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -8.0
	_bgm_player.finished.connect(_on_bgm_finished)
	add_child(_bgm_player)

	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.0
		add_child(p)
		_sfx_pool.append(p)

	_preload_all()


func _preload_all() -> void:
	var names: Array[String] = [
		"bgm_boss_battle",
		"bgm_victory",
		"sfx_ui_move",
		"sfx_ui_confirm",
		"sfx_sword_slash",
		"sfx_flame_slash",
		"sfx_dawn_combo",
		"sfx_heal",
		"sfx_barrier",
		"sfx_defend",
		"sfx_boss_hit",
		"sfx_shield_break",
		"sfx_boss_charge",
		"sfx_boss_attack",
		"sfx_boss_ultimate",
		"sfx_boss_defeat",
	]
	for nm: String in names:
		var path: String = AUDIO_DIR + nm + ".wav"
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				_streams[nm] = stream


func play_bgm(track_name: String, volume_db: float = -8.0) -> void:
	if _current_bgm == track_name and _bgm_player.playing:
		return
	_current_bgm = track_name
	if not _streams.has(track_name):
		return
	_bgm_player.stop()
	_bgm_player.stream = _streams[track_name]
	_bgm_player.volume_db = volume_db
	_bgm_player.play()


func stop_bgm() -> void:
	_current_bgm = ""
	if _bgm_player != null:
		_bgm_player.stop()


func play_sfx(sfx_name: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if not _streams.has(sfx_name) or _sfx_pool.is_empty():
		return
	var p := _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_pool.size()
	p.stop()
	p.stream = _streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = pitch_scale
	p.play()


func _exit_tree() -> void:
	stop_bgm()
	for p in _sfx_pool:
		if is_instance_valid(p):
			p.stop()
	_streams.clear()


func _on_bgm_finished() -> void:
	if _current_bgm != "" and _streams.has(_current_bgm):
		_bgm_player.play()
