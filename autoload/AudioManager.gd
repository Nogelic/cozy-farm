extends Node

signal audio_settings_changed()

const MAX_SFX_PLAYERS := 8
const TONE_MIX_RATE := 22050
const BUS_BGM := "BGM"
const BUS_SFX := "SFX"

const BGM_PATHS := {
	"day": "res://assets/audio/bgm_day.ogg",
	"night": "res://assets/audio/bgm_night.ogg",
	"rain": "res://assets/audio/bgm_rain.ogg",
	"mine": "res://assets/audio/bgm_mine.ogg"
}

const SFX_PATHS := {
	"till": "res://assets/audio/sfx_hoe_thud.wav",
	"water": "res://assets/audio/sfx_water_splash.wav",
	"water_refill": "res://assets/audio/sfx_water_refill.wav",
	"plant": "res://assets/audio/sfx_seed_plant.wav",
	"harvest": "res://assets/audio/sfx_harvest_pop.wav",
	"footstep": "res://assets/audio/sfx_footstep_grass.wav",
	"coin": "res://assets/audio/sfx_coin_chime.wav",
	"ui_click": "res://assets/audio/sfx_ui_click.wav",
	"morning": "res://assets/audio/sfx_morning_rooster.wav",
	"animal_happy": "res://assets/audio/sfx_animal_happy.wav",
	"gift_love": "res://assets/audio/sfx_gift_love.wav",
	"deco_place": "res://assets/audio/sfx_deco_place.wav",
	"festival_fanfare": "res://assets/audio/sfx_festival_fanfare.wav",
	"cook_done": "res://assets/audio/sfx_cook_done.wav",
	"eat_food": "res://assets/audio/sfx_eat_food.wav",
	"mine_hit": "res://assets/audio/sfx_mine_hit.wav",
	"gem_found": "res://assets/audio/sfx_gem_found.wav"
}

var _bgm_player: AudioStreamPlayer
var _bgm_fade_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_last_seq: Array[int] = []
var _sfx_play_seq: int = 0
var _tone_cache: Dictionary = {}
var _stream_cache: Dictionary = {}

var bgm_volume: float = 0.70
var sfx_volume: float = 0.85
var bgm_volume_db: float = -3.0
var sfx_volume_db: float = -1.4
var muted: bool = false
var bgm_muted: bool = false
var sfx_muted: bool = false
var screen_juice_enabled: bool = true
var haptics_enabled: bool:
	get:
		return screen_juice_enabled
	set(value):
		screen_juice_enabled = value
var max_fps: int = 60

var _current_bgm_key: String = ""
var _crossfade_tween: Tween
var _lifecycle_paused: bool = false
var _in_mine: bool = false

func _ready() -> void:
	_ensure_audio_buses()
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = BUS_BGM
	add_child(_bgm_player)

	_bgm_fade_player = AudioStreamPlayer.new()
	_bgm_fade_player.bus = BUS_BGM
	add_child(_bgm_fade_player)

	for i in range(MAX_SFX_PLAYERS):
		var p := AudioStreamPlayer.new()
		p.bus = BUS_SFX
		add_child(p)
		_sfx_players.append(p)
		_sfx_last_seq.append(0)

	load_audio_settings()
	Engine.max_fps = max_fps
	_apply_bus_volumes()

	if EventBus.has_signal("day_started"):
		EventBus.day_started.connect(_on_day_started)
	if EventBus.has_signal("minute_changed"):
		EventBus.minute_changed.connect(_on_minute_changed)

	call_deferred("update_bgm_for_context")

func _ensure_audio_buses() -> void:
	for bus_name in [BUS_BGM, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	var sfx_idx: int = AudioServer.get_bus_index(BUS_SFX)
	if sfx_idx >= 0:
		var has_limiter: bool = false
		for ei in range(AudioServer.get_bus_effect_count(sfx_idx)):
			if AudioServer.get_bus_effect(sfx_idx, ei) is AudioEffectLimiter:
				has_limiter = true
				break
		if not has_limiter:
			var limiter := AudioEffectLimiter.new()
			limiter.ceiling_db = -1.0
			limiter.threshold_db = -3.0
			AudioServer.add_bus_effect(sfx_idx, limiter)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_cleanup_audio_resources()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		on_app_paused()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		on_app_resumed()

func on_app_paused() -> void:
	if _lifecycle_paused:
		return
	_lifecycle_paused = true
	if _bgm_player:
		_bgm_player.stream_paused = true
	if _bgm_fade_player:
		_bgm_fade_player.stream_paused = true
	for p in _sfx_players:
		if p.playing:
			p.stop()
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, true)

func on_app_resumed() -> void:
	if not _lifecycle_paused:
		return
	_lifecycle_paused = false
	_apply_bus_volumes()
	if _bgm_player and _bgm_player.stream != null:
		_bgm_player.stream_paused = false
	if _bgm_fade_player and _bgm_fade_player.stream != null and _bgm_fade_player.playing:
		_bgm_fade_player.stream_paused = false

func _apply_bus_volumes() -> void:
	bgm_volume_db = linear_to_db(maxf(0.001, bgm_volume))
	sfx_volume_db = linear_to_db(maxf(0.001, sfx_volume))
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted or _lifecycle_paused)
	var bgm_idx: int = AudioServer.get_bus_index(BUS_BGM)
	if bgm_idx >= 0:
		AudioServer.set_bus_volume_db(bgm_idx, bgm_volume_db)
		AudioServer.set_bus_mute(bgm_idx, muted or bgm_muted or bgm_volume <= 0.001)
	var sfx_idx: int = AudioServer.get_bus_index(BUS_SFX)
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, sfx_volume_db)
		AudioServer.set_bus_mute(sfx_idx, muted or sfx_muted or sfx_volume <= 0.001)

func _on_day_started(_year: int, _season: String, _day: int, _weather: String = "") -> void:
	play_sfx_named("morning")
	update_bgm_for_context()

func _on_minute_changed(_year: int, _season: String, _day: int, _minute: int) -> void:
	update_bgm_for_context()

func set_mine_context(active: bool) -> void:
	_in_mine = active
	update_bgm_for_context()

func update_bgm_for_context() -> void:
	var weather: String = str(TimeManager.weather_today).to_lower()
	var target_key: String = "day"
	if _in_mine:
		target_key = "mine"
	elif weather == "rain" or weather == "storm":
		target_key = "rain"
	elif TimeManager.minute_of_day >= 1080:
		target_key = "night"
	if target_key == _current_bgm_key and _bgm_player != null and _bgm_player.playing:
		return
	var stream: AudioStream = _load_cached_stream(str(BGM_PATHS.get(target_key, "")))
	if stream != null:
		_current_bgm_key = target_key
		play_bgm(stream, true)

func _load_cached_stream(path: String) -> AudioStream:
	if path == "":
		return null
	if _stream_cache.has(path):
		return _stream_cache[path] as AudioStream
	if not ResourceLoader.exists(path):
		return null
	var st: AudioStream = load(path) as AudioStream
	if st != null:
		_stream_cache[path] = st
	return st

func _configure_loop(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = loop
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if loop:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			var bytes_per_sample: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
			var ch: int = 2 if wav.stereo else 1
			wav.loop_begin = 0
			wav.loop_end = maxi(0, int(wav.data.size() / maxi(1, bytes_per_sample * ch)))
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED

func play_bgm(stream: AudioStream, loop: bool = true) -> void:
	if stream == null or _bgm_player == null:
		return
	if _bgm_player.stream == stream and _bgm_player.playing:
		return
	_configure_loop(stream, loop)
	if _crossfade_tween and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
	if DisplayServer.get_name() == "headless":
		return
	if _bgm_player.playing and is_inside_tree():
		_bgm_fade_player.stream = _bgm_player.stream
		_bgm_fade_player.volume_db = _bgm_player.volume_db
		_bgm_fade_player.play(_bgm_player.get_playback_position())
		_bgm_player.stream = stream
		_bgm_player.volume_db = -36.0
		_bgm_player.play()
		_crossfade_tween = create_tween()
		_crossfade_tween.set_parallel(true)
		_crossfade_tween.tween_property(_bgm_player, "volume_db", 0.0, 0.85)
		_crossfade_tween.tween_property(_bgm_fade_player, "volume_db", -40.0, 0.85)
		_crossfade_tween.chain().tween_callback(func():
			if _bgm_fade_player:
				_bgm_fade_player.stop()
		)
	else:
		_bgm_player.stream = stream
		_bgm_player.volume_db = 0.0
		_bgm_player.play()
	if _lifecycle_paused:
		_bgm_player.stream_paused = true

func should_fade_in_bgm() -> bool:
	return not muted and not bgm_muted and bgm_volume > 0.0

func fade_in_bgm(duration: float = 0.8) -> void:
	if not should_fade_in_bgm():
		return
	if DisplayServer.get_name() == "headless":
		return
	if _bgm_player == null or not _bgm_player.playing or not is_inside_tree():
		return
	if _crossfade_tween and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
	_bgm_player.volume_db = -36.0
	_crossfade_tween = create_tween()
	_crossfade_tween.tween_property(_bgm_player, "volume_db", 0.0, maxf(0.05, duration))

func cancel_bgm_fade() -> void:
	if _crossfade_tween and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
	_crossfade_tween = null
	if _bgm_player != null:
		_bgm_player.volume_db = 0.0
	if _bgm_fade_player != null and _bgm_fade_player.playing:
		_bgm_fade_player.stop()

func stop_bgm() -> void:
	_current_bgm_key = ""
	if _bgm_player:
		_bgm_player.stop()
	if _bgm_fade_player:
		_bgm_fade_player.stop()

func select_sfx_player_index(force_all_busy: bool = false) -> int:
	if _sfx_players.is_empty():
		return -1
	while _sfx_last_seq.size() < _sfx_players.size():
		_sfx_last_seq.append(0)
	var chosen: int = -1
	if not force_all_busy:
		for i in range(_sfx_players.size()):
			if not _sfx_players[i].playing:
				chosen = i
				break
	if chosen == -1:
		# All voices busy: steal the oldest voice (minimum sequence number)
		chosen = 0
		var oldest_seq: int = _sfx_last_seq[0]
		for i in range(1, _sfx_players.size()):
			if _sfx_last_seq[i] < oldest_seq:
				oldest_seq = _sfx_last_seq[i]
				chosen = i
	_sfx_play_seq += 1
	_sfx_last_seq[chosen] = _sfx_play_seq
	return chosen

func play_sfx(stream: AudioStream, pitch_jitter: float = 0.05) -> void:
	if stream == null or muted or sfx_muted or _lifecycle_paused:
		return
	if DisplayServer.get_name() == "headless":
		return
	var idx: int = select_sfx_player_index(false)
	if idx < 0 or idx >= _sfx_players.size():
		return
	var p: AudioStreamPlayer = _sfx_players[idx]
	if p.playing:
		p.stop()
	p.stream = stream
	p.volume_db = 0.0
	p.pitch_scale = compute_pitched_scale(pitch_jitter)
	p.play()

func set_muted(value: bool) -> void:
	muted = value
	_apply_bus_volumes()
	audio_settings_changed.emit()

func toggle_mute_and_save() -> bool:
	set_muted(not muted)
	save_audio_settings()
	if not muted:
		play_sfx_named("ui_click")
	return muted

func set_screen_juice_enabled(value: bool) -> void:
	screen_juice_enabled = value
	audio_settings_changed.emit()

func toggle_screen_juice_and_save() -> bool:
	set_screen_juice_enabled(not screen_juice_enabled)
	save_audio_settings()
	play_sfx_named("ui_click")
	return screen_juice_enabled

func set_haptics_enabled(value: bool) -> void:
	set_screen_juice_enabled(value)

func toggle_haptics_and_save() -> bool:
	return toggle_screen_juice_and_save()

func play_haptic(_duration_ms: int = 18) -> void:
	# Intentionally no-op: 0 Android permissions (no VIBRATE permission)
	return

func set_bgm_muted(value: bool) -> void:
	bgm_muted = value
	_apply_bus_volumes()
	audio_settings_changed.emit()

func set_sfx_muted(value: bool) -> void:
	sfx_muted = value
	_apply_bus_volumes()
	audio_settings_changed.emit()

func set_bgm_volume(val: float) -> void:
	bgm_volume = clampf(val, 0.0, 1.0)
	_apply_bus_volumes()
	audio_settings_changed.emit()

func set_sfx_volume(val: float) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	_apply_bus_volumes()
	audio_settings_changed.emit()

static func sanitize_max_fps(fps: int) -> int:
	if fps in [0, 30, 60]:
		return fps
	return 60

static func get_max_fps_label(fps: int) -> String:
	match sanitize_max_fps(fps):
		30:
			return "FPS: 30 (Hemat Baterai)"
		0:
			return "FPS: Native (Maks)"
		_:
			return "FPS: 60 (Seimbang)"

func set_max_fps(fps: int, save_now: bool = true) -> int:
	max_fps = sanitize_max_fps(fps)
	Engine.max_fps = max_fps
	if save_now:
		save_audio_settings()
	audio_settings_changed.emit()
	return max_fps

func cycle_max_fps() -> int:
	var next_fps: int = 30 if max_fps == 60 else (0 if max_fps == 30 else 60)
	return set_max_fps(next_fps, true)

func save_audio_settings() -> void:
	SaveManager.save_settings({
		"bgm_volume": bgm_volume,
		"sfx_volume": sfx_volume,
		"bgm_muted": bgm_muted,
		"sfx_muted": sfx_muted,
		"muted": muted,
		"screen_juice_enabled": screen_juice_enabled,
		"smart_auto_tool": InventoryManager.smart_auto_tool,
		"max_fps": max_fps
	})

func load_audio_settings() -> void:
	var cfg: Dictionary = SaveManager.load_settings()
	if cfg.is_empty():
		return
	bgm_volume = clampf(float(cfg.get("bgm_volume", 0.70)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get("sfx_volume", 0.85)), 0.0, 1.0)
	bgm_muted = bool(cfg.get("bgm_muted", false))
	sfx_muted = bool(cfg.get("sfx_muted", false))
	muted = bool(cfg.get("muted", false))
	if cfg.has("screen_juice_enabled"):
		screen_juice_enabled = bool(cfg.get("screen_juice_enabled", true))
	elif cfg.has("haptics_enabled"):
		screen_juice_enabled = bool(cfg.get("haptics_enabled", true))
	else:
		screen_juice_enabled = true
	if cfg.has("smart_auto_tool"):
		InventoryManager.smart_auto_tool = bool(cfg.get("smart_auto_tool", true))
	var raw_fps: Variant = cfg.get("max_fps", 60)
	if typeof(raw_fps) == TYPE_INT or typeof(raw_fps) == TYPE_FLOAT:
		max_fps = sanitize_max_fps(int(raw_fps))
	else:
		max_fps = 60
	Engine.max_fps = max_fps
	_apply_bus_volumes()
	audio_settings_changed.emit()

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
	if muted or sfx_muted or _lifecycle_paused:
		return
	var wav := _get_or_bake_tone(freq, duration, volume)
	play_sfx(wav, pitch_jitter)

func get_pitch_jitter_for_event(event_name: String) -> float:
	if event_name == "footstep":
		return 0.08
	if event_name in ["harvest", "till", "mine_hit", "coin", "gem_found"]:
		return 0.07
	if event_name in ["water", "plant", "animal_happy", "deco_place", "water_refill", "cook_done", "eat_food", "gift_love"]:
		return 0.05
	if event_name == "ui_click":
		return 0.03
	if event_name in ["quest_complete", "bonus", "upgrade", "festival_fanfare", "morning"]:
		return 0.02
	return 0.04

func compute_pitched_scale(jitter: float) -> float:
	var safe_j: float = clampf(jitter, 0.0, 0.15)
	if safe_j <= 0.0:
		return 1.0
	return maxf(0.5, randf_range(1.0 - safe_j, 1.0 + safe_j))

func play_sfx_named(event_name: String) -> void:
	var jitter: float = get_pitch_jitter_for_event(event_name)
	if SFX_PATHS.has(event_name):
		var st: AudioStream = _load_cached_stream(str(SFX_PATHS[event_name]))
		if st != null:
			play_sfx(st, jitter)
			return
	match event_name:
		"till":
			play_tone(180.0, 0.06, 0.18, 0.05)
		"water":
			play_tone(480.0, 0.09, 0.15, 0.05)
		"water_refill":
			play_tone(640.0, 0.12, 0.18, 0.04)
		"plant":
			play_tone(560.0, 0.07, 0.16, 0.05)
		"harvest":
			play_tone(740.0, 0.11, 0.22, 0.05)
		"footstep":
			play_tone(140.0, 0.04, 0.06, 0.08)
		"coin":
			play_tone(880.0, 0.09, 0.20, 0.06)
		"quest_complete":
			play_tone(980.0, 0.16, 0.24)
		"bonus":
			play_tone(1046.5, 0.14, 0.22)
		"upgrade":
			play_tone(880.0, 0.15, 0.22)
		"ui_click":
			play_tone(620.0, 0.04, 0.12, jitter)
		"morning":
			play_tone(587.33, 0.14, 0.16)
		_:
			play_tone(440.0, 0.06, 0.15)

func _exit_tree() -> void:
	_cleanup_audio_resources()

func _cleanup_audio_resources() -> void:
	if _crossfade_tween and _crossfade_tween.is_valid():
		_crossfade_tween.kill()
	_crossfade_tween = null
	if is_instance_valid(_bgm_player):
		_bgm_player.stop()
		_bgm_player.stream = null
		if _bgm_player.get_parent() == self:
			remove_child(_bgm_player)
		_bgm_player.free()
	_bgm_player = null
	if is_instance_valid(_bgm_fade_player):
		_bgm_fade_player.stop()
		_bgm_fade_player.stream = null
		if _bgm_fade_player.get_parent() == self:
			remove_child(_bgm_fade_player)
		_bgm_fade_player.free()
	_bgm_fade_player = null
	for p in _sfx_players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
			if p.get_parent() == self:
				remove_child(p)
			p.free()
	_sfx_players.clear()
	_sfx_last_seq.clear()
	_stream_cache.clear()
	_tone_cache.clear()
