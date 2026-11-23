extends CharacterBody2D

@export var move_speed: float = 95.0

var facing_dir: Vector2 = Vector2.DOWN
var joystick_vector: Vector2 = Vector2.ZERO

func _physics_process(_delta: float) -> void:
	var input_dir: Vector2 = joystick_vector
	if input_dir == Vector2.ZERO:
		input_dir = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	if input_dir.length() > 0.15:
		velocity = input_dir.normalized() * move_speed
		facing_dir = input_dir.normalized()
	else:
		velocity = Vector2.ZERO

	move_and_slide()

func set_joystick_input(vec: Vector2) -> void:
	joystick_vector = vec

func get_target_grid_pos(tile_size: int = 16) -> Vector2i:
	var target_world: Vector2 = global_position + (facing_dir.normalized() * float(tile_size))
	return Vector2i(floori(target_world.x / tile_size), floori(target_world.y / tile_size))
