extends Node
## Pooled Audio Manager with Android screen-off/on suspension & clean stream recovery.

const SFX_POOL_SIZE := 12

var _music_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx: int = 0
var _streams: Dictionary = {}
var _current_music: String = ""
var _suspended: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	add_child(_music_player)
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_pool.append(p)
	_music_player.finished.connect(_on_music_finished)
	apply_volumes()

func apply_volumes() -> void:
	var m_vol := float(GameState.get_setting("music_volume", 0.75))
	_music_player.volume_db = linear_to_db(maxf(0.0001, m_vol * 0.75)) if m_vol > 0.01 else -80.0

func set_app_suspended(suspended: bool) -> void:
	_suspended = suspended
	if suspended:
		_music_player.stream_paused = true
		for p in _sfx_pool:
			p.stop()
	else:
		_music_player.stream_paused = false
		# Safely recover if Android audio backend dropped the buffer while screen was off
		if _current_music != "" and _current_music != "music_victory" and not _music_player.playing:
			var st := _get_stream(_current_music)
			if st != null:
				_music_player.stream = st
				apply_volumes()
				_music_player.play()

func _get_stream(name: String) -> AudioStream:
	if _streams.has(name):
		return _streams[name]
	var path := "res://assets/audio/%s.wav" % name
	if ResourceLoader.exists(path):
		var st := load(path) as AudioStream
		_streams[name] = st
		return st
	return null

func play_music(track: String, force_restart: bool = false) -> void:
	if track == _current_music and _music_player.playing and not force_restart:
		return
	var st := _get_stream(track)
	if st == null:
		return
	_current_music = track
	_music_player.stream = st
	_music_player.stream_paused = _suspended
	apply_volumes()
	if not _suspended:
		_music_player.play()

func stop_music() -> void:
	_current_music = ""
	_music_player.stream_paused = false
	_music_player.stop()

func _on_music_finished() -> void:
	if not _suspended and _current_music != "" and _current_music != "music_victory":
		_music_player.play()

func play_sfx(name: String, pitch_jitter: float = 0.06, vol_scale: float = 1.0) -> void:
	if _suspended:
		return
	var s_vol := float(GameState.get_setting("sfx_volume", 0.85))
	if s_vol <= 0.01:
		return
	var st := _get_stream(name)
	if st == null:
		return
	var p := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % SFX_POOL_SIZE
	p.stream = st
	p.volume_db = linear_to_db(maxf(0.0001, s_vol * vol_scale))
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()
