extends CharacterBody2D

const CharacterSpriteHelper = preload("res://scenes/main/CharacterSpriteHelper.gd")

@export var move_speed: float = 95.0
const ACCEL_RATE: float = 1350.0
const DECEL_RATE: float = 1500.0

const SPRITE_REST_POS := Vector2(0.0, -8.0)

var facing_dir: Vector2 = Vector2.DOWN
var joystick_vector: Vector2 = Vector2.ZERO
var _walk_time: float = 0.0
var _footstep_timer: float = 0.0
var _action_anim_timer: float = 0.0
var _bump_tween: Tween = null
var _last_anim_name: String = ""
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _shake_duration: float = 0.12
var _tap_target_world: Vector2 = Vector2.ZERO
var _tap_waypoints: PackedVector2Array = PackedVector2Array()
var _tap_waypoint_idx: int = 0
var _pathfinder: RefCounted = null
var _has_tap_target: bool = false
var _tap_stop_distance: float = 4.0
var _tap_face_world: Vector2 = Vector2.INF
var _tap_callback: Callable = Callable()
var _tap_stuck_timer: float = 0.0
var _tap_last_pos: Vector2 = Vector2.ZERO

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var camera: Camera2D = get_node_or_null("Camera2D") as Camera2D

func _ready() -> void:
	if sprite != null and sprite.sprite_frames == null:
		sprite.sprite_frames = CharacterSpriteHelper.build_character_frames("res://assets/sprites/player_sheet.png", true)
		sprite.play("idle_down")

func _reset_sprite_idle() -> void:
	if _bump_tween != null and _bump_tween.is_valid():
		_bump_tween.kill()
		_bump_tween = null
	if sprite:
		sprite.position = SPRITE_REST_POS
		sprite.scale = Vector2.ONE
		_play_anim_if_changed("idle_" + CharacterSpriteHelper.dir_suffix(facing_dir))

func _play_anim_if_changed(anim_name: String) -> void:
	if sprite == null or anim_name == _last_anim_name:
		return
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
		_last_anim_name = anim_name
		sprite.play(anim_name)

func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	_update_camera_shake(dt)
	if _action_anim_timer > 0.0:
		_action_anim_timer = maxf(0.0, _action_anim_timer - dt)
	if TimeManager.is_paused:
		velocity = Vector2.ZERO
		_walk_time = 0.0
		_reset_sprite_idle()
		return
	var input_dir: Vector2 = joystick_vector
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if input_dir.length() > 0.15:
		cancel_tap_move()
	elif _has_tap_target:
		var active_target: Vector2 = _tap_waypoints[_tap_waypoint_idx] if _tap_waypoint_idx < _tap_waypoints.size() else _tap_target_world
		var is_final_wp: bool = _tap_waypoint_idx >= _tap_waypoints.size() - 1
		var to_target: Vector2 = active_target - global_position
		var dist: float = to_target.length()
		var wp_stop: float = _tap_stop_distance if is_final_wp else 6.0
		if dist <= wp_stop:
			if not is_final_wp:
				_tap_waypoint_idx += 1
				active_target = _tap_waypoints[_tap_waypoint_idx]
				is_final_wp = _tap_waypoint_idx >= _tap_waypoints.size() - 1
				to_target = active_target - global_position
				dist = to_target.length()
			else:
				_finish_tap_move()
				return
		if dist <= (_tap_stop_distance if is_final_wp else 6.0):
			if is_final_wp:
				_finish_tap_move()
				return
		if global_position.distance_squared_to(_tap_last_pos) < 0.25:
			_tap_stuck_timer += dt
			if _tap_stuck_timer >= 0.45:
				cancel_tap_move()
				velocity = Vector2.ZERO
				_walk_time = 0.0
				_reset_sprite_idle()
				return
		else:
			_tap_last_pos = global_position
			_tap_stuck_timer = 0.0
		if dist > 0.001:
			input_dir = to_target / dist

	if input_dir.length() > 0.15:
		var speed_mult: float = 1.20 if InventoryManager.has_active_buff("speed_boost") else 1.0
		var max_speed: float = move_speed * speed_mult
		var dir_norm: Vector2 = input_dir.normalized()
		var target_vel: Vector2 = dir_norm * max_speed
		var is_final_wp: bool = _tap_waypoint_idx >= _tap_waypoints.size() - 1
		if _has_tap_target and is_final_wp and dt > 0.0:
			var final_wp: Vector2 = _tap_waypoints[_tap_waypoint_idx] if _tap_waypoint_idx < _tap_waypoints.size() else _tap_target_world
			var remaining: float = maxf(0.0, (final_wp - global_position).length() - _tap_stop_distance * 0.5)
			var needed_speed: float = remaining / dt
			target_vel = dir_norm * minf(max_speed, maxf(24.0, needed_speed))
		velocity = velocity.move_toward(target_vel, ACCEL_RATE * dt)
		facing_dir = dir_norm
		_walk_time += dt * 12.0
		_footstep_timer -= dt
		if _footstep_timer <= 0.0:
			_footstep_timer = 0.32
			AudioManager.play_sfx_named("footstep")
		if sprite:
			var bump_active: bool = _bump_tween != null and _bump_tween.is_valid()
			if not bump_active:
				sprite.position.x = SPRITE_REST_POS.x
				sprite.position.y = SPRITE_REST_POS.y - abs(sin(_walk_time)) * 1.2
			sprite.scale = Vector2(1.0 + sin(_walk_time) * 0.04, 1.0 - sin(_walk_time) * 0.04)
			if _action_anim_timer <= 0.0:
				_play_anim_if_changed("walk_" + CharacterSpriteHelper.dir_suffix(facing_dir))
	else:
		velocity = velocity.move_toward(Vector2.ZERO, DECEL_RATE * dt)
		_walk_time = 0.0
		_footstep_timer = 0.0
		if sprite:
			var bump_active_idle: bool = _bump_tween != null and _bump_tween.is_valid()
			if not bump_active_idle:
				sprite.position = SPRITE_REST_POS
			sprite.scale = Vector2.ONE
			if _action_anim_timer <= 0.0:
				_play_anim_if_changed("idle_" + CharacterSpriteHelper.dir_suffix(facing_dir))

	move_and_slide()
	if _has_tap_target and _tap_waypoint_idx >= _tap_waypoints.size() - 1:
		var end_wp: Vector2 = _tap_waypoints[_tap_waypoint_idx] if _tap_waypoint_idx < _tap_waypoints.size() else _tap_target_world
		if global_position.distance_to(end_wp) <= _tap_stop_distance:
			_finish_tap_move()

func set_pathfinder(pf: RefCounted) -> void:
	_pathfinder = pf

func move_to_world(target_world: Vector2, stop_distance: float = 4.0, face_world: Vector2 = Vector2.INF, on_arrived: Callable = Callable()) -> void:
	_tap_target_world = target_world
	_tap_stop_distance = maxf(2.0, stop_distance)
	_tap_face_world = face_world
	_tap_callback = on_arrived
	_tap_waypoint_idx = 0
	var in_mine: bool = is_inside_tree() and get_tree() != null and get_tree().current_scene != null and get_tree().current_scene.has_method("is_in_mine") and get_tree().current_scene.is_in_mine()
	if _pathfinder != null and not in_mine and _pathfinder.has_method("get_world_path"):
		_tap_waypoints = _pathfinder.get_world_path(global_position, target_world)
		if _tap_waypoints.is_empty():
			_tap_waypoints = PackedVector2Array([target_world])
		_tap_target_world = _tap_waypoints[_tap_waypoints.size() - 1]
	else:
		_tap_waypoints = PackedVector2Array([target_world])
	_has_tap_target = true
	_tap_stuck_timer = 0.0
	_tap_last_pos = global_position

func cancel_tap_move() -> void:
	_has_tap_target = false
	_tap_waypoints = PackedVector2Array()
	_tap_waypoint_idx = 0
	_tap_callback = Callable()
	_tap_face_world = Vector2.INF
	_tap_stuck_timer = 0.0

func is_tap_moving() -> bool:
	return _has_tap_target

func _finish_tap_move() -> void:
	var cb: Callable = _tap_callback
	var fw: Vector2 = _tap_face_world
	cancel_tap_move()
	if fw != Vector2.INF and (fw - global_position).length() > 1.0:
		facing_dir = (fw - global_position).normalized()
	velocity = Vector2.ZERO
	_walk_time = 0.0
	_reset_sprite_idle()
	if cb.is_valid():
		cb.call()

func set_joystick_input(vec: Vector2) -> void:
	if vec.length() > 0.15:
		cancel_tap_move()
	joystick_vector = vec

func trigger_camera_shake(intensity: float = 2.0, duration: float = 0.08) -> void:
	if camera == null:
		return
	if is_instance_valid(AudioManager) and not AudioManager.screen_juice_enabled:
		return
	_shake_intensity = maxf(_shake_intensity, clampf(intensity, 0.5, 4.0))
	_shake_duration = maxf(0.04, duration)
	_shake_timer = _shake_duration

func _update_camera_shake(dt: float) -> void:
	if camera == null:
		return
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - dt)
		var ratio: float = _shake_timer / maxf(0.01, _shake_duration)
		var mag: float = _shake_intensity * ratio
		var ox: float = randf_range(-mag, mag)
		var oy: float = randf_range(-mag, mag)
		camera.offset = Vector2(clampf(ox, -4.0, 4.0), clampf(oy, -4.0, 4.0))
		if _shake_timer <= 0.0:
			camera.offset = Vector2.ZERO
			_shake_intensity = 0.0
	elif camera.offset != Vector2.ZERO:
		camera.offset = Vector2.ZERO

func play_action_bump() -> void:
	if sprite == null or not is_inside_tree():
		return
	var dir := facing_dir.normalized() if facing_dir.length() > 0.0 else Vector2.DOWN
	_action_anim_timer = 0.22
	var tool_anim := "tool_" + CharacterSpriteHelper.dir_suffix(dir)
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(tool_anim):
		_last_anim_name = tool_anim
		sprite.play(tool_anim)
	if _bump_tween != null and _bump_tween.is_valid():
		_bump_tween.kill()
	sprite.position = SPRITE_REST_POS
	_bump_tween = create_tween()
	_bump_tween.tween_property(sprite, "position", SPRITE_REST_POS + dir * 3.0, 0.06)
	_bump_tween.tween_property(sprite, "position", SPRITE_REST_POS, 0.08)
	_spawn_tool_arc(dir)

func _spawn_tool_arc(dir: Vector2) -> void:
	if not is_inside_tree():
		return
	var arc := Line2D.new()
	arc.width = 2.0
	arc.default_color = Color(1.0, 0.96, 0.80, 0.85)
	arc.z_index = 6
	var base_angle: float = dir.angle()
	for i in range(5):
		var a: float = base_angle + lerpf(-0.95, 0.95, float(i) / 4.0)
		arc.add_point(Vector2(cos(a), sin(a)) * 11.0 + Vector2(0.0, -4.0))
	add_child(arc)
	var arc_tw := create_tween()
	arc_tw.set_parallel(true)
	arc_tw.tween_property(arc, "scale", Vector2(1.18, 1.18), 0.14)
	arc_tw.tween_property(arc, "modulate:a", 0.0, 0.14)
	arc_tw.chain().tween_callback(arc.queue_free)

func get_target_grid_pos(tile_size: int = 16) -> Vector2i:
	var target_world: Vector2 = global_position + (facing_dir.normalized() * float(tile_size))
	return Vector2i(floori(target_world.x / tile_size), floori(target_world.y / tile_size))
