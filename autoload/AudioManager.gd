extends Node

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
const MAX_SFX_PLAYERS := 8

var bgm_volume_db: float = -6.0
var sfx_volume_db: float = 0.0
var muted: bool = false

func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	add_child(_bgm_player)

	for i in range(MAX_SFX_PLAYERS):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

func play_bgm(stream: AudioStream, loop: bool = true) -> void:
	if stream == null:
		return
	if _bgm_player.stream == stream and _bgm_player.playing:
		return
	_bgm_player.stream = stream
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = loop
	_bgm_player.volume_db = -80.0 if muted else bgm_volume_db
	_bgm_player.play()

func stop_bgm() -> void:
	_bgm_player.stop()

func play_sfx(stream: AudioStream, pitch_jitter: float = 0.05) -> void:
	if stream == null or muted:
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = stream
			p.volume_db = sfx_volume_db
			p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
			p.play()
			return

func set_muted(value: bool) -> void:
	muted = value
	_bgm_player.volume_db = -80.0 if muted else bgm_volume_db
