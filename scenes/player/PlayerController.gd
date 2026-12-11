extends CharacterBody2D

const CharacterSpriteHelper = preload("res://scenes/main/CharacterSpriteHelper.gd")

@export var move_speed: float = 95.0

var facing_dir: Vector2 = Vector2.DOWN
var joystick_vector: Vector2 = Vector2.ZERO
var _walk_time: float = 0.0
var _footstep_timer: float = 0.0
var _action_anim_timer: float = 0.0
var _tap_target_world: Vector2 = Vector2.ZERO
var _has_tap_target: bool = false
var _tap_stop_distance: float = 4.0
var _tap_face_world: Vector2 = Vector2.INF
var _tap_callback: Callable = Callable()
var _tap_stuck_timer: float = 0.0
var _tap_last_pos: Vector2 = Vector2.ZERO

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	if sprite != null and sprite.sprite_frames == null:
		sprite.sprite_frames = CharacterSpriteHelper.build_character_frames("res://assets/sprites/player_sheet.png", true)
		sprite.play("idle_down")

func _physics_process(delta: float) -> void:
	var dt: float = minf(delta, 0.05)
	if _action_anim_timer > 0.0:
		_action_anim_timer = maxf(0.0, _action_anim_timer - dt)
	if TimeManager.is_paused:
		velocity = Vector2.ZERO
		_walk_time = 0.0
		if sprite:
			sprite.position.y = -8.0
			sprite.scale = Vector2.ONE
			sprite.play("idle_" + CharacterSpriteHelper.dir_suffix(facing_dir))
		return
	var input_dir: Vector2 = joystick_vector
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if input_dir.length() > 0.15:
		cancel_tap_move()
	elif _has_tap_target:
		var to_target: Vector2 = _tap_target_world - global_position
		var dist: float = to_target.length()
		if dist <= _tap_stop_distance:
			_finish_tap_move()
			return
		if global_position.distance_squared_to(_tap_last_pos) < 0.25:
			_tap_stuck_timer += dt
			if _tap_stuck_timer >= 0.45:
				cancel_tap_move()
				velocity = Vector2.ZERO
				_walk_time = 0.0
				if sprite:
					sprite.position.y = -8.0
					sprite.scale = Vector2.ONE
					sprite.play("idle_" + CharacterSpriteHelper.dir_suffix(facing_dir))
				return
		else:
			_tap_last_pos = global_position
			_tap_stuck_timer = 0.0
		input_dir = to_target / dist

	if input_dir.length() > 0.15:
		var speed_mult: float = 1.25 if InventoryManager.get_meta("active_buff", {}).get("type", "") == "speed" else 1.0
		var max_speed: float = move_speed * speed_mult
		var dir_norm: Vector2 = input_dir.normalized()
		if _has_tap_target and dt > 0.0:
			var remaining: float = maxf(0.0, (_tap_target_world - global_position).length() - _tap_stop_distance * 0.5)
			var needed_speed: float = remaining / dt
			velocity = dir_norm * minf(max_speed, maxf(24.0, needed_speed))
		else:
			velocity = dir_norm * max_speed
		facing_dir = dir_norm
		_walk_time += dt * 12.0
		_footstep_timer -= dt
		if _footstep_timer <= 0.0:
			_footstep_timer = 0.32
			AudioManager.play_sfx_named("footstep")
		if sprite:
			sprite.position.y = -8.0 - abs(sin(_walk_time)) * 1.2
			sprite.scale = Vector2(1.0 + sin(_walk_time) * 0.04, 1.0 - sin(_walk_time) * 0.04)
			if _action_anim_timer <= 0.0:
				sprite.play("walk_" + CharacterSpriteHelper.dir_suffix(facing_dir))
	else:
		velocity = Vector2.ZERO
		_walk_time = 0.0
		_footstep_timer = 0.0
		if sprite:
			sprite.position.y = -8.0
			sprite.scale = Vector2.ONE
			if _action_anim_timer <= 0.0:
				sprite.play("idle_" + CharacterSpriteHelper.dir_suffix(facing_dir))

	move_and_slide()
	if _has_tap_target and global_position.distance_to(_tap_target_world) <= _tap_stop_distance:
		_finish_tap_move()

func move_to_world(target_world: Vector2, stop_distance: float = 4.0, face_world: Vector2 = Vector2.INF, on_arrived: Callable = Callable()) -> void:
	_tap_target_world = target_world
	_tap_stop_distance = maxf(2.0, stop_distance)
	_tap_face_world = face_world
	_tap_callback = on_arrived
	_has_tap_target = true
	_tap_stuck_timer = 0.0
	_tap_last_pos = global_position

func cancel_tap_move() -> void:
	_has_tap_target = false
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
	if sprite:
		sprite.position.y = -8.0
		sprite.scale = Vector2.ONE
		sprite.play("idle_" + CharacterSpriteHelper.dir_suffix(facing_dir))
	if cb.is_valid():
		cb.call()

func set_joystick_input(vec: Vector2) -> void:
	if vec.length() > 0.15:
		cancel_tap_move()
	joystick_vector = vec

func play_action_bump() -> void:
	if sprite == null or not is_inside_tree():
		return
	var dir := facing_dir.normalized() if facing_dir.length() > 0.0 else Vector2.DOWN
	_action_anim_timer = 0.22
	var tool_anim := "tool_" + CharacterSpriteHelper.dir_suffix(dir)
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(tool_anim):
		sprite.play(tool_anim)
	var tw := create_tween()
	tw.tween_property(sprite, "position", Vector2(0.0, -8.0) + dir * 3.0, 0.06)
	tw.tween_property(sprite, "position", Vector2(0.0, -8.0), 0.08)

func get_target_grid_pos(tile_size: int = 16) -> Vector2i:
	var target_world: Vector2 = global_position + (facing_dir.normalized() * float(tile_size))
	return Vector2i(floori(target_world.x / tile_size), floori(target_world.y / tile_size))
