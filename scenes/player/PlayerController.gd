extends CharacterBody2D

@export var move_speed: float = 95.0

var facing_dir: Vector2 = Vector2.DOWN
var joystick_vector: Vector2 = Vector2.ZERO
var _walk_time: float = 0.0

@onready var sprite: Sprite2D = $PlaceholderSprite

func _physics_process(delta: float) -> void:
	if TimeManager.is_paused:
		velocity = Vector2.ZERO
		_walk_time = 0.0
		if sprite:
			sprite.position.y = -4.0
			sprite.scale = Vector2.ONE
		return
	var input_dir: Vector2 = joystick_vector
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if input_dir.length() > 0.15:
		var speed_mult: float = 1.25 if InventoryManager.get_meta("active_buff", {}).get("type", "") == "speed" else 1.0
		velocity = input_dir.normalized() * move_speed * speed_mult
		facing_dir = input_dir.normalized()
		_walk_time += delta * 12.0
		if sprite:
			sprite.position.y = -4.0 - abs(sin(_walk_time)) * 2.5
			sprite.scale = Vector2(1.0 + sin(_walk_time) * 0.06, 1.0 - sin(_walk_time) * 0.06)
			if abs(input_dir.x) > 0.1:
				sprite.flip_h = input_dir.x < 0.0
	else:
		velocity = Vector2.ZERO
		_walk_time = 0.0
		if sprite:
			sprite.position.y = -4.0
			sprite.scale = Vector2.ONE

	move_and_slide()

func set_joystick_input(vec: Vector2) -> void:
	joystick_vector = vec

func play_action_bump() -> void:
	if sprite == null or not is_inside_tree():
		return
	var dir := facing_dir.normalized() if facing_dir.length() > 0.0 else Vector2.DOWN
	var tw := create_tween()
	tw.tween_property(sprite, "position", Vector2(-6.0, -12.0) + dir * 3.0, 0.06)
	tw.tween_property(sprite, "position", Vector2(-6.0, -12.0), 0.06)

func get_target_grid_pos(tile_size: int = 16) -> Vector2i:
	var target_world: Vector2 = global_position + (facing_dir.normalized() * float(tile_size))
	return Vector2i(floori(target_world.x / tile_size), floori(target_world.y / tile_size))
