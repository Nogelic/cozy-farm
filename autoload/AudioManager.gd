extends Node

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _tone_generators: Array[AudioStreamGenerator] = []
const MAX_SFX_PLAYERS := 8

var bgm_volume_db: float = -6.0
var sfx_volume_db: float = 0.0
var muted: bool = false
var _bgm_timer: Timer
var _bgm_step: int = 0
const COZY_NOTES: Array[float] = [261.63, 293.66, 329.63, 392.00, 440.00, 392.00, 329.63, 293.66]

func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Master"
	add_child(_bgm_player)

	for i in range(MAX_SFX_PLAYERS):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = 22050.0
		gen.buffer_length = 0.45
		_tone_generators.append(gen)

	_bgm_timer = Timer.new()
	_bgm_timer.wait_time = 0.85
	_bgm_timer.autostart = true
	_bgm_timer.timeout.connect(_on_bgm_tick)
	add_child(_bgm_timer)

func _on_bgm_tick() -> void:
	if muted:
		return
	var freq: float = COZY_NOTES[_bgm_step % COZY_NOTES.size()]
	_bgm_step += 1
	play_tone(freq, 0.35, 0.045)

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

func play_tone(freq: float = 440.0, duration: float = 0.08, volume: float = 0.2) -> void:
	if muted:
		return
	for idx in range(_sfx_players.size()):
		var p := _sfx_players[idx]
		if not p.playing:
			var gen := _tone_generators[idx]
			p.stream = gen
			p.volume_db = sfx_volume_db
			p.pitch_scale = 1.0
			p.play()
			var playback := p.get_stream_playback() as AudioStreamGeneratorPlayback
			if playback:
				var frames: int = mini(int(gen.mix_rate * duration), int(gen.mix_rate * gen.buffer_length))
				for i in range(frames):
					var t: float = float(i) / gen.mix_rate
					var env: float = 1.0 - (float(i) / float(frames))
					var sample: float = sin(TAU * freq * t) * volume * env
					playback.push_frame(Vector2(sample, sample))
			return

func play_sfx_named(event_name: String) -> void:
	match event_name:
		"till":
			play_tone(180.0, 0.06, 0.18)
		"water":
			play_tone(480.0, 0.09, 0.15)
		"plant":
			play_tone(560.0, 0.07, 0.16)
		"harvest":
			play_tone(740.0, 0.11, 0.22)
		"coin":
			play_tone(880.0, 0.09, 0.20)
		"quest_complete":
			play_tone(980.0, 0.16, 0.24)
		"bonus":
			play_tone(1046.5, 0.14, 0.22)
		"upgrade":
			play_tone(880.0, 0.15, 0.22)
		"ui_click":
			play_tone(620.0, 0.04, 0.12)
		_:
			play_tone(440.0, 0.06, 0.15)
