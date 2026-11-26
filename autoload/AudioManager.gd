extends Node

var _bgm_player: AudioStreamPlayer
var _bgm_tone_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _tone_cache: Dictionary = {}
const MAX_SFX_PLAYERS := 8
const TONE_MIX_RATE := 22050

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

	_bgm_tone_player = AudioStreamPlayer.new()
	_bgm_tone_player.bus = "Master"
	add_child(_bgm_tone_player)

	for i in range(MAX_SFX_PLAYERS):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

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
	_bgm_tone_player.stream = _get_or_bake_tone(freq, 0.35, 0.045)
	_bgm_tone_player.volume_db = bgm_volume_db
	_bgm_tone_player.pitch_scale = 1.0
	_bgm_tone_player.play()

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
	_bgm_tone_player.volume_db = -80.0 if muted else bgm_volume_db

func _get_or_bake_tone(freq: float, duration: float, volume: float) -> AudioStreamWAV:
	var key := "%.2f_%.3f_%.3f" % [freq, duration, volume]
	if _tone_cache.has(key):
		return _tone_cache[key] as AudioStreamWAV
	var frames: int = maxi(1, int(float(TONE_MIX_RATE) * duration))
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t: float = float(i) / float(TONE_MIX_RATE)
		var env: float = 1.0 - (float(i) / float(frames))
		var sample: float = clampf(sin(TAU * freq * t) * volume * env, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = TONE_MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = data
	_tone_cache[key] = wav
	return wav

func play_tone(freq: float = 440.0, duration: float = 0.08, volume: float = 0.2, pitch_jitter: float = 0.0) -> void:
	if muted:
		return
	var wav := _get_or_bake_tone(freq, duration, volume)
	for p in _sfx_players:
		if not p.playing:
			p.stream = wav
			p.volume_db = sfx_volume_db
			p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
			p.play()
			return

func play_sfx_named(event_name: String) -> void:
	match event_name:
		"till":
			play_tone(180.0, 0.06, 0.18, 0.04)
		"water":
			play_tone(480.0, 0.09, 0.15, 0.04)
		"plant":
			play_tone(560.0, 0.07, 0.16, 0.04)
		"harvest":
			play_tone(740.0, 0.11, 0.22, 0.04)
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
