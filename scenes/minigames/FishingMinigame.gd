extends Node

signal fish_caught(fish_id: String)
signal fish_escaped()

@export var bar_gravity: float = 180.0
@export var bar_lift: float = 260.0
@export var bar_height: float = 60.0
@export var track_height: float = 220.0

var is_active: bool = false
var target_fish_id: String = "fish_carp"
var bar_y: float = 100.0
var bar_vel: float = 0.0
var fish_y: float = 100.0
var fish_target_y: float = 100.0
var progress: float = 0.35
var _is_holding: bool = false
var _fish_timer: float = 0.0

func start_minigame(fish_id: String) -> void:
	target_fish_id = fish_id
	is_active = true
	bar_y = track_height * 0.5
	bar_vel = 0.0
	fish_y = track_height * 0.5
	fish_target_y = randf_range(16.0, track_height - 16.0)
	progress = 0.35
	TimeManager.is_paused = true

func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		_is_holding = event.pressed

func _process(delta: float) -> void:
	if not is_active:
		return

	# Bar physics
	bar_vel += (-bar_lift if _is_holding else bar_gravity) * delta
	bar_y = clampf(bar_y + bar_vel * delta, 0.0, track_height - bar_height)
	if bar_y == 0.0 or bar_y == track_height - bar_height:
		bar_vel = 0.0

	# Fish AI movement
	_fish_timer -= delta
	if _fish_timer <= 0.0:
		_fish_timer = randf_range(0.6, 1.5)
		fish_target_y = randf_range(12.0, track_height - 12.0)
	fish_y = move_toward(fish_y, fish_target_y, 75.0 * delta)

	# Overlap check
	if fish_y >= bar_y and fish_y <= bar_y + bar_height:
		progress += 0.28 * delta
	else:
		progress -= 0.18 * delta

	if progress >= 1.0:
		_finish(true)
	elif progress <= 0.0:
		_finish(false)

func _finish(won: bool) -> void:
	is_active = false
	TimeManager.is_paused = false
	if won:
		InventoryManager.add_item(target_fish_id, 1)
		fish_caught.emit(target_fish_id)
	else:
		fish_escaped.emit()
