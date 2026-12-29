extends Node
## Original BGM crossfade + pooled SFX manager.

const BGM_PATHS := {
	&"bgm_town": "res://assets/audio/bgm/bgm_amberbrook_town.wav",
	&"bgm_tavern": "res://assets/audio/bgm/bgm_tavern_hearth.wav",
}

const SFX_PATHS := {
	&"sfx_door_push": "res://assets/audio/sfx/sfx_door_push.wav",
	&"sfx_step_stone": "res://assets/audio/sfx/sfx_step_stone.wav",
	&"sfx_step_wood": "res://assets/audio/sfx/sfx_step_wood.wav",
}

const BGM_VOLUME_DB := -10.0
const SFX_POOL_SIZE := 8

var current_bgm: StringName = &""
var _bgm_players: Dictionary = {}
var _sfx_streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _bgm_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: StringName in BGM_PATHS:
		var path: String = BGM_PATHS[id]
		if ResourceLoader.exists(path):
			var stream := ResourceLoader.load(path)
			if stream is AudioStreamWAV:
				var looped := stream.duplicate() as AudioStreamWAV
				looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
				looped.loop_begin = 0
				looped.loop_end = roundi(looped.get_length() * looped.mix_rate)
				var player := AudioStreamPlayer.new()
				player.name = String(id)
				player.stream = looped
				add_child(player)
				_bgm_players[id] = player

	for id: StringName in SFX_PATHS:
		var path: String = SFX_PATHS[id]
		if ResourceLoader.exists(path):
			var stream := ResourceLoader.load(path)
			if stream is AudioStream:
				_sfx_streams[id] = stream

	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "SFXPool_%d" % i
		add_child(p)
		_sfx_pool.append(p)


func play_bgm(id: StringName, fade_sec: float = 0.75) -> void:
	if id == current_bgm:
		return
	if id != &"" and not _bgm_players.has(id):
		return
	current_bgm = id
	if _bgm_tween:
		_bgm_tween.kill()
	_bgm_tween = create_tween().set_parallel()
	for key: StringName in _bgm_players:
		var player: AudioStreamPlayer = _bgm_players[key]
		if key == id:
			if not player.playing:
				player.volume_db = -40.0
				player.play()
			_bgm_tween.tween_property(player, "volume_db", BGM_VOLUME_DB, fade_sec)
		else:
			if player.playing:
				_bgm_tween.tween_property(player, "volume_db", -40.0, fade_sec)
				_bgm_tween.tween_callback(player.stop).set_delay(fade_sec)


func play_sfx(id: StringName, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if not _sfx_streams.has(id):
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = _sfx_streams[id]
			p.volume_db = volume_db
			p.pitch_scale = pitch_scale
			p.play()
			return
	var fallback := _sfx_pool[0]
	fallback.stream = _sfx_streams[id]
	fallback.volume_db = volume_db
	fallback.pitch_scale = pitch_scale
	fallback.play()
