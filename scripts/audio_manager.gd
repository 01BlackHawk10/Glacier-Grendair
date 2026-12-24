extends Node

var _music_player: AudioStreamPlayer
var _announcer_player: AudioStreamPlayer
var _radio_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _announcer_streams: Dictionary = {}
var _radio_streams: Dictionary = {}
var _sfx_index: int = 0
var muted: bool = false
var _music_ready: bool = false

var _announcer_last_time: float = -10.0
var _announcer_current_prio: int = 0
var _radio_last_time: float = -10.0
var _radio_current_prio: int = 0
var _fever_music: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	_music_player.volume_db = -10.5
	_music_player.autoplay = false
	add_child(_music_player)

	_announcer_player = AudioStreamPlayer.new()
	_announcer_player.bus = "Master"
	_announcer_player.volume_db = 1.5
	_announcer_player.autoplay = false
	add_child(_announcer_player)

	_radio_player = AudioStreamPlayer.new()
	_radio_player.bus = "Master"
	_radio_player.volume_db = 0.8
	_radio_player.autoplay = false
	add_child(_radio_player)

	var music_res: Variant = load("res://assets/audio/music_glacier.ogg")
	if music_res is AudioStreamOggVorbis:
		music_res.loop = true
		_music_player.stream = music_res

	var sfx_map := {
		"throw": "res://assets/audio/sfx_throw.wav",
		"explosion": "res://assets/audio/sfx_explosion.wav",
		"mega_boom": "res://assets/audio/sfx_mega_boom.wav",
		"splash": "res://assets/audio/sfx_splash.wav",
		"combo": "res://assets/audio/sfx_combo.wav",
		"wave_clear": "res://assets/audio/sfx_wave_clear.wav",
		"damage": "res://assets/audio/sfx_damage.wav",
		"click": "res://assets/audio/sfx_ui_click.wav",
		"powerup": "res://assets/audio/sfx_powerup.wav",
		"freeze": "res://assets/audio/sfx_freeze.wav",
		"event": "res://assets/audio/sfx_event.wav",
		"coin": "res://assets/audio/sfx_coin.wav",
		"radio_barnaby": "res://assets/audio/sfx_radio_barnaby.wav",
		"radio_pippin": "res://assets/audio/sfx_radio_pippin.wav",
		"direct_hit": "res://assets/audio/sfx_direct_hit.wav",
		"highscore": "res://assets/audio/sfx_highscore.wav",
	}
	for key: String in sfx_map:
		var stream: Variant = load(sfx_map[key])
		if stream is AudioStream:
			_sfx_streams[key] = stream

	var vo_map := {
		"double_kill": "res://assets/audio/vo_double_kill.ogg",
		"triple_kill": "res://assets/audio/vo_triple_kill.ogg",
		"mega_blast": "res://assets/audio/vo_mega_blast.ogg",
		"unstoppable": "res://assets/audio/vo_unstoppable.ogg",
		"wave_cleared": "res://assets/audio/vo_wave_cleared.ogg",
		"boss_incoming": "res://assets/audio/vo_boss_incoming.ogg",
		"fever_mode": "res://assets/audio/vo_fever_mode.ogg",
		"frozen": "res://assets/audio/vo_frozen.ogg",
		"shatter": "res://assets/audio/vo_shatter.ogg",
		"orbital_strike": "res://assets/audio/vo_orbital_strike.ogg",
		"boss_rage": "res://assets/audio/vo_boss_rage.ogg",
	}
	for key: String in vo_map:
		var vstream: Variant = load(vo_map[key])
		if vstream is AudioStream:
			_announcer_streams[key] = vstream

	var radio_vo_map := {
		"barnaby_combo": "res://assets/audio/vo_barnaby_combo.ogg",
		"barnaby_low_hp": "res://assets/audio/vo_barnaby_low_hp.ogg",
		"barnaby_seal_danger": "res://assets/audio/vo_barnaby_seal_danger.ogg",
		"barnaby_seal_safe": "res://assets/audio/vo_barnaby_seal_safe.ogg",
		"barnaby_crate": "res://assets/audio/vo_barnaby_crate.ogg",
		"pippin_combo": "res://assets/audio/vo_pippin_combo.ogg",
		"pippin_low_hp": "res://assets/audio/vo_pippin_low_hp.ogg",
		"pippin_seal_danger": "res://assets/audio/vo_pippin_seal_danger.ogg",
		"pippin_seal_safe": "res://assets/audio/vo_pippin_seal_safe.ogg",
		"pippin_crate": "res://assets/audio/vo_pippin_crate.ogg",
	}
	for key: String in radio_vo_map:
		var rstream: Variant = load(radio_vo_map[key])
		if rstream is AudioStream:
			_radio_streams[key] = rstream

	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	_deferred_start_music()


func _deferred_start_music() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_music_ready = true
	if not muted and _music_player.stream != null and not _music_player.playing:
		_music_player.play()


func _input(event: InputEvent) -> void:
	if not _music_ready or muted:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey:
		if event.is_pressed() and _music_player.stream != null and not _music_player.playing:
			_music_player.play()


func set_muted(value: bool) -> void:
	muted = value
	if muted:
		_music_player.stop()
		if _announcer_player != null:
			_announcer_player.stop()
		if _radio_player != null:
			_radio_player.stop()
		for p in _sfx_players:
			if p.playing:
				p.stop()
	elif _music_ready and _music_player.stream != null and not _music_player.playing:
		_music_player.play()


func stop_radio() -> void:
	if _radio_player != null and _radio_player.playing:
		_radio_player.stop()
	_radio_current_prio = 0


func toggle_mute() -> bool:
	set_muted(not muted)
	return muted


func set_fever_music(active: bool) -> void:
	if _fever_music == active:
		return
	_fever_music = active
	if _music_player != null:
		_music_player.pitch_scale = 1.09 if active else 1.0
		_music_player.volume_db = -8.5 if active else -10.5


func set_cutscene_music(active: bool) -> void:
	if _music_player == null:
		return
	if active:
		_music_player.pitch_scale = 0.88
		_music_player.volume_db = -15.5
	else:
		_music_player.pitch_scale = 1.09 if _fever_music else 1.0
		_music_player.volume_db = -8.5 if _fever_music else -10.5


func play_sfx(sfx_name: String, volume_db: float = -3.0, pitch_min: float = 0.92, pitch_max: float = 1.08) -> void:
	if muted or not _sfx_streams.has(sfx_name) or _sfx_players.is_empty():
		return
	var p := _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	p.stream = _sfx_streams[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(pitch_min, pitch_max)
	p.play()


func play_radio_chatter(speaker_id: String, vo_key: String = "", priority: int = 1) -> void:
	if muted:
		return
	# Always play the speaker's distinctive custom radio squelch chirp
	if speaker_id == "barnaby":
		play_sfx("radio_barnaby", -4.5, 0.96, 1.04)
	elif speaker_id == "pippin":
		play_sfx("radio_pippin", -4.5, 0.97, 1.06)

	if _radio_player == null or vo_key.is_empty() or not _radio_streams.has(vo_key):
		return
	var now := float(Time.get_ticks_msec()) * 0.001
	if _radio_player.playing:
		if priority < _radio_current_prio and (now - _radio_last_time) < 2.2:
			return
		if priority == _radio_current_prio and (now - _radio_last_time) < 1.1:
			return
	_radio_last_time = now
	_radio_current_prio = priority
	_radio_player.stream = _radio_streams[vo_key]
	_radio_player.pitch_scale = randf_range(0.98, 1.03)
	_radio_player.play()


func play_announcer(vo_key: String, priority: int = 1) -> void:
	if muted or _announcer_player == null or not _announcer_streams.has(vo_key):
		return
	var now := float(Time.get_ticks_msec()) * 0.001
	if _announcer_player.playing:
		# Don't cut off an equal/higher priority line too quickly
		if priority < _announcer_current_prio and (now - _announcer_last_time) < 1.15:
			return
		if priority == _announcer_current_prio and (now - _announcer_last_time) < 0.65:
			return
	_announcer_last_time = now
	_announcer_current_prio = priority
	_announcer_player.stream = _announcer_streams[vo_key]
	_announcer_player.pitch_scale = randf_range(0.98, 1.04)
	_announcer_player.play()
